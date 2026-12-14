// tx_top.v - encoder + serialiser on one bit clock
// A mod-10 counter drives load. On each load edge the serialiser takes the
// symbol already in the encoder register and the encoder registers the next
// byte, giving a fixed one-symbol delay from din to sout.
module tx_top (
    input  wire       clk,        // bit clock
    input  wire       rst,
    input  wire [7:0] din,
    input  wire       k,
    output wire       take,       // din/k sampled on this edge
    output wire       sout,
    output wire       sout_valid,
    output wire       sym_start,  // high while bit a is on sout
    output wire       rd          // encoder RD after the latest symbol
);
    reg  [3:0] cnt;
    wire       load = (cnt == 4'd9);
    wire [9:0] sym;
    wire       sym_valid;

    always @(posedge clk) begin
        if (rst)       cnt <= 4'd9;   // load on the first clock after reset
        else if (load) cnt <= 4'd0;
        else           cnt <= cnt + 4'd1;
    end

    assign take      = load & ~rst;
    assign sym_start = (cnt == 4'd0);

    enc_8b10b u_enc (.clk(clk), .rst(rst), .en(take), .k(k), .din(din),
                     .dout(sym), .valid(sym_valid), .rd(rd));

    serializer u_ser (.clk(clk), .rst(rst), .load(load), .sym(sym),
                      .sym_valid(sym_valid), .sout(sout),
                      .sout_valid(sout_valid));
endmodule
