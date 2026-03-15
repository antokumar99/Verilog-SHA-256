//=============================================================================
// File        : hash8_xor.v
// Project     : 8-bit Gate-Level Hash Engine (hash8)
// Board       : Digilent Basys 3 (xc7a35tcpg236-1)
//
// Description : 8-bit bitwise XOR built entirely from and / or / not gate
//               primitives.  The Verilog ^ operator is deliberately NOT used
//               anywhere in this file.
//
//               Boolean identity realised per bit:
//                   a ^ b = (a & ~b) | (~a & b)
//
//               Five gate instances per bit, forty gates in total.
//=============================================================================

`timescale 1ns / 1ps
`default_nettype none

(* KEEP_HIERARCHY = "yes" *)
module hash8_xor (
    input  wire [7:0] i_a,      // First operand
    input  wire [7:0] i_b,      // Second operand
    output wire [7:0] o_y       // o_y = i_a XOR i_b
);

    genvar i;
    generate
        for (i = 0; i < 8; i = i + 1) begin : g_xor_bit

            wire not_a_w;       // ~a[i]
            wire not_b_w;       // ~b[i]
            wire term1_w;       //  a[i] & ~b[i]
            wire term2_w;       // ~a[i] &  b[i]

            not u_na  (not_a_w, i_a[i]);
            not u_nb  (not_b_w, i_b[i]);
            and u_t1  (term1_w, i_a[i], not_b_w);
            and u_t2  (term2_w, not_a_w, i_b[i]);
            or  u_out (o_y[i],  term1_w, term2_w);

        end
    endgenerate

endmodule

`default_nettype wire
