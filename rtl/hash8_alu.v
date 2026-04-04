//=============================================================================
// File        : hash8_alu.v
// Project     : 8-bit Gate-Level Hash Engine (hash8)
// Board       : Digilent Basys 3 (xc7a35tcpg236-1)
//
// Description : Purely combinational compression-round ALU.  Given the eight
//               working variables A..H plus the round constant K[i] and the
//               schedule word W[i], it produces T1 and T2 for that round.
//
//                   Sigma0(A)  = ROTR1(A) ^ ROTR2(A) ^ ROTR3(A)
//                   Sigma1(E)  = ROTR1(E) ^ ROTR3(E) ^ ROTR5(E)
//                   Ch(E,F,G)  = (E & F) ^ (~E & G)
//                   Maj(A,B,C) = (A & B) ^ (A & C) ^ (B & C)
//                   T1         = H + Sigma1 + Ch + K + W   (mod 256)
//                   T2         = Sigma0 + Maj              (mod 256)
//
//               Every rotation, XOR, AND, NOT, addition and modular reduction
//               is an explicit sub-module or gate primitive instance.  No
//               behavioural + or ^ operator appears anywhere in this file.
//
//               Because addition mod 256 is associative, reducing after each
//               partial sum gives the same result as one wide sum reduced at
//               the end, while keeping every adder exactly 8 bits wide.
//
// Instance cost: 8 x hash8_rotr, 7 x hash8_xor, 5 x hash8_adder,
//                5 x hash8_mod, 32 AND gates, 8 NOT gates.
//=============================================================================

`timescale 1ns / 1ps
`default_nettype none

(* KEEP_HIERARCHY = "yes" *)
module hash8_alu (
    input  wire [7:0] i_a,      // Working variable A
    input  wire [7:0] i_b,      // Working variable B
    input  wire [7:0] i_c,      // Working variable C
    input  wire [7:0] i_e,      // Working variable E
    input  wire [7:0] i_f,      // Working variable F
    input  wire [7:0] i_g,      // Working variable G
    input  wire [7:0] i_h,      // Working variable H
    input  wire [7:0] i_k,      // Round constant K[round]
    input  wire [7:0] i_w,      // Message schedule word W[round]
    output wire [7:0] o_t1,     // T1 (mod 256)
    output wire [7:0] o_t2      // T2 (mod 256)
);

    //-------------------------------------------------------------------------
    // Sigma0(A) = ROTR1(A) ^ ROTR2(A) ^ ROTR3(A)
    //-------------------------------------------------------------------------
    wire [7:0] a_rotr1_w, a_rotr2_w, a_rotr3_w;
    wire [7:0] sigma0_p_w;      // partial: ROTR1 ^ ROTR2
    wire [7:0] sigma0_w;

    hash8_rotr #(.SHIFT(1)) u_rotr_a1 (.i_x(i_a), .o_y(a_rotr1_w));
    hash8_rotr #(.SHIFT(2)) u_rotr_a2 (.i_x(i_a), .o_y(a_rotr2_w));
    hash8_rotr #(.SHIFT(3)) u_rotr_a3 (.i_x(i_a), .o_y(a_rotr3_w));

    hash8_xor u_xor_s0a (.i_a(a_rotr1_w),  .i_b(a_rotr2_w), .o_y(sigma0_p_w));
    hash8_xor u_xor_s0b (.i_a(sigma0_p_w), .i_b(a_rotr3_w), .o_y(sigma0_w));

    //-------------------------------------------------------------------------
    // Sigma1(E) = ROTR1(E) ^ ROTR3(E) ^ ROTR5(E)
    //-------------------------------------------------------------------------
    wire [7:0] e_rotr1_w, e_rotr3_w, e_rotr5_w;
    wire [7:0] sigma1_p_w;      // partial: ROTR1 ^ ROTR3
    wire [7:0] sigma1_w;

    hash8_rotr #(.SHIFT(1)) u_rotr_e1 (.i_x(i_e), .o_y(e_rotr1_w));
    hash8_rotr #(.SHIFT(3)) u_rotr_e3 (.i_x(i_e), .o_y(e_rotr3_w));
    hash8_rotr #(.SHIFT(5)) u_rotr_e5 (.i_x(i_e), .o_y(e_rotr5_w));

    hash8_xor u_xor_s1a (.i_a(e_rotr1_w),  .i_b(e_rotr3_w), .o_y(sigma1_p_w));
    hash8_xor u_xor_s1b (.i_a(sigma1_p_w), .i_b(e_rotr5_w), .o_y(sigma1_w));

    //-------------------------------------------------------------------------
    // Ch(E,F,G) = (E & F) ^ (~E & G)      -- gate primitives only
    //-------------------------------------------------------------------------
    wire [7:0] e_and_f_w;
    wire [7:0] note_and_g_w;
    wire [7:0] ch_w;

    genvar ci;
    generate
        for (ci = 0; ci < 8; ci = ci + 1) begin : g_ch_bit
            wire not_e_w;
            not u_ne (not_e_w, i_e[ci]);
            and u_ef (e_and_f_w[ci],    i_e[ci],  i_f[ci]);
            and u_eg (note_and_g_w[ci], not_e_w,  i_g[ci]);
        end
    endgenerate

    hash8_xor u_xor_ch (.i_a(e_and_f_w), .i_b(note_and_g_w), .o_y(ch_w));

    //-------------------------------------------------------------------------
    // Maj(A,B,C) = (A & B) ^ (A & C) ^ (B & C)   -- gate primitives only
    //-------------------------------------------------------------------------
    wire [7:0] a_and_b_w, a_and_c_w, b_and_c_w;
    wire [7:0] maj_p_w;         // partial: (A&B) ^ (A&C)
    wire [7:0] maj_w;

    genvar mi;
    generate
        for (mi = 0; mi < 8; mi = mi + 1) begin : g_maj_bit
            and u_ab (a_and_b_w[mi], i_a[mi], i_b[mi]);
            and u_ac (a_and_c_w[mi], i_a[mi], i_c[mi]);
            and u_bc (b_and_c_w[mi], i_b[mi], i_c[mi]);
        end
    endgenerate

    hash8_xor u_xor_mja (.i_a(a_and_b_w), .i_b(a_and_c_w), .o_y(maj_p_w));
    hash8_xor u_xor_mjb (.i_a(maj_p_w),   .i_b(b_and_c_w), .o_y(maj_w));

    //-------------------------------------------------------------------------
    // T1 = H + Sigma1(E) + Ch(E,F,G) + K[i] + W[i]   (mod 256)
    //
    // Four chained 8-bit ripple-carry adders, each followed by an explicit
    // mod-256 reduction.  This is the critical path of the design.
    //-------------------------------------------------------------------------
    wire [8:0] t1_s1_w, t1_s2_w, t1_s3_w, t1_s4_w;   // 9-bit adder results
    wire [7:0] t1_m1_w, t1_m2_w, t1_m3_w;            // reduced partials

    hash8_adder u_add_t1a (.i_a(i_h),     .i_b(sigma1_w), .i_cin(1'b0), .o_sum(t1_s1_w));
    hash8_mod   u_mod_t1a (.i_x(t1_s1_w), .o_y(t1_m1_w));

    hash8_adder u_add_t1b (.i_a(t1_m1_w), .i_b(ch_w),     .i_cin(1'b0), .o_sum(t1_s2_w));
    hash8_mod   u_mod_t1b (.i_x(t1_s2_w), .o_y(t1_m2_w));

    hash8_adder u_add_t1c (.i_a(t1_m2_w), .i_b(i_k),      .i_cin(1'b0), .o_sum(t1_s3_w));
    hash8_mod   u_mod_t1c (.i_x(t1_s3_w), .o_y(t1_m3_w));

    hash8_adder u_add_t1d (.i_a(t1_m3_w), .i_b(i_w),      .i_cin(1'b0), .o_sum(t1_s4_w));
    hash8_mod   u_mod_t1d (.i_x(t1_s4_w), .o_y(o_t1));

    //-------------------------------------------------------------------------
    // T2 = Sigma0(A) + Maj(A,B,C)   (mod 256)
    //-------------------------------------------------------------------------
    wire [8:0] t2_s_w;

    hash8_adder u_add_t2 (.i_a(sigma0_w), .i_b(maj_w), .i_cin(1'b0), .o_sum(t2_s_w));
    hash8_mod   u_mod_t2 (.i_x(t2_s_w),   .o_y(o_t2));

endmodule

`default_nettype wire
