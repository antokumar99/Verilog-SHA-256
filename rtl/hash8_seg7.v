//=============================================================================
// File        : hash8_seg7.v
// Project     : 8-bit Gate-Level Hash Engine (hash8)
// Board       : Digilent Basys 3 (xc7a35tcpg236-1)
//
// Description : Four-digit hexadecimal seven-segment display controller for
//               the Basys 3 common-anode display.
//
//               The 16-bit input is split into four nibbles and time
//               multiplexed across the four digits:
//
//                   Digit 3 (leftmost)  AN3   i_value[15:12]
//                   Digit 2             AN2   i_value[11:8]
//                   Digit 1             AN1   i_value[7:4]
//                   Digit 0 (rightmost) AN0   i_value[3:0]
//
//               A 17-bit free-running counter drives the multiplexer, so the
//               whole display is refreshed at 100 MHz / 2^17 = 763 Hz -- far
//               above the ~50 Hz flicker threshold, and each digit is lit for
//               2^15 clocks (328 us).
//
//               Both the segment cathodes and the digit anodes are ACTIVE LOW
//               on the Basys 3.
//
//               When i_valid is low the display shows four dashes (----),
//               which is the state seen after reset and while a hash is in
//               progress.
//
//               Segment bit order is seg[6:0] = {g,f,e,d,c,b,a}.
//=============================================================================

`timescale 1ns / 1ps
`default_nettype none

(* KEEP_HIERARCHY = "yes" *)
module hash8_seg7 (
    input  wire        clk,
    input  wire        rst_n,       // Asynchronous, active low
    input  wire [15:0] i_value,     // Value to display, as four hex digits
    input  wire        i_valid,     // 0 = show dashes instead of a value
    output reg  [6:0]  o_seg,       // Cathodes {g,f,e,d,c,b,a}, active low
    output wire        o_dp,        // Decimal point, active low (always off)
    output reg  [3:0]  o_an         // Digit anodes, active low
);

    // Dash pattern: segment g only.
    localparam [6:0] SEG_DASH  = 7'b0111111;
    localparam [6:0] SEG_BLANK = 7'b1111111;

    // Decimal point is never used.
    assign o_dp = 1'b1;

    //-------------------------------------------------------------------------
    // Refresh counter
    //
    // This is a free-running timing counter, not part of the hash datapath,
    // so an ordinary behavioural increment is used here.
    //-------------------------------------------------------------------------
    reg [16:0] refresh_q;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) refresh_q <= 17'd0;
        else        refresh_q <= refresh_q + 1'b1;
    end

    wire [1:0] digit_sel_w = refresh_q[16:15];

    //-------------------------------------------------------------------------
    // Anode drive and nibble selection
    //-------------------------------------------------------------------------
    reg [3:0] nibble_r;

    always @(*) begin
        case (digit_sel_w)
            2'd0: begin o_an = 4'b1110; nibble_r = i_value[3:0];   end // rightmost
            2'd1: begin o_an = 4'b1101; nibble_r = i_value[7:4];   end
            2'd2: begin o_an = 4'b1011; nibble_r = i_value[11:8];  end
            2'd3: begin o_an = 4'b0111; nibble_r = i_value[15:12]; end // leftmost
            default: begin o_an = 4'b1111; nibble_r = 4'h0; end
        endcase
    end

    //-------------------------------------------------------------------------
    // Hexadecimal to seven-segment decoder (active low)
    //-------------------------------------------------------------------------
    always @(*) begin
        if (!i_valid) begin
            o_seg = SEG_DASH;
        end
        else begin
            case (nibble_r)
                4'h0: o_seg = 7'b1000000;
                4'h1: o_seg = 7'b1111001;
                4'h2: o_seg = 7'b0100100;
                4'h3: o_seg = 7'b0110000;
                4'h4: o_seg = 7'b0011001;
                4'h5: o_seg = 7'b0010010;
                4'h6: o_seg = 7'b0000010;
                4'h7: o_seg = 7'b1111000;
                4'h8: o_seg = 7'b0000000;
                4'h9: o_seg = 7'b0010000;
                4'hA: o_seg = 7'b0001000;
                4'hB: o_seg = 7'b0000011;
                4'hC: o_seg = 7'b1000110;
                4'hD: o_seg = 7'b0100001;
                4'hE: o_seg = 7'b0000110;
                4'hF: o_seg = 7'b0001110;
                default: o_seg = SEG_BLANK;
            endcase
        end
    end

endmodule

`default_nettype wire
