`timescale 1ns / 1ps

module top_master (
    input  logic       clk,
    input  logic       rst,
    input  logic       btnR,
    input  logic [7:0] sw,
    output logic [7:0] led,

    // spi
    output logic JA1,  // sclk
    output logic JA2,  // mosi
    input  logic JA3,  // miso
    output logic JA4   // ss_n

);

    logic start;
    logic [7:0] master_tx_data;
    logic [7:0] w_rx_data;
    logic [7:0] led_reg;
    logic done;

    ip_master U_IP_M (
        .clk           (clk),
        .rst           (rst),
        .i_btn         (btnR),
        .sw            (sw),
        .master_tx_data(master_tx_data),
        .start         (start)
    );

    spi_master U_SPI_M (
        .clk    (clk),
        .rst    (rst),
        .start  (start),
        .cpol   (1'b0),
        .cpha   (1'b0),
        .clk_div(8'd100),
        .tx_data(master_tx_data),
        .busy   (),
        .rx_data(w_rx_data),
        .done   (done),
        .sclk   (JA1),
        .mosi   (JA2),
        .miso   (JA3),
        .ss_n   (JA4)
    );

    always_ff @(posedge clk or posedge rst) begin
        if (rst) led_reg <= 8'b0;
        else if (done) led_reg <= w_rx_data;
    end

    assign led = led_reg;
endmodule
