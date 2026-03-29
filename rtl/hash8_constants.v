//=============================================================================
// File        : hash8_constants.v
// Project     : 8-bit Gate-Level Hash Engine (hash8)
// Board       : Digilent Basys 3 (xc7a35tcpg236-1)
//
// Description : Round-constant ROM.  Supplies K[i] for i = 0..31.
//
//               Each constant is the most significant byte of the
//               corresponding 32-bit SHA-256 round constant, i.e.
//                   K8[i] = K32[i] >> 24
//               where K32[i] is the fractional part of the cube root of the
//               i-th prime (FIPS 180-4, section 4.2.2).
//
//               Implemented as a combinational case statement, which Vivado
//               maps to distributed LUT logic -- no block RAM is inferred.
//=============================================================================

`timescale 1ns / 1ps
`default_nettype none

(* KEEP_HIERARCHY = "yes" *)
module hash8_constants (
    input  wire [4:0] i_round,  // Round index 0..31
    output reg  [7:0] o_k       // K[i_round]
);

    always @(*) begin
        case (i_round)
            5'd0 : o_k = 8'h42;   // 0x428a2f98
            5'd1 : o_k = 8'h71;   // 0x71374491
            5'd2 : o_k = 8'hB5;   // 0xb5c0fbcf
            5'd3 : o_k = 8'hE9;   // 0xe9b5dba5
            5'd4 : o_k = 8'h39;   // 0x3956c25b
            5'd5 : o_k = 8'h59;   // 0x59f111f1
            5'd6 : o_k = 8'h92;   // 0x923f82a4
            5'd7 : o_k = 8'hAB;   // 0xab1c5ed5
            5'd8 : o_k = 8'hD8;   // 0xd807aa98
            5'd9 : o_k = 8'h12;   // 0x12835b01
            5'd10: o_k = 8'h24;   // 0x243185be
            5'd11: o_k = 8'h55;   // 0x550c7dc3
            5'd12: o_k = 8'h72;   // 0x72be5d74
            5'd13: o_k = 8'h80;   // 0x80deb1fe
            5'd14: o_k = 8'h9B;   // 0x9bdc06a7
            5'd15: o_k = 8'hC1;   // 0xc19bf174
            5'd16: o_k = 8'hE4;   // 0xe49b69c1
            5'd17: o_k = 8'hEF;   // 0xefbe4786
            5'd18: o_k = 8'h0F;   // 0x0fc19dc6
            5'd19: o_k = 8'h24;   // 0x240ca1cc
            5'd20: o_k = 8'h2D;   // 0x2de92c6f
            5'd21: o_k = 8'h4A;   // 0x4a7484aa
            5'd22: o_k = 8'h5C;   // 0x5cb0a9dc
            5'd23: o_k = 8'h76;   // 0x76f988da
            5'd24: o_k = 8'h98;   // 0x983e5152
            5'd25: o_k = 8'hA8;   // 0xa831c66d
            5'd26: o_k = 8'hB0;   // 0xb00327c8
            5'd27: o_k = 8'hBF;   // 0xbf597fc7
            5'd28: o_k = 8'hC6;   // 0xc6e00bf3
            5'd29: o_k = 8'hD5;   // 0xd5a79147
            5'd30: o_k = 8'h06;   // 0x06ca6351
            5'd31: o_k = 8'h14;   // 0x14292967
            default: o_k = 8'h00;
        endcase
    end

endmodule

`default_nettype wire
