interface fifo_read_if #(
    parameter int DATA_WIDTH = 8
)(
    input logic clk
);

    logic rst_n;
    logic ready;

    logic rd_en;

    logic [DATA_WIDTH-1:0] rd_data;
    logic rd_valid;

    logic empty;
    logic underflow;

    clocking drv_cb @(negedge clk);
        default input #1step output #0;

        input rst_n;
        input ready;
        input empty;

        output rd_en;
    endclocking

    clocking mon_cb @(posedge clk);
        default input #1step;

        input rst_n;
        input ready;
        input rd_en;
        input empty;

        // Registered read response after NBA.
        input #0 rd_data;
        input #0 rd_valid;
        input #0 underflow;
    endclocking

    modport DRIVER (
        clocking drv_cb
    );

    modport MONITOR (
        clocking mon_cb
    );

endinterface
