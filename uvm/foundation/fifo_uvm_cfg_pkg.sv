package fifo_uvm_cfg_pkg;

    parameter int DATA_WIDTH = 8;
    parameter int FIFO_DEPTH = 16;

    parameter int COUNT_WIDTH =
        $clog2(FIFO_DEPTH + 1);

    parameter int ALMOST_FULL_LEVEL =
        FIFO_DEPTH - 1;

    parameter int ALMOST_EMPTY_LEVEL = 1;

    parameter int RESET_STAGES = 2;

    typedef enum bit {
        FIFO_SYNC,
        FIFO_ASYNC
    } fifo_mode_e;

    typedef logic [DATA_WIDTH-1:0] fifo_data_t;

endpackage
