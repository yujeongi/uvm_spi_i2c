`timescale 1ns / 1ps

module I2C_top (
    input logic clk,
    input logic reset,
    // master ip -> master i2c
    input logic cmd_start,
    input logic cmd_write,
    input logic cmd_read,
    input logic cmd_stop,
    // ip->i2c
    input logic [7:0] master_tx_data,
    input logic [7:0] slave_tx_data,
    output logic [7:0] master_rx_data,
    output logic [7:0] slave_rx_data,
    // i2c->ip
    output logic master_busy,
    output logic master_done,
    output logic slave_busy,
    output logic slave_done
);

    logic scl;
    tri1 sda; // inout
    logic ack_m2s;
    logic ack_s2m;


    I2C_Master_top U_MASTER (
        .*,
        // internal port
        .tx_data(master_tx_data),  // master ip->i2c master
        .rx_data(master_rx_data),  // i2c master->master ip
        .ack_in(ack_s2m),  // read 시 master가 보낼 ACK(0)/NACK(1)
        .ack_out(ack_m2s),  // write 시 slave로부터 받은 ACK(0)/NACK(1)
        .busy(master_busy),
        .done(master_done)
    );

    I2C_Slave_top U_SLAVE (
        .*,
        //slave->ip
        .tx_data(slave_tx_data),  // slave ip->i2c slave
        .rx_data(slave_rx_data),  // i2c slave->slave ip
        .ack_in (ack_m2s),
        .ack_out(ack_s2m),
        .busy   (slave_busy),
        .done   (slave_done)
    );
endmodule
