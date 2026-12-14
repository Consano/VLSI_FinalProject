// enc_5b6b.v - 5b/6b sub-block of the 8B/10B encoder (combinational)
// edcba : byte bits [4:0], edcba[0] = A (LSB)
// abcdei: 6-bit code, abcdei[5] = a (first bit on the wire)
// rd    : 0 = RD-1, 1 = RD+1
// rd_out is the RD after the 6-bit word and feeds the 3b/4b block.
// Table from the project brief (IBM 8B/10B, Widmer & Franaszek 1983).
module enc_5b6b (
    input  wire [4:0] edcba,
    input  wire       k,        // 1 = K.28 (only control code supported)
    input  wire       rd_in,
    output reg  [5:0] abcdei,
    output wire       rd_out
);
    reg [5:0] code_m;   // RD-1 column
    reg [5:0] code_p;   // RD+1 column

    always @* begin
        if (k) begin
            code_m = 6'b001111;  code_p = 6'b110000;   // K.28
        end else begin
            case (edcba)
                //                RD-1                RD+1
                5'd0 : begin code_m = 6'b100111; code_p = 6'b011000; end // D.00
                5'd1 : begin code_m = 6'b011101; code_p = 6'b100010; end // D.01
                5'd2 : begin code_m = 6'b101101; code_p = 6'b010010; end // D.02
                5'd3 : begin code_m = 6'b110001; code_p = 6'b110001; end // D.03 neutral
                5'd4 : begin code_m = 6'b110101; code_p = 6'b001010; end // D.04
                5'd5 : begin code_m = 6'b101001; code_p = 6'b101001; end // D.05 neutral
                5'd6 : begin code_m = 6'b011001; code_p = 6'b011001; end // D.06 neutral
                5'd7 : begin code_m = 6'b111000; code_p = 6'b000111; end // D.07 balanced, RD-dependent
                5'd8 : begin code_m = 6'b111001; code_p = 6'b000110; end // D.08
                5'd9 : begin code_m = 6'b100101; code_p = 6'b100101; end // D.09 neutral
                5'd10: begin code_m = 6'b010101; code_p = 6'b010101; end // D.10 neutral
                5'd11: begin code_m = 6'b110100; code_p = 6'b110100; end // D.11 neutral
                5'd12: begin code_m = 6'b001101; code_p = 6'b001101; end // D.12 neutral
                5'd13: begin code_m = 6'b101100; code_p = 6'b101100; end // D.13 neutral
                5'd14: begin code_m = 6'b011100; code_p = 6'b011100; end // D.14 neutral
                5'd15: begin code_m = 6'b010111; code_p = 6'b101000; end // D.15
                5'd16: begin code_m = 6'b011011; code_p = 6'b100100; end // D.16
                5'd17: begin code_m = 6'b100011; code_p = 6'b100011; end // D.17 neutral
                5'd18: begin code_m = 6'b010011; code_p = 6'b010011; end // D.18 neutral
                5'd19: begin code_m = 6'b110010; code_p = 6'b110010; end // D.19 neutral
                5'd20: begin code_m = 6'b001011; code_p = 6'b001011; end // D.20 neutral
                5'd21: begin code_m = 6'b101010; code_p = 6'b101010; end // D.21 neutral
                5'd22: begin code_m = 6'b011010; code_p = 6'b011010; end // D.22 neutral
                5'd23: begin code_m = 6'b111010; code_p = 6'b000101; end // D.23
                5'd24: begin code_m = 6'b110011; code_p = 6'b001100; end // D.24
                5'd25: begin code_m = 6'b100110; code_p = 6'b100110; end // D.25 neutral
                5'd26: begin code_m = 6'b010110; code_p = 6'b010110; end // D.26 neutral
                5'd27: begin code_m = 6'b110110; code_p = 6'b001001; end // D.27
                5'd28: begin code_m = 6'b001110; code_p = 6'b001110; end // D.28 neutral
                5'd29: begin code_m = 6'b101110; code_p = 6'b010001; end // D.29
                5'd30: begin code_m = 6'b011110; code_p = 6'b100001; end // D.30
                default: begin code_m = 6'b101011; code_p = 6'b010100; end // D.31
            endcase
        end
        abcdei = rd_in ? code_p : code_m;
    end

    // 3 ones = balanced, RD unchanged. 4 or 2 ones = +/-2, RD flips
    // (the tables always pick the word that pulls RD back toward balance).
    wire [2:0] ones = abcdei[5] + abcdei[4] + abcdei[3]
                    + abcdei[2] + abcdei[1] + abcdei[0];
    assign rd_out = (ones == 3'd3) ? rd_in : ~rd_in;
endmodule
