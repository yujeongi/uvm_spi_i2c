`timescale 1ns / 1ps

module ip_master (
    input  logic       clk,
    input  logic       rst,
    input  logic       i_btn,
    input  logic [7:0] sw,
    output logic [7:0] master_tx_data,
    output logic       start
);
    button_debounce U_BD (
        .clk  (clk),
        .rst  (rst),
        .i_btn(i_btn),
        .o_btn(start)
    );

    assign master_tx_data = sw;

endmodule
/*
module sw_to_hex (
    input  logic [7:0] sw,
    output logic [3:0] hex_high,
    output logic [3:0] hex_low
);

    assign hex_high = sw[7:4];
    assign hex_low  = sw[3:0];
endmodule*/

module button_debounce (
    input  logic clk,
    input  logic rst,
    input  logic i_btn,
    output logic o_btn
);

    parameter F_COUNT = 100_000_000 / 100_000; // 20ms
    logic [$clog2(F_COUNT)-1:0] r_counter;
    logic clk_10khz;

    always @(posedge clk, posedge rst) begin
        if (rst) begin
            clk_10khz <= 1'b0;
            r_counter <= 0;
        end else begin
            if (r_counter == F_COUNT - 1) begin
                r_counter <= 0;
                clk_10khz <= 1'b1;
            end else begin
                r_counter <= r_counter + 1;
                clk_10khz <= 1'b0;
            end
        end
    end

    logic [7:0] sync_reg;
    logic debounce;

    always @(posedge clk, posedge rst) begin
        if (rst) begin
            sync_reg <= 8'b0;
        end else if (clk_10khz) begin
            sync_reg <= {i_btn, sync_reg[7:1]};
        end
    end

    assign debounce = &sync_reg;

    logic edge_reg;

    always @(posedge clk, posedge rst) begin
        if (rst) begin
            edge_reg <= 1'b0;
        end else begin
            edge_reg <= debounce;
        end
    end

    assign o_btn = debounce & (~edge_reg);

endmodule
