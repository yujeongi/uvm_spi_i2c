`include "uvm_macros.svh"
import uvm_pkg::*;

// ------------------------ interface --------------------
interface spi_interface (
    input logic clk
);
    logic reset;
    logic start;
    logic [7:0] master_tx_data;
    logic master_tx_busy;
    logic [7:0] master_rx_data;
    logic       master_rx_done;
    logic [7:0] slave_tx_data; // ip->slave
    logic       slave_tx_busy;
    logic [7:0] slave_rx_data; // slave->ip
    logic       slave_rx_done;
    logic mosi;
    logic miso;
    logic sclk;
    logic ss_n;
    logic [7:0] clk_div;

    clocking drv_cb @(posedge clk);
        default input #1step output #0;
        output start;
        output master_tx_data;
        output slave_tx_data;
        input master_rx_done;
        output clk_div;
    endclocking

    clocking mon_cb @(posedge clk);
        default input #1step output #0;
        input start;
        input master_tx_data;
        input master_rx_data;
        input master_rx_done;
        input slave_tx_data;
        input slave_rx_data;
        input slave_rx_done;
        input mosi;
        input miso;
        input sclk;
        input ss_n;
        input clk_div;
    endclocking

    modport DRV(clocking drv_cb, input clk);
    modport MON(clocking mon_cb, input clk);
endinterface

// ------------------------ sequence item --------------------
class spi_seq_item extends uvm_sequence_item;

    rand bit [7:0] master_tx_data;
    bit [7:0] master_rx_data;
    bit master_rx_done;

    rand bit [7:0] slave_tx_data;
    bit [7:0] slave_rx_data;
    bit slave_rx_done;

    bit mosi;
    bit miso;
    bit sclk;
    bit ss_n;

    rand bit [7:0] clk_div;

    `uvm_object_utils_begin(spi_seq_item)
        `uvm_field_int(master_tx_data, UVM_ALL_ON)
        `uvm_field_int(master_rx_data, UVM_ALL_ON)
        `uvm_field_int(master_rx_done, UVM_ALL_ON)
        `uvm_field_int(slave_tx_data, UVM_ALL_ON)
        `uvm_field_int(slave_rx_data, UVM_ALL_ON)
        `uvm_field_int(slave_rx_done, UVM_ALL_ON)
        `uvm_field_int(mosi, UVM_ALL_ON)
        `uvm_field_int(miso, UVM_ALL_ON)
        `uvm_field_int(sclk, UVM_ALL_ON)
        `uvm_field_int(ss_n, UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "spi_seq_item");
        super.new(name);
    endfunction  //new()

    function string convert2string();
        return $sformatf("Master(TX: %02h, RX: %02h), Slave(TX: %02h, RX: %02h, clk_div: %02h)", master_tx_data, master_rx_data, slave_tx_data, slave_rx_data, clk_div);
    endfunction

    constraint c_tx_data {
        master_tx_data dist {
            8'h00 := 20,
            8'hFF := 20,
            [8'h01:8'hFE] :/ 60        
        };
        slave_tx_data dist {
            8'h00 := 20,
            8'hFF := 20, 
            [8'h01:8'hFE] :/ 60 
        };
        clk_div inside {2,4,8,16,32,64};
    }
endclass

// ------------------------ sequence --------------------
class spi_base_seq extends uvm_sequence #(spi_seq_item);
    `uvm_object_utils(spi_base_seq)
    spi_seq_item item;

    function new(string name = "spi_base_seq");
        super.new(name);
    endfunction

    task run(bit [7:0] master_tx_data, bit [7:0] slave_tx_data);
        item = spi_seq_item::type_id::create("item");
        start_item(item);
        assert(item.randomize());
        item.master_tx_data = master_tx_data;
        item.slave_tx_data = slave_tx_data;
        finish_item(item);
    endtask

endclass

class spi_random_seq extends spi_base_seq;
    `uvm_object_utils(spi_random_seq)

    rand int num;
    constraint c_num {num inside {[100 : 500]};}

    function new(string name = "spi_random_seq");
        super.new(name);
    endfunction  //new()

    task body();
        bit [7:0] master_tx_data;
        bit [7:0] slave_tx_data;

        `uvm_info(get_type_name(), $sformatf("spi_random 시나리오 시작 (%0d 반복)", num), UVM_LOW)
        repeat(num) begin
            master_tx_data = $urandom_range(0,255);    
            slave_tx_data = $urandom_range(0,255);
            run(master_tx_data, slave_tx_data);
        end
        `uvm_info(get_type_name(), $sformatf("spi_random 시나리오 종료"), UVM_LOW)
    endtask
endclass


// ------------------------ mon --------------------
class spi_monitor extends uvm_monitor;
    `uvm_component_utils(spi_monitor)

    virtual spi_interface spi_if;

    uvm_analysis_port #(spi_seq_item) ap;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction  //new()

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual spi_interface)::get(this, "", "spi_if", spi_if))
            `uvm_fatal(
                get_type_name(),
                "virtual interface(spi_if)를 config_db에서 찾지 못함.")
    endfunction

    task run_phase(uvm_phase phase);
        spi_seq_item tr;
        forever begin
            @(negedge spi_if.ss_n);
            `uvm_info(get_type_name(), $sformatf("START 신호 인식 : ss_n negedge"), UVM_MEDIUM) 
            wait(spi_if.mon_cb.master_rx_done===1);
            `uvm_info(get_type_name(), $sformatf("master_rx_done신호 인식"), UVM_MEDIUM) 
            @(spi_if.mon_cb);//여유?
            tr = spi_seq_item::type_id::create("tr");
            tr.master_tx_data = spi_if.mon_cb.master_tx_data;
            tr.slave_tx_data = spi_if.mon_cb.slave_tx_data;
            tr.slave_rx_data = spi_if.mon_cb.slave_rx_data;
            tr.master_rx_data = spi_if.mon_cb.master_rx_data;
            tr.clk_div = spi_if.mon_cb.clk_div;
            `uvm_info("MON", $sformatf("clk_div=%0d tx=%0h", tr.clk_div, tr.master_tx_data), UVM_LOW)

            ap.write(tr);
            `uvm_info(get_type_name(), "mon->scb 전송 완료", UVM_MEDIUM)
        end
    endtask

endclass

// ------------------------ drv --------------------
class spi_driver extends uvm_driver #(spi_seq_item); //req, rsp
    `uvm_component_utils(spi_driver)

    virtual spi_interface spi_if;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction  //new()

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual spi_interface)::get(this, "", "spi_if", spi_if))
            `uvm_fatal(
                get_type_name(),
                "virtual interface(spi_if)를 config_db에서 찾지 못함.")
    endfunction

    task run_phase(uvm_phase phase);
        spi_if.reset<=1;
        repeat(10) @(posedge spi_if.clk);
        spi_if.reset<=0;
        // 초기화
        @(posedge spi_if.clk);
        spi_if.drv_cb.start  <= 0;
        spi_if.drv_cb.master_tx_data  <= 0;
        spi_if.drv_cb.slave_tx_data <= 0;
        //wait(spi_if.reset==0);
        forever begin
            seq_item_port.get_next_item(req);
            @(spi_if.drv_cb);  // = posedge clk
            spi_if.drv_cb.clk_div <= req.clk_div;
            spi_if.drv_cb.master_tx_data <= req.master_tx_data;
            spi_if.drv_cb.slave_tx_data  <= req.slave_tx_data;

            spi_if.drv_cb.start  <= 1;
            @(spi_if.drv_cb);
            spi_if.drv_cb.start  <= 0;

            wait(spi_if.drv_cb.master_rx_done===1);
            `uvm_info(get_type_name(), $sformatf("드라이버 구동 완료"), UVM_MEDIUM)

            seq_item_port.item_done();
        end
    endtask
endclass

// ------------------------ agent --------------------
class spi_agent extends uvm_agent;
    `uvm_component_utils(spi_agent)

    uvm_sequencer #(spi_seq_item) sqr;
    spi_driver                    drv;
    spi_monitor                   mon;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        sqr = uvm_sequencer#(spi_seq_item)::type_id::create("sqr", this);
        drv = spi_driver::type_id::create("drv", this);
        mon = spi_monitor::type_id::create("mon", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction

endclass

// ------------------------ scb --------------------
class spi_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(spi_scoreboard)

    uvm_analysis_imp #(spi_seq_item, spi_scoreboard) imp;

    int pass_cnt;
    int fail_cnt;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        imp = new("imp", this);
        pass_cnt=0;
        fail_cnt=0;
    endfunction
    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
    endfunction

    function void write(spi_seq_item tr);
        if (tr.master_tx_data === tr.slave_rx_data) begin // drv와 dut 비교, ===는 x z까지 
            pass_cnt++;
            `uvm_info(get_type_name(), $sformatf("[M2S PASS] drv:%0d, dut:%0d", tr.master_tx_data, tr.slave_rx_data), UVM_LOW)
        end else begin
            fail_cnt++;
            `uvm_error(get_type_name(), $sformatf("[M2S FAIL] drv:%0d, dut:%0d", tr.master_tx_data, tr.slave_rx_data))
        end
        if (tr.slave_tx_data === tr.master_rx_data) begin // drv와 dut 비교, ===는 x z까지 
            pass_cnt++;
            `uvm_info(get_type_name(), $sformatf("[S2M PASS] drv:%0d, dut:%0d", tr.slave_tx_data, tr.master_rx_data), UVM_LOW)
        end else begin
            fail_cnt++;
            `uvm_error(get_type_name(), $sformatf("[S2M] FAIL] drv:%0d, dut:%0d", tr.slave_tx_data, tr.master_rx_data))
        end
    endfunction

    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("SCB", "========================================", UVM_LOW)
        `uvm_info("SCB", "======== Scoreboard 최종 리포트 ========",
                  UVM_LOW)
        `uvm_info("SCB", $sformatf("  pass    count : %0d", pass_cnt),
                  UVM_LOW)
        `uvm_info("SCB", $sformatf("  fail    count : %0d", fail_cnt),
                  UVM_LOW)
        `uvm_info("SCB", $sformatf("  total count : %0d", pass_cnt+fail_cnt),
                  UVM_LOW)
        `uvm_info("SCB", "========================================", UVM_LOW)
    endfunction
endclass 

// ------------------------ cov --------------------
class spi_coverage extends uvm_subscriber#(spi_seq_item);
    `uvm_component_utils(spi_coverage)

    spi_seq_item tr;

    covergroup spi_cg;
        option.per_instance = 1;

        cp_master_tx_data : coverpoint tr.master_tx_data {
            bins mater_tx_data_zero = {8'h00};
            bins mater_tx_data_low = {[8'h01:8'h55]};
            bins mater_tx_data_mid = {[8'h56:8'ha9]};
            bins mater_tx_data_high = {[8'haa:8'hfe]};
            bins mater_tx_data_max = {8'hff};
            bins others = default;
        }

        cp_slave_tx_data : coverpoint tr.slave_tx_data {
            bins slave_tx_data_zero = {8'h00};
            bins slave_tx_data_low = {[8'h01:8'h55]};
            bins slave_tx_data_mid = {[8'h56:8'ha9]};
            bins slave_tx_data_high = {[8'haa:8'hfe]};
            bins slave_tx_data_max = {8'hff};
            bins others = default;
        }

        cp_clk_div : coverpoint tr.clk_div {
            bins slow = {[16:255]};
            bins mid = {[8:15]};
            bins fast = {[1:7]};
        }

        cx_tx_data : cross cp_master_tx_data, cp_slave_tx_data;

        tx_clk_cross : cross cp_master_tx_data, cp_clk_div;
    endgroup

    function new(string name, uvm_component parent);
        super.new(name, parent);
        spi_cg = new();
    endfunction

    function void write(spi_seq_item t);
        tr = t;
        spi_cg.sample();
    endfunction

    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("COV", "==================================================", UVM_LOW)
        `uvm_info("COV", "           [ 기능 커버리지 검증 결과 ]           ", UVM_LOW)
        `uvm_info("COV", $sformatf("  통합 커버리지 점수      : %6.2f %%", spi_cg.get_inst_coverage()), UVM_LOW)
        `uvm_info("COV", "--------------------------------------------------", UVM_LOW)
        `uvm_info("COV", $sformatf("  마스터 데이터 범위      : %6.2f %%", spi_cg.cp_master_tx_data.get_inst_coverage()), UVM_LOW)
        `uvm_info("COV", $sformatf("  슬레이브 데이터 범위    : %6.2f %%", spi_cg.cp_slave_tx_data.get_inst_coverage()), UVM_LOW)
        `uvm_info("COV", $sformatf("  클럭 분주비 범위        : %6.2f %%", spi_cg.cp_clk_div.get_inst_coverage()), UVM_LOW)
        `uvm_info("COV", "--------------------------------------------------", UVM_LOW)
        `uvm_info("COV", $sformatf("  데이터 상관관계 (Cross) : %6.2f %%", spi_cg.cx_tx_data.get_inst_coverage()), UVM_LOW)
        `uvm_info("COV", $sformatf("  속도별 데이터 조합      : %6.2f %%", spi_cg.tx_clk_cross.get_inst_coverage()), UVM_LOW)
        `uvm_info("COV", "==================================================", UVM_LOW)

        if (spi_cg.get_inst_coverage() < 100.0) begin
            `uvm_warning("COV", "커버리지 100% 미달! 시나리오를 추가하거나 더 테스트를 진행 하시오.")
        end
    endfunction
endclass

// ------------------------ env --------------------
class spi_env extends uvm_env;
    `uvm_component_utils(spi_env)

    spi_agent      agt;
    spi_scoreboard scb;
    spi_coverage   cov;

    function new(string name = "spi_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agt = spi_agent::type_id::create("agt", this);
        scb = spi_scoreboard::type_id::create("scb", this);
        cov = spi_coverage::type_id::create("cov", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agt.mon.ap.connect(scb.imp);
        agt.mon.ap.connect(cov.analysis_export);
    endfunction

endclass

// ------------------------ test --------------------
class spi_base_test extends uvm_test;
    `uvm_component_utils(spi_base_test)

    spi_env env;

    function new(string name = "spi_base_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction  //new()

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = spi_env::type_id::create("env", this);
        `uvm_info("TEST START", "***SPI 베이스 테스트 빌드 시작***", UVM_LOW)
    endfunction

    function void end_of_elaboration_phase(uvm_phase phase);
        super.end_of_elaboration_phase(phase);
        uvm_top.print_topology();
    endfunction
endclass

class spi_random_test extends spi_base_test;
    `uvm_component_utils(spi_random_test)

    function new(string name = "spi_random_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        spi_random_seq seq;

        phase.raise_objection(this);

        seq = spi_random_seq::type_id::create("seq");
        if (!seq.randomize()with { num inside {[100:500]};}) `uvm_error("TEST", "seq randomize fail!")
        seq.start(env.agt.sqr);

        #100;
        phase.drop_objection(this);
        `uvm_info("random test 끝", "***SPI 랜덤 테스트 통신 종료***", UVM_LOW)
    endtask 
endclass

// ------------------------ tb_top --------------------

module tb_top ();
    logic clk;
    logic cpol;
    logic cpha;

    initial clk = 0;
    always #5 clk = ~clk;

    spi_interface spi_if (.clk(clk));

    top_spi dut (
        .clk(clk),
        .reset(spi_if.reset),
        .cpol(cpol),
        .cpha(cpha),
        .clk_div(spi_if.clk_div),
        .start(spi_if.start),
        .master_tx_data(spi_if.master_tx_data),
        .master_tx_busy(spi_if.master_tx_busy),
        .master_rx_data(spi_if.master_rx_data), // master->cpu
        .master_rx_done(spi_if.master_rx_done),
        .slave_tx_data(spi_if.slave_tx_data), // ip->slave
        .slave_tx_busy(spi_if.slave_tx_busy),
        .slave_rx_data(spi_if.slave_rx_data), // slave->ip
        .slave_rx_done(spi_if.slave_rx_done),
        .sclk(spi_if.sclk),
        .miso(spi_if.miso),
        .mosi(spi_if.mosi),
        .ss_n(spi_if.ss_n)
    );

    initial begin
        uvm_config_db#(virtual spi_interface)::set(null, "*", "spi_if", spi_if);
        run_test("spi_random_test");    
    end

    initial begin
        $fsdbDumpfile("spi_tb.fsdb");
        $fsdbDumpvars(0);
        $fsdbDumpMDA();  // 메모리 배열(mem) 덤프
    end
endmodule

