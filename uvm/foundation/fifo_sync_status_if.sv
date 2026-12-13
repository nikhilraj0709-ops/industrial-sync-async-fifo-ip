interface fifo_sync_status_if #(
    parameter int DEPTH = 16,
    parameter int COUNT_WIDTH = $clog2(DEPTH+1)
)(
    input logic clk
);

    logic rst_n;

    logic full;
    logic empty;

    logic almost_full;
    logic almost_empty;

    logic [COUNT_WIDTH-1:0] occupancy;

    clocking mon_cb @(posedge clk);
        default input #0;

        input rst_n;
        input full;
        input empty;
        input almost_full;
        input almost_empty;
        input occupancy;
    endclocking

    modport MONITOR (
        clocking mon_cb
    );

endinterface
