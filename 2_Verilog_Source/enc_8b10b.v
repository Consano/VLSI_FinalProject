// enc_8b10b.v - registered 8B/10B encoder
// din = HGF EDCBA. On en, encodes din and updates dout, valid and rd.
// dout = a b c d e i f g h j, dout[9] = a (serialiser shifts MSB first).
// rd is the only state: 1 bit, reset to RD-1, updated once per symbol.
module enc_8b10b (
    input  wire       clk,
    input  wire       rst,      // synchronous, active high
    input  wire       en,
    input  wire       k,        // 1 = K.28.y (other K codes not supported)
    input  wire [7:0] din,
    output reg  [9:0] dout,
    output reg        valid,    // dout holds a real symbol
    output reg        rd        // 0 = RD-1, 1 = RD+1, after dout
);
    wire [5:0] abcdei;
    wire [3:0] fghj;
    wire       rd_mid;          // RD between the 6b and 4b words
    wire       rd_next;

    enc_5b6b u5 (.edcba(din[4:0]), .k(k),            .rd_in(rd),
                 .abcdei(abcdei),  .rd_out(rd_mid));
    enc_3b4b u3 (.hgf(din[7:5]),   .x(din[4:0]), .k(k), .rd_in(rd_mid),
                 .fghj(fghj),      .rd_out(rd_next));

    always @(posedge clk) begin
        if (rst) begin
            rd    <= 1'b0;          // RD-1
            dout  <= 10'b0;
            valid <= 1'b0;
        end else if (en) begin
            dout  <= {abcdei, fghj};
            rd    <= rd_next;
            valid <= 1'b1;
        end
    end
endmodule
