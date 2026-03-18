//=============================================================================
// File        : hash8_adder.v
// Project     : 8-bit Gate-Level Hash Engine (hash8)
// Board       : Digilent Basys 3 (xc7a35tcpg236-1)
//
// Description : 8-bit ripple-carry adder built from and / or / not gate
//               primitives only.  The Verilog + operator is deliberately NOT
//               used anywhere in this file.
//
//               Per-bit full adder equations:
//                   P[i]   = A[i] ^ B[i]              (built from AND/OR/NOT)
//                   G[i]   = A[i] & B[i]
//                   S[i]   = P[i] ^ C[i]              (built from AND/OR/NOT)
//                   C[i+1] = G[i] | (P[i] & C[i])
//
//               The result is 9 bits wide: o_sum[7:0] is the sum and
//               o_sum[8] is the carry-out.  Modular reduction is NOT done
//               here -- it is a separate, explicit step performed by
//               hash8_mod, so that the carry path stays visible to the
//               synthesiser and no implicit width truncation can occur.
//=============================================================================

`timescale 1ns / 1ps
`default_nettype none

(* KEEP_HIERARCHY = "yes" *)
module hash8_adder (
    input  wire [7:0] i_a,      // Addend A
    input  wire [7:0] i_b,      // Addend B
    input  wire       i_cin,    // Carry in (tie to 1'b0 for a plain add)
    output wire [8:0] o_sum     // {carry_out, sum[7:0]}
);

    // Carry chain: c_w[0] is the carry-in, c_w[8] is the carry-out.
    wire [8:0] c_w;

    assign c_w[0] = i_cin;

    genvar i;
    generate
        for (i = 0; i < 8; i = i + 1) begin : g_full_adder

            wire not_a_w, not_b_w, t1_w, t2_w;      // propagate build-up
            wire p_w, g_w;                          // propagate / generate
            wire not_c_w, not_p_w, t3_w, t4_w;      // sum build-up
            wire pc_w;                              // P & Cin

            // ---- P = A XOR B, from AND/OR/NOT only -------------------------
            not u_na (not_a_w, i_a[i]);
            not u_nb (not_b_w, i_b[i]);
            and u_t1 (t1_w, i_a[i], not_b_w);
            and u_t2 (t2_w, not_a_w, i_b[i]);
            or  u_p  (p_w,  t1_w, t2_w);

            // ---- G = A AND B ----------------------------------------------
            and u_g  (g_w, i_a[i], i_b[i]);

            // ---- SUM = P XOR Cin, from AND/OR/NOT only ---------------------
            not u_nc (not_c_w, c_w[i]);
            not u_np (not_p_w, p_w);
            and u_t3 (t3_w, p_w, not_c_w);
            and u_t4 (t4_w, not_p_w, c_w[i]);
            or  u_s  (o_sum[i], t3_w, t4_w);

            // ---- Cout = G OR (P AND Cin) -----------------------------------
            and u_pc (pc_w, p_w, c_w[i]);
            or  u_co (c_w[i+1], g_w, pc_w);

        end
    endgenerate

    // Carry-out exposed as the ninth bit.
    assign o_sum[8] = c_w[8];

endmodule

`default_nettype wire
