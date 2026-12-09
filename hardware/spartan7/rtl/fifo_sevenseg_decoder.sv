`timescale 1ns/1ps

module fifo_sevenseg_decoder (
    input  logic [4:0] symbol,
    output logic [6:0] segments
);

    // segments[6:0] = {g,f,e,d,c,b,a}
    // Internal representation is active high.

    always_comb begin

        case (symbol)

            5'd0:  segments = 7'h3F;
            5'd1:  segments = 7'h06;
            5'd2:  segments = 7'h5B;
            5'd3:  segments = 7'h4F;
            5'd4:  segments = 7'h66;
            5'd5:  segments = 7'h6D;
            5'd6:  segments = 7'h7D;
            5'd7:  segments = 7'h07;
            5'd8:  segments = 7'h7F;
            5'd9:  segments = 7'h6F;

            5'd10: segments = 7'h77; // A
            5'd11: segments = 7'h7C; // b
            5'd12: segments = 7'h39; // C
            5'd13: segments = 7'h5E; // d
            5'd14: segments = 7'h79; // E
            5'd15: segments = 7'h71; // F

            5'd16: segments = 7'h00; // blank
            5'd17: segments = 7'h73; // P
            5'd18: segments = 7'h6D; // S
            5'd19: segments = 7'h38; // L
            5'd20: segments = 7'h06; // I
            5'd21: segments = 7'h54; // n
            5'd22: segments = 7'h50; // r
            5'd23: segments = 7'h1C; // u
            5'd24: segments = 7'h78; // t
            5'd25: segments = 7'h5C; // o
            5'd26: segments = 7'h40; // -
            5'd27: segments = 7'h76; // H
            5'd28: segments = 7'h3E; // U
            5'd29: segments = 7'h74; // h
            5'd30: segments = 7'h37; // N approximation
            5'd31: segments = 7'h00; // reserved

            default: segments = 7'h00;

        endcase

    end

endmodule
