// enc_3b4b.v - 3b/4b sub-block of the 8B/10B encoder (combinational)
// hgf  : byte bits [7:5], hgf[2] = H
// x    : byte bits [4:0], only used for the A7 rule
// fghj : 4-bit code, fghj[3] = f (first of these bits on the wire)
// rd_in must be the RD after the 6-bit word (rd_mid), not the RD at the
// start of the symbol. Using the starting RD is the common 8B/10B bug.
module enc_3b4b (
    input  wire [2:0] hgf,
    input  wire [4:0] x,
    input  wire       k,        // 1 = K.28.y
    input  wire       rd_in,
    output reg  [3:0] fghj,
    output wire       rd_out    // RD at the end of the full symbol
);
    reg [3:0] code_m;   // RD-1 column
    reg [3:0] code_p;   // RD+1 column

    // D.x.A7 rule: alternate 7 when RD-1 and x = 17, 18, 20, or RD+1 and
    // x = 11, 13, 14. Prevents a 6-bit run across the 6b/4b join.
    wire use_alt = (~rd_in && (x == 5'd17 || x == 5'd18 || x == 5'd20)) ||
                   ( rd_in && (x == 5'd11 || x == 5'd13 || x == 5'd14));

    always @* begin
        if (k) begin
            // K.x.y control table (standard IBM codes, not in the brief).
            // Only K.28.5 is required.
            case (hgf)
                3'd0: begin code_m = 4'b1011; code_p = 4'b0100; end // K.x.0
                3'd1: begin code_m = 4'b0110; code_p = 4'b1001; end // K.x.1
                3'd2: begin code_m = 4'b1010; code_p = 4'b0101; end // K.x.2
                3'd3: begin code_m = 4'b1100; code_p = 4'b0011; end // K.x.3
                3'd4: begin code_m = 4'b1101; code_p = 4'b0010; end // K.x.4
                3'd5: begin code_m = 4'b0101; code_p = 4'b1010; end // K.x.5 (comma)
                3'd6: begin code_m = 4'b1001; code_p = 4'b0110; end // K.x.6
                default: begin code_m = 4'b0111; code_p = 4'b1000; end // K.x.7
            endcase
        end else begin
            case (hgf)
                //                RD-1              RD+1
                3'd0: begin code_m = 4'b1011; code_p = 4'b0100; end // D.x.0
                3'd1: begin code_m = 4'b1001; code_p = 4'b1001; end // D.x.1 neutral
                3'd2: begin code_m = 4'b0101; code_p = 4'b0101; end // D.x.2 neutral
                3'd3: begin code_m = 4'b1100; code_p = 4'b0011; end // D.x.3 balanced, RD-dependent
                3'd4: begin code_m = 4'b1101; code_p = 4'b0010; end // D.x.4
                3'd5: begin code_m = 4'b1010; code_p = 4'b1010; end // D.x.5 neutral
                3'd6: begin code_m = 4'b0110; code_p = 4'b0110; end // D.x.6 neutral
                default: begin
                    if (use_alt) begin code_m = 4'b0111; code_p = 4'b1000; end // D.x.A7
                    else         begin code_m = 4'b1110; code_p = 4'b0001; end // D.x.P7
                end
            endcase
        end
        fghj = rd_in ? code_p : code_m;
    end

    // 2 ones = balanced, RD unchanged. 3 or 1 ones = +/-2, RD flips.
    wire [2:0] ones = fghj[3] + fghj[2] + fghj[1] + fghj[0];
    assign rd_out = (ones == 3'd2) ? rd_in : ~rd_in;
endmodule
