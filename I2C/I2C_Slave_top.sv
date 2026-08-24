`timescale 1ns / 1ps

module I2C_Slave_top (
    input  logic       clk,
    input  logic       reset,
    //master->slave
    input  logic       scl,
    inout  logic       sda,
    //slave->ip
    input  logic [7:0] tx_data,  // user->slave
    output logic [7:0] rx_data,  // slave->master
    input  logic       ack_in,
    output logic       ack_out,
    output logic       busy,
    output logic       done
);

    parameter logic [6:0] SLA_ADDR = 7'b101_0000;

    I2C_Slave #(.SLA_ADDR(SLA_ADDR)) U_I2C_SLAVE (.*);
endmodule

module I2C_Slave #(
    parameter logic [6:0] SLA_ADDR = 7'b101_0000  // 0x50
) (
    input  logic       clk,
    input  logic       reset,
    //master->slave
    input  logic       scl,
    inout  logic       sda,
    //slave->ip
    input  logic [7:0] tx_data,  // user->slave
    output logic [7:0] rx_data,  // slave->master
    input  logic       ack_in,
    output logic       ack_out,
    output logic       busy,
    output logic       done
);

    // scl edge detector
    logic scl_sync1;
    logic scl_sync2;
    logic scl_rising;
    logic scl_falling;
    always_ff @(posedge clk) begin
        scl_sync1 <= scl;
        scl_sync2 <= scl_sync1;
    end

    assign scl_rising  = (scl_sync1 && !(scl_sync2));
    assign scl_falling = (scl_sync2 && !(scl_sync1));

    // sda edge detector
    logic sda_sync1;
    logic sda_sync2;
    logic sda_rising;
    logic sda_falling;

    logic [7:0] tx_shift_reg;
    logic [7:0] rx_shift_reg;
    logic sda_en;
    logic sda_i;
    logic sda_o;
    logic [3:0] bit_cnt;
    //assign sda   = sda_en ? sda_o : 1'bz;
    assign sda   = (sda_en && !sda_o) ? 1'b0 : 1'bz;
    //assign sda_i = sda;
    //assign sda_i = (sda == 1'b0) ? 1'b0 : 1'b1;
    assign sda_i = (sda === 1'b0) ? 1'b0 : 1'b1;
    always_ff @(posedge clk) begin
        sda_sync1 <= sda_i;
        sda_sync2 <= sda_sync1;
    end

    assign sda_rising  = (sda_sync1 && !(sda_sync2));
    assign sda_falling = (sda_sync2 && !(sda_sync1));


    typedef enum logic [2:0] {
        IDLE = 0,
        ADDR,  // 마스터가 보낸 주소가 슬레이브 주소인지 확인
        ADDR_ACK,
        DATA_RX,
        DATA_RX_ACK,
        DATA_TX,
        DATA_TX_ACK,
        STOP
    } i2c_state_e;
    i2c_state_e state;


    always_ff @(posedge clk, posedge reset) begin
        if (reset) begin
            state        <= IDLE;
            tx_shift_reg <= 0;
            rx_shift_reg <= 0;
            sda_en       <= 1'b0;  // 일단 안쓴다?
            sda_o        <= 1'b0;
            bit_cnt      <= 1'b0;
            ack_out      <= 1'b0;
        end else begin
            if (state != IDLE && scl_sync1 && sda_rising) begin
                state <= IDLE;
            end
            case (state)
                IDLE: begin
                    sda_en  <= 1'b0;
                    sda_o   <= 1'b0;
                    ack_out <= 1'b0;
                    done    <= 1'b0;
                    if (scl_sync1 && sda_falling) begin
                        state        <= ADDR;
                        tx_shift_reg <= 0;
                        rx_shift_reg <= 0;
                        bit_cnt      <= 1'b0;
                    end
                end
                ADDR: begin
                    ack_out <= 1'b0;
                    sda_en  <= 1'b0;
                    if (scl_rising) begin
                        if (bit_cnt == 7) begin
                            logic [7:0] next_rx;  // CL
                            next_rx = {rx_shift_reg[6:0], sda_i};
                            //rx_shift_reg <= {rx_shift_reg[6:0], sda_i};
                            rx_shift_reg <= next_rx;
                            if (next_rx[7:1] == SLA_ADDR) begin
                                //if (rx_shift_reg[7:1] == SLA_ADDR) begin
                                bit_cnt <= 0;
                                state <= ADDR_ACK;
                                sda_en <= 1'b1;
                                sda_o <= 1'b0;  // 잘 받았다. slave->master
                                bit_cnt <= 0;
                            end else begin
                                bit_cnt <= 0;
                                state   <= IDLE;
                            end
                        end else begin
                            rx_shift_reg <= {rx_shift_reg[6:0], sda_i};
                            bit_cnt <= bit_cnt + 1;
                        end
                    end
                end
                ADDR_ACK: begin
                    sda_en <= 1'b1;
                    sda_o  <= 1'b0;

                    if (scl_falling) begin
                        if (rx_shift_reg[0]) begin
                            state <= DATA_TX;
                            tx_shift_reg <= tx_data;
                        end else begin
                            state  <= DATA_RX;
                            sda_en <= 1'b0;
                        end
                    end
                end
                DATA_RX: begin
                    sda_en<=1'b0; // 수신중에는 슬레이브가 버스를 잡으면 안됨.
                    ack_out <= 1'b0;
                    done <= 1'b0;
                    if (scl_rising) begin
                        if (scl_sync1) begin
                            if (bit_cnt < 7) begin
                                rx_shift_reg <= {rx_shift_reg[6:0], sda_i};
                                bit_cnt <= bit_cnt + 1;
                            end else begin
                                state  <= DATA_RX_ACK;
                                sda_en <= 1'b1;  // 송신 시작
                            end
                        end
                    end
                end
                DATA_RX_ACK: begin
                    sda_en  <= 1'b1; // 슬레이브가 버스를 점유할거다
                    sda_o   <= 1'b0; // 슬레이브->마스터, 잘받았다 알림
                    ack_out <= 1'b1; // slave ip에서 "슬레이브가 버스를 점유해서 ack(0)을 내보내고 있는 상태이다" 를 알려줌.
                    if (scl_rising) begin
                        bit_cnt <= 0;
                        done    <= 1'b1;
                        if (!ack_in) begin
                            state  <= DATA_RX;
                            sda_en <= 1'b0;  // 송신 끝
                        end else begin
                            state  <= IDLE;
                            sda_en <= 1'b0;  // 송신 끝
                        end
                    end
                end
                DATA_TX: begin
                    sda_en  <= 1'b1;
                    ack_out <= 1'b0;
                    done    <= 1'b0;
                    if (scl_falling) begin
                        sda_o <= tx_shift_reg[7];
                        tx_shift_reg <= {tx_shift_reg[6:0], 1'b0};
                        if (bit_cnt == 7) begin
                            bit_cnt <= 0;
                            state   <= DATA_TX_ACK;
                        end else begin
                            bit_cnt <= bit_cnt + 1;
                        end
                    end
                end
                DATA_TX_ACK: begin
                    sda_o   <= 1'b0; // 슬레이브가 ack를 보내는 중이 아님
                    ack_out <= 1'b0; // 아크를 슬레이브가 받는거기 때문에 0
                    if (scl_falling) begin
                        sda_en  <= 1'b0; // 마스터가 ack를 보내는 거라서 버스는 마스터가 점유 
                        bit_cnt <= 0;
                        done <= 1'b1;
                        if (sda_i) begin  // (!ack_in) 뭐써야하지 둘중에
                            state <= IDLE;
                        end else begin
                            state        <= DATA_TX;
                            tx_shift_reg <= tx_data;
                        end
                    end
                end
            endcase
        end
    end

    logic [7:0] rx_data_reg;
    always_ff @(posedge clk, posedge reset) begin
        if (reset) begin
            rx_data_reg <= 0;
        end else if (ack_out && scl_rising) begin  // ack 전송중
            rx_data_reg <= rx_shift_reg;
        end
    end

    assign rx_data = rx_data_reg;


    assign busy = (state != IDLE);
    logic [7:0] next_rx;
    assign next_rx = {rx_shift_reg[6:0], sda_i};  // for debugging


endmodule
