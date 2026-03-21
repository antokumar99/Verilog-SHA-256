//=============================================================================
// File        : hash8_rotr.v
// Project     : 8-bit Gate-Level Hash Engine (hash8)
// Board       : Digilent Basys 3 (xc7a35tcpg236-1)
//
// Description : Parameterised 8-bit right-rotation, ROTR_SHIFT(x).
//
//               Rotation is a ZERO-GATE operation: every output bit is wired
//               straight to an input bit,  out[k] = in[(k + SHIFT) mod 8].
//               Each supported SHIFT value is enumerated explicitly with a
//               generate-if block so the routing is visible in the source and
//               in the elaborated schematic.
//
//               SHIFT values used by this design:
//                   Sigma0(A) : ROTR1, ROTR2, ROTR3
//                   Sigma1(E) : ROTR1, ROTR3, ROTR5
//                   sigma0(x) : ROTR1, ROTR4
//                   sigma1(x) : ROTR2, ROTR5
//
//               Supported range is SHIFT = 1..7.  Any other value is a
//               compile-time error.
//=============================================================================

`timescale 1ns / 1ps
`default_nettype none

(* KEEP_HIERARCHY = "yes" *)
module hash8_rotr #(
    parameter integer SHIFT = 1
)(
    input  wire [7:0] i_x,      // Value to rotate
    output wire [7:0] o_y       // o_y = ROTR_SHIFT(i_x)
);

    generate
        if (SHIFT == 1) begin : g_rot1
            assign o_y[0] = i_x[1]; assign o_y[1] = i_x[2];
            assign o_y[2] = i_x[3]; assign o_y[3] = i_x[4];
            assign o_y[4] = i_x[5]; assign o_y[5] = i_x[6];
            assign o_y[6] = i_x[7]; assign o_y[7] = i_x[0];
        end
        else if (SHIFT == 2) begin : g_rot2
            assign o_y[0] = i_x[2]; assign o_y[1] = i_x[3];
            assign o_y[2] = i_x[4]; assign o_y[3] = i_x[5];
            assign o_y[4] = i_x[6]; assign o_y[5] = i_x[7];
            assign o_y[6] = i_x[0]; assign o_y[7] = i_x[1];
        end
        else if (SHIFT == 3) begin : g_rot3
            assign o_y[0] = i_x[3]; assign o_y[1] = i_x[4];
            assign o_y[2] = i_x[5]; assign o_y[3] = i_x[6];
            assign o_y[4] = i_x[7]; assign o_y[5] = i_x[0];
            assign o_y[6] = i_x[1]; assign o_y[7] = i_x[2];
        end
        else if (SHIFT == 4) begin : g_rot4
            assign o_y[0] = i_x[4]; assign o_y[1] = i_x[5];
            assign o_y[2] = i_x[6]; assign o_y[3] = i_x[7];
            assign o_y[4] = i_x[0]; assign o_y[5] = i_x[1];
            assign o_y[6] = i_x[2]; assign o_y[7] = i_x[3];
        end
        else if (SHIFT == 5) begin : g_rot5
            assign o_y[0] = i_x[5]; assign o_y[1] = i_x[6];
            assign o_y[2] = i_x[7]; assign o_y[3] = i_x[0];
            assign o_y[4] = i_x[1]; assign o_y[5] = i_x[2];
            assign o_y[6] = i_x[3]; assign o_y[7] = i_x[4];
        end
        else if (SHIFT == 6) begin : g_rot6
            assign o_y[0] = i_x[6]; assign o_y[1] = i_x[7];
            assign o_y[2] = i_x[0]; assign o_y[3] = i_x[1];
            assign o_y[4] = i_x[2]; assign o_y[5] = i_x[3];
            assign o_y[6] = i_x[4]; assign o_y[7] = i_x[5];
        end
        else if (SHIFT == 7) begin : g_rot7
            assign o_y[0] = i_x[7]; assign o_y[1] = i_x[0];
            assign o_y[2] = i_x[1]; assign o_y[3] = i_x[2];
            assign o_y[4] = i_x[3]; assign o_y[5] = i_x[4];
            assign o_y[6] = i_x[5]; assign o_y[7] = i_x[6];
        end
        else begin : g_bad_shift
            // Unsupported SHIFT: fail loudly at elaboration rather than
            // silently synthesising a wrong rotation.
            initial begin
                $display("ERROR: hash8_rotr instantiated with SHIFT=%0d (must be 1..7)", SHIFT);
                $finish;
            end
            assign o_y = i_x;
        end
    endgenerate

endmodule

`default_nettype wire
