`timescale 1ns / 1ps

module tb_i2c_top ();

    logic clk;
    logic reset;
    // master ip -> master i2c
    logic cmd_start;
    logic cmd_write;
    logic cmd_read;
    logic cmd_stop;
    // ip->i2c
    logic [7:0] master_tx_data;
    logic [7:0] slave_tx_data;
    logic [7:0] master_rx_data;
    logic [7:0] slave_rx_data;
    // i2c->ip
    logic master_busy;
    logic master_done;
    logic slave_busy;
    logic slave_done;

    I2C_top dut (.*);

    initial clk = 0;
    always #5 clk = ~clk;

    initial begin
        //초기화
        reset = 1;
        cmd_start = 1'b0;
        cmd_write = 1'b0;
        cmd_read = 1'b0;
        cmd_stop = 1'b0;
        master_tx_data = 0;
        slave_tx_data = 0;
        repeat (5) @(posedge clk);
        reset = 0;
        repeat (5) @(posedge clk);

        // start
        cmd_start = 1'b1;
        @(posedge clk);
        cmd_start = 1'b0;
        wait (master_done);  // start state 끝
        @(posedge clk);

        // address write
        //8'b1010_0000
        master_tx_data = 8'ha0;  // slave addr(7bit)+W(0)
        cmd_write = 1'b1;
        @(posedge clk);
        cmd_write = 1'b0;
        wait (master_done);  // slave 주소 전달 끝
        @(posedge clk);


        // data write
        master_tx_data = 8'h55;  // master data 1
        cmd_write = 1'b1;
        @(posedge clk);
        cmd_write = 0;
        wait (master_done);  // slave 주소 전달 끝
        @(posedge clk);

        //read

        slave_tx_data = 8'haa;  // master data 1
        // start
        cmd_start = 1'b1;
        @(posedge clk);
        cmd_start = 1'b0;
        wait (master_done);  // start state 끝
        @(posedge clk);

        // address read
        //8'b1010_0001
        master_tx_data = 8'ha1;  // slave addr(7bit)+R(1)
        cmd_write = 1'b1;
        @(posedge clk);
        cmd_write = 1'b0;
        wait (master_done);  // slave 주소 전달 끝
        @(posedge clk);

        // data read
        cmd_read = 1'b1;
        @(posedge clk);
        cmd_read = 0;
        wait (master_done);  // slave 주소 전달 끝
        @(posedge clk);

        cmd_stop = 1;
        @(posedge clk);
        cmd_stop = 0;
        wait (master_done);
        $finish;
    end
endmodule
