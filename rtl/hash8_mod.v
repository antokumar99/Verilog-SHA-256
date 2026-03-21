//=============================================================================
// File        : hash8_mod.v
// Project     : 8-bit Gate-Level Hash Engine (hash8)
// Board       : Digilent Basys 3 (xc7a35tcpg236-1)
//
// Description : Explicit modulo-256 reduction.
//
//               hash8_adder produces a 9-bit result whose top bit is the
//               carry-out.  Reducing that result mod 2^8 = 256 is exactly
//               "discard bit 8".  Making that a separate module rather than
//               an implicit assignment width truncation keeps the reduction
//               visible in the design hierarchy and prevents accidental
//               width-mismatch bugs.
//
//               Zero gates are synthesised -- every output bit is a wire.
//=============================================================================

`timescale 1ns / 1ps
`default_nettype none

(* KEEP_HIERARCHY = "yes" *)
module hash8_mod (
    input  wire [8:0] i_x,      // 9-bit adder result {carry, sum[7:0]}
    output wire [7:0] o_y       // o_y = i_x mod 256
);

    assign o_y[0] = i_x[0];
    assign o_y[1] = i_x[1];
    assign o_y[2] = i_x[2];
    assign o_y[3] = i_x[3];
    assign o_y[4] = i_x[4];
    assign o_y[5] = i_x[5];
    assign o_y[6] = i_x[6];
    assign o_y[7] = i_x[7];

    // i_x[8] -- the carry-out -- is intentionally left unconnected.
    // Dropping it IS the modulo-256 reduction.

endmodule

`default_nettype wire
