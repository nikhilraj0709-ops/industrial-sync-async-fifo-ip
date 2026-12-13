interface fifo_reset_if (
    input logic wr_clk,
    input logic rd_clk
);

    logic arst_n;

    logic wr_ready;
    logic rd_ready;

    modport CONTROLLER (
        input wr_clk,
        input rd_clk,
        input wr_ready,
        input rd_ready,
        output arst_n
    );

    modport MONITOR (
        input wr_clk,
        input rd_clk,
        input arst_n,
        input wr_ready,
        input rd_ready
    );

endinterface
