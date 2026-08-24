`timescale 1ns / 1ps

module spi_slave (
    input  logic       clk,
    input  logic       reset,
    // external
    input  logic       sclk,
    input  logic       mosi,
    output logic       miso,
    input  logic       ss_n,     // active low
    // internal
    input  logic [7:0] tx_data,
    output logic [7:0] rx_data,
    output logic       busy,
    output logic       done
);

    // edge detect
    logic sclk_r;
    logic sclk_rising;
    logic sclk_falling;

    logic sclk_s1, sclk_s2;
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            sclk_s1 <= 1'b1;
            sclk_s2 <= 1'b1;
        end else begin
            sclk_s1 <= sclk;
            sclk_s2 <= sclk_s1;
        end
    end

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            sclk_r <= 1'b1;
        end else begin
            sclk_r <= sclk_s2;
        end
    end
    assign sclk_rising  = (!sclk_r) & (sclk_s2);
    assign sclk_falling = (sclk_r) & (!sclk_s2);

    // signals
    logic [7:0] rx_shift_reg;
    logic [7:0] tx_shift_reg;
    logic [2:0] bit_cnt;

    typedef enum logic [1:0] {
        IDLE  = 2'b00,
        START,
        DATA,
        STOP
    } spi_state_e;
    spi_state_e state;

     always_ff @(posedge clk or posedge reset) begin
         if (reset) begin
             state        <= IDLE;
             miso         <= 1'b1;
             rx_data      <= 1'b0;
             busy         <= 1'b0;
             done         <= 1'b0;
             rx_shift_reg <= 0;
             tx_shift_reg <= 0;
             bit_cnt      <= 3'b000;
         end else begin
             case (state)
                 IDLE: begin
                     miso  <= 1'b1; // 가독성은 출력신호에서 높이기.
                     busy  <= 1'b0;
                     done  <= 1'b0;
                     if (!ss_n) begin  // trigger
                         miso         <= tx_data[7];
                         rx_data      <= 0;
                         rx_shift_reg <= 0;
                         tx_shift_reg <= {tx_data[6:0], 1'b0};  // latching
                         bit_cnt      <= 3'b000;
                         busy         <= 1'b1;  // start
                         state        <= DATA;
                     end
                 end
                 DATA: begin
                     if (sclk_rising) begin  // 첫번째 에지, 수신
                         rx_shift_reg <= {rx_shift_reg[6:0], mosi};
                     end else if (sclk_falling) begin  // 두번째 에지, 송신
                         if (bit_cnt < 7) begin
                             miso         <= tx_shift_reg[7];
                             tx_shift_reg <= {tx_shift_reg[6:0], 1'b0};
                             bit_cnt      <= bit_cnt + 1;
                         end else begin
                             rx_data <= rx_shift_reg;
                             state   <= STOP;
                         end
                     end
                 end
                 STOP: begin
                     miso  <= 1'b1;
                     busy  <= 1'b0;
                     done  <= 1'b1;
                     state <= IDLE;
                 end
             endcase
         end
     end

endmodule
