interface fifo_write_if #(
    parameter int DATA_WIDTH = 8
)(
    input logic clk
);

    logic rst_n;
    logic ready;

    logic wr_en;
    logic [DATA_WIDTH-1:0] wr_data;

    logic full;
    logic overflow;

    // Used by synchronous FIFO for full replacement.
    // Tie low for asynchronous FIFO.
    logic peer_read_accept;

    // Driver changes requests on falling edges.
    clocking drv_cb @(negedge clk);
        default input #1step output #0;

        input rst_n;
        input ready;
        input full;

        output wr_en;
        output wr_data;
    endclocking

    // Pre-edge request and acceptance sampling.
    clocking mon_cb @(posedge clk);
        default input #1step;

        input rst_n;
        input ready;
        input wr_en;
        input wr_data;
        input full;
        input peer_read_accept;

        // Registered response sampled after NBA.
        input #0 overflow;
    endclocking

    modport DRIVER (
        clocking drv_cb
    );

    modport MONITOR (
        clocking mon_cb
    );

endinterface
