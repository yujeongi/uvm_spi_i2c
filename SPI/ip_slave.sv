`timescale 1ns / 1ps

module ip_slave (
    input logic clk,
    input logic rst,

    input  logic [7:0] rx_data,  // master_rx_data
    output logic [7:0] tx_data,  //master_tx_data
    input  logic       tx_busy,  // slave_tx_busy
    input  logic       rx_done,  // slave_rx_done

    input  logic [7:0] sw,  // slave_tx_data
    output logic [7:0] led  // master_rx_data
);

    always_comb begin
        if (!tx_busy) begin
            tx_data = sw;
        end
    end

    logic [7:0] led_reg;

    always_ff @(posedge clk, posedge rst) begin
        if (rst) begin
            led_reg <= 0;
        end else if (rx_done) begin
            led_reg <= rx_data; // 유지
        end
    end

    assign led = led_reg;
endmodule
