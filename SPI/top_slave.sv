`timescale 1ns / 1ps

module top_slave (
    input logic clk,
    input logic rst,

    input  logic [7:0] sw,
    output logic [7:0] led,

    // spi
    input  logic JA1,
    input  logic JA2,
    output logic JA3,
    input  logic JA4

);

    logic [7:0] tx_data;
    logic [7:0] rx_data;
    logic tx_busy;
    logic rx_done;

    ip_slave IP_S (
        .clk    (clk),
        .rst    (rst),
        .rx_data(rx_data),  // master_rx_data
        .tx_data(tx_data),  //master_tx_data
        .tx_busy(tx_busy),  // slave_tx_busy
        .rx_done(rx_done),  // slave_rx_done
        .sw     (sw),       // slave_tx_data
        .led    (led)       // master_rx_data
    );

    spi_slave U_SPI_S (
        .clk    (clk),
        .reset  (rst),
        .sclk   (JA1),
        .mosi   (JA2),
        .miso   (JA3),
        .ss_n   (JA4),      // active low
        .tx_data(tx_data),
        .rx_data(rx_data),
        .busy   (tx_busy),
        .done   (rx_done)
    );
endmodule
