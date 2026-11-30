// SPDX-License-Identifier: GPL-3.0-only
`default_nettype none

// 1280x720 at 60 Hz from a 32-bit frame buffer in the DDR3, in two halves
// that the top level places apart, as ahb_ddr3's are: vid_fetch on PCLK,
// beside ddr3_ctl, and vid_pix on the pixel clock, beside the HDMI pins.
//
// Each line is 160 DDR3 words of eight pixels, 0x00RRGGBB, pixel i of a word
// in its bits 32i+23 to 32i.  At the start of every line the pixel side asks
// for the next visible one -- line y + 1 during line y, line 0 during the
// last blank line -- by moving req_tog with the line's first word address in
// req_addr, and the fetcher reads those 160 words through ddr3_arb into an
// eight-word FIFO of flip-flops, written on PCLK and read on the pixel clock
// with Gray-coded pointers.  It reads no further ahead than the FIFO has room
// for, counting the reads in flight, so the FIFO never overflows and the CPU
// is never held off for more than eight words.  The pixel side moves each
// word into the line buffer two pixels a clock, so a line's fill takes about
// 640 pixel clocks after its first word arrives, of the 1650 it has.
//
// The line buffers are block RAM with both ports on the pixel clock, because
// block RAM written on one clock and read on another reads back wrong in
// this open flow on this chip (TinyNES core-log entry 14): two banks, even
// and odd pixels, each holding both lines, 24 bits wide.  A request is made
// only once the last one's 160 words have all arrived, so each request's
// words are exactly the next 160 the FIFO gives; a line whose pixels are not
// all in when it begins is counted in late and shown with what is there.
//
// The raster is CEA-861's 1280x720p60, 1650 by 750 clocks of 74.25 MHz,
// syncs positive.  BASE is taken at the first blank line, so a frame never
// mixes two buffers.  With enable low nothing is fetched and the picture is
// black.
//
// The 8-bit indexed mode (mode8, taken at the first blank line with BASE)
// shows a 320x180 frame of bytes, line y at BASE + 320 y, each byte an index
// into a 256-entry palette of 0xRRGGBB, scaled four times in each direction:
// visible line y asks for source line y / 4, 10 words, and each byte is
// written into the line buffer as two pixel pairs of its palette colour.
// With scale2 as well (taken with mode8), the frame is 640x360 bytes, line
// y at BASE + 640 y, scaled twice: visible line y asks for source line y / 2,
// 20 words, and each byte is one pixel pair.
// The palette is block RAM on the pixel clock, written through pal_tog and
// pal_data ({index, 0xRRGGBB}) as BASE is, and read two clocks behind the
// line-buffer writer, which every write in either mode now follows.
//
// Every input of the three block RAMs -- write enable, address and data, and
// read address -- reaches them through a falling-edge register (vid_negff).
// pix_clk is on general routing, because hdmi_pll's outputs reach no global
// clock (TOOL-075), and it arrives at the RAMs up to about 1.5 ns after the
// flip-flops that feed them; launched on the same rising edge, a RAM input
// could change before the RAM had taken its old value, a hold race that put
// one-pixel faults in the line buffers and wrong bits in whole palette
// entries, varying by seed (VIDEO-005, VIDEO-007).  Launched on the falling
// edge, each input holds for half a period after the rising edge the RAM
// takes it on, and the RAM still sees on edge N + 1 what was computed on
// edge N, so the unit's timing is unchanged clock for clock.  The memories
// carry no_rw_check so that Yosys puts nothing between these registers and
// the RAMs; the registers it adds otherwise were the ones that raced.
//
// Simulation-only: MUT_PAIR writes each pixel pair swapped, MUT_ROW8 asks
// for source line y / 8 in the 8-bit mode, and MUT_ROW2 for line y / 4 in its
// 2x scale; the video bench (tb_video.v) must fail all three.  VID_RAM_SKEW
// clocks the RAMs 1 ns after pix_clk, as the board's routing does, and
// MUT_POSLAUNCH feeds them straight from the rising-edge registers, the old
// launch, which the bench must fail under that skew.

// ---- a falling-edge register for the RAMs' inputs ---------------------------
// An instantiated DFFN under Yosys: written as always @(negedge), Yosys can
// fold logic into it and build a rising-edge flop behind a LUT1 inverting the
// clock on fabric routing (TOOL-051).
module vid_negff #(parameter integer W = 1) (
    input  wire         clk,
    input  wire [W-1:0] d,
    output wire [W-1:0] q
);
`ifdef MUT_POSLAUNCH
    assign q = d;
`elsif YOSYS
    genvar i;
    generate for (i = 0; i < W; i = i + 1) begin : b
        DFFN ff (.CLK(clk), .D(d[i]), .Q(q[i]));
    end endgenerate
`else
    reg [W-1:0] r = {W{1'b0}};
    always @(negedge clk) r <= d;
    assign q = r;
`endif
endmodule

// ---- PCLK: the fetcher and the FIFO's write side ----------------------------
module vid_fetch (
    input  wire           pclk,
    input  wire           rst,              // ctrl_glue's x_rst
    input  wire           req_tog,          // pix_clk
    input  wire [24:0]    req_addr,         // still from req_tog's move
    input  wire [7:0]     req_len,          // words of the line, still with req_addr
    output reg            v_valid = 1'b0,
    input  wire           v_ready,
    output reg  [24:0]    v_addr = 25'd0,
    input  wire           v_rvalid,
    input  wire [255:0]   v_rdata,
    output reg  [2047:0]  f_mem = 2048'd0,  // the FIFO's eight words
    output reg  [3:0]     f_wg = 4'd0,      // its write pointer, Gray
    input  wire [3:0]     f_rg              // its read pointer, Gray, pix_clk
);
    function [3:0] g2b(input [3:0] g);
        g2b = {g[3], g[3] ^ g[2], g[3] ^ g[2] ^ g[1], g[3] ^ g[2] ^ g[1] ^ g[0]};
    endfunction
    function [3:0] b2g(input [3:0] b);
        b2g = b ^ {1'b0, b[3:1]};
    endfunction

    reg [2:0] r_s = 3'd0;                   // req_tog through two flops, and the last
    reg [3:0] rg_s1 = 4'd0, rg_s2 = 4'd0;   // the read pointer, synchronised
    reg [3:0] f_w = 4'd0;                   // the write pointer, binary
    reg [7:0] left = 8'd0;                  // words of this request not yet asked for
    reg [3:0] flight = 4'd0;                // asked for, not yet in the FIFO
    wire [3:0] occ = f_w - g2b(rg_s2);      // in the FIFO, as far as PCLK can tell
    wire       take = v_valid && v_ready;
    wire [7:0] left_n = left - take;
    // in flight plus in the FIFO after this edge: a read taken adds one, a
    // word arriving moves one from flight to the FIFO
    wire [4:0] used_n = flight + occ + take;

    always @(posedge pclk) begin
        r_s <= {r_s[1:0], req_tog};
        rg_s1 <= f_rg;
        rg_s2 <= rg_s1;
        if (take)
            v_addr <= v_addr + 1'b1;
        left <= left_n;
        flight <= flight + take - v_rvalid;
        if (r_s[2] ^ r_s[1]) begin          // a new line: nothing of the last is left
            v_addr <= req_addr;
            left <= req_len;
        end
        v_valid <= (r_s[2] ^ r_s[1]) || (left_n != 8'd0 && used_n < 5'd8);
        if (v_rvalid) begin
            f_mem[256*f_w[2:0] +: 256] <= v_rdata;
            f_w <= f_w + 1'b1;
            f_wg <= b2g(f_w + 1'b1);
        end
        if (rst) begin
            r_s <= {3{req_tog}};
            v_valid <= 1'b0;
            left <= 8'd0;
            flight <= 4'd0;
        end
    end

`ifndef SYNTHESIS
    always @(posedge pclk)
        if (!rst && (r_s[2] ^ r_s[1]) && (left != 8'd0 || flight != 4'd0))
            $fatal(1, "vid_fetch: a line was asked for before the last had arrived");
    always @(posedge pclk)
        if (!rst && v_rvalid && occ == 4'd8)
            $fatal(1, "vid_fetch: a word arrived to a full FIFO");
`endif
endmodule

// ---- the pixel clock: raster, line buffers, the FIFO's read side ------------
module vid_pix #(
    parameter integer WORDS = 160,
    // how far this unit's raster leads the transmitter's cx/cy (see the
    // cx_in/cy_in comment); the bench pins it to 0 to drive its own
    parameter integer LEAD = 2
) (
    input  wire           pix_clk,
    input  wire           pix_rst,
    // the bus side's registers (exts_video), on bus_clk
    input  wire           enable,
    input  wire [24:0]    base_line,
    input  wire           base_tog,
    output reg            base_ack = 1'b0,
    output reg            vbl_tog = 1'b0,
    output reg            in_vbl = 1'b0,
    output reg  [15:0]    late = 16'd0,
    // The transmitter's raster (hdl-util's hdmi.sv).  It presents cx/cy for
    // the pixel whose colour it samples next clock, so this unit's own raster
    // runs LEAD pixels ahead of it: one for this register and one for the
    // pairing of the colour with the mode computed from the transmitter's cx
    // (TinyNES's video.sv takes the same lead for the same reason).
    input  wire [10:0]    cx_in,
    input  wire [9:0]     cy_in,
    input  wire           mode8,            // bus_clk: the 8-bit indexed mode
    input  wire           scale2,           // bus_clk: with mode8, 640x360 at 2x
    input  wire [31:0]    pal_data,         // bus_clk: {index, 0xRRGGBB}, still from pal_tog's move
    input  wire           pal_tog,
    output reg            pal_ack = 1'b0,
    // the fetcher
    output reg            req_tog = 1'b0,
    output reg  [24:0]    req_addr = 25'd0,
    output reg  [7:0]     req_len = 8'd0,
    input  wire [2047:0]  f_mem,            // PCLK; a word is still once f_wg says it is in
    input  wire [3:0]     f_wg,             // PCLK
    output reg  [3:0]     f_rg = 4'd0,
    // to dvi_tx
    output reg  [23:0]    rgb = 24'd0,
    output reg            de = 1'b0,
    output reg            hs = 1'b0,
    output reg            vs = 1'b0
);
    localparam [7:0] WORDS8 = WORDS[7:0];         // a 32-bit line's words, as req_len carries them
    localparam integer H_ACTIVE = 1280, H_TOTAL = 1650, HS_START = 1390, HS_END = 1430;
    localparam integer V_ACTIVE = 720,  V_TOTAL = 750,  VS_START = 725,  VS_END = 730;
    localparam [10:0]  LEAD_WRAP = H_TOTAL - LEAD;

    function [3:0] b2g(input [3:0] b);
        b2g = b ^ {1'b0, b[3:1]};
    endfunction

    // ---- the registers, synchronised ----
    reg [1:0]  en_s = 2'b00;
    reg [1:0]  m8_s = 2'b00;
    reg        m8_cur = 1'b0;               // this frame's mode
    reg [1:0]  m2_s = 2'b00;
    reg        m2_cur = 1'b0;               // and its 8-bit scale: 2x, not 4x
    reg [2:0]  bt_s = 3'd0;
    reg [2:0]  pt_s = 3'd0;
    reg [24:0] base_pend = 25'h1f80000, base_cur = 25'h1f80000;   // BASE's reset value
    reg        pend = 1'b0;

    // ---- the raster ----
    reg [10:0] cx = 11'd0;
    reg [9:0]  cy = 10'd0;
    wire       line_start = (cx == 11'd0);

    // ---- the fill ----
    reg [3:0]  wg_s1 = 4'd0, wg_s2 = 4'd0;
    reg [3:0]  f_r = 4'd0;                  // the read pointer, binary
    wire       f_any = (b2g(f_r) != wg_s2);
    reg        filling = 1'b0;
    reg [1:0]  done = 2'b00;                // line buffer b holds a whole line
    reg        wbuf = 1'b0;
    reg [9:0]  wptr = 10'd0;                // pixel pair being written
    reg [255:0] wd = 256'd0;                // the word being written
    reg [5:0]  wsub = 6'd0;                 // its pixel pair
    reg        wv = 1'b0;                   // wd holds pairs not yet written
    reg [7:0]  words_in = 8'd0;             // of this request
    reg        f_m8 = 1'b0;                 // this request is a line of the 8-bit mode
    reg        f_m2 = 1'b0;                 // at 2x, a byte to a pair
    reg [7:0]  f_len = 8'd0;                // and its words
    // the writer's two stages behind wv: the pair, or the byte and then its
    // palette colour, with where it goes
    reg        s1_v = 1'b0, s2_v = 1'b0, s1_m8 = 1'b0, s2_m8 = 1'b0;
    reg        s1_buf = 1'b0, s2_buf = 1'b0;
    reg [9:0]  s1_ptr = 10'd0, s2_ptr = 10'd0;
    reg [23:0] s1_e = 24'd0, s1_o = 24'd0, s2_e = 24'd0, s2_o = 24'd0;
    reg [7:0]  s1_idx = 8'd0;
    // the palette: written from pal_data, read by the writer, both on pix_clk
    // no_rw_check: a read of the entry being written may see the old colour
    // or the new for that one clock.  Without it Yosys emulates read-first
    // by delaying every write a clock through rising-edge registers at the
    // RAM's pins, after ram_in, which brings the hold race back (VIDEO-007).
    (* no_rw_check *)
    reg [23:0] pal_mem [0:255];
    reg [23:0] pal_q = 24'd0;
    reg        pal_we = 1'b0;
    reg [7:0]  pal_wa = 8'd0;
    reg [23:0] pal_wd = 24'd0;

    // the line buffers: pixel pair p of buffer b at {b, p}, even and odd
    // no_rw_check as pal_mem's: the writer fills the next line's buffer
    // while the display reads this line's, so one address is never both
    (* no_rw_check *)
    reg [23:0] even_mem [0:2047];
    (* no_rw_check *)
    reg [23:0] odd_mem  [0:2047];
    reg [23:0] even_q = 24'd0, odd_q = 24'd0;

    // the RAMs' clock, and their inputs a half period behind the registers
    // that compute them (see the header)
    wire       ram_clk;
`ifdef VID_RAM_SKEW
    assign #1 ram_clk = pix_clk;
`else
    assign ram_clk = pix_clk;
`endif
    wire        lb_we;
    wire [10:0] lb_wa, lb_ra;
    wire [23:0] lb_wde, lb_wdo;
    wire        pm_we;
    wire [7:0]  pm_wa, pm_ra;
    wire [23:0] pm_wd;
    vid_negff #(.W(1 + 11 + 24 + 24 + 11 + 1 + 8 + 24 + 8)) ram_in (
        .clk(pix_clk),
        .d({s2_v, s2_buf, s2_ptr, s2_m8 ? pal_q : s2_e, s2_m8 ? pal_q : s2_o,
            cy[0], cx[10:1], pal_we, pal_wa, pal_wd, s1_idx}),
        .q({lb_we, lb_wa, lb_wde, lb_wdo, lb_ra, pm_we, pm_wa, pm_wd, pm_ra}));

    wire       pair_last = f_m2 ? (wsub[4:0] == 5'd31) :
                           f_m8 ? (wsub == 6'd63) : (wsub[1:0] == 2'd3);
    wire       pop = filling && f_any && (!wv || pair_last);

    // the visible line's next visible and its buffer
    wire       want = (cy == V_TOTAL - 1) || (cy < V_ACTIVE - 1);
    wire [9:0] ny = (cy == V_TOTAL - 1) ? 10'd0 : cy + 1'b1;
`ifdef MUT_ROW8
    wire [7:0] sy = {1'b0, ny[9:3]};            // the mutant: source line y / 8
`else
    wire [7:0] sy = ny[9:2];                    // the 8-bit mode's source line
`endif
`ifdef MUT_ROW2
    wire [8:0] sy2 = {1'b0, ny[9:2]};           // the mutant: source line y / 4
`else
    wire [8:0] sy2 = ny[9:1];                   // the 2x scale's source line
`endif

    // display pipeline: stage 1 has the buffers' outputs, stage 2 the pixel
    reg        de1 = 1'b0, hs1 = 1'b0, vs1 = 1'b0, odd1 = 1'b0, on1 = 1'b0;

    always @(posedge pix_clk) begin
        en_s <= {en_s[0], enable};
        m8_s <= {m8_s[0], mode8};
        m2_s <= {m2_s[0], scale2};
        bt_s <= {bt_s[1:0], base_tog};
        pt_s <= {pt_s[1:0], pal_tog};
        // a palette entry: pal_data has been still since pal_tog moved
        pal_we <= 1'b0;
        if (pt_s[2] ^ pt_s[1]) begin
            pal_we <= 1'b1;
            pal_wa <= pal_data[31:24];
            pal_wd <= pal_data[23:0];
            pal_ack <= pt_s[1];
        end
        if (bt_s[2] ^ bt_s[1]) begin
            base_pend <= base_line;
            pend <= 1'b1;
        end

        // raster: the transmitter's position, led by LEAD and wrapping into
        // the next line and frame as its counters do
        if (cx_in >= LEAD_WRAP) begin
            cx <= cx_in - LEAD_WRAP;
            cy <= (cy_in == V_TOTAL - 1) ? 10'd0 : cy_in + 1'b1;
        end else begin
            cx <= cx_in + LEAD;
            cy <= cy_in;
        end

        if (line_start && cy == V_ACTIVE) begin     // the first blank line
            vbl_tog <= ~vbl_tog;
            in_vbl <= 1'b1;
            m8_cur <= m8_s[1];
            m2_cur <= m2_s[1];
            if (pend || (bt_s[2] ^ bt_s[1])) begin
                base_cur <= (bt_s[2] ^ bt_s[1]) ? base_line : base_pend;
                pend <= 1'b0;
                base_ack <= bt_s[1];
            end
        end
        if (line_start && cy == 10'd0)
            in_vbl <= 1'b0;
        if (line_start && cy < V_ACTIVE && en_s[1] && !done[cy[0]])
            late <= late + 1'b1;

        // a fill is asked for at the start of a line, once the last is in
        if (line_start && want && en_s[1] && !filling) begin
            if (m8_cur && m2_cur) begin
                req_addr <= base_cur + {sy2, 4'd0} + {sy2, 2'd0};  // + 20 sy2
                req_len <= 8'd20;
            end else if (m8_cur) begin
                req_addr <= base_cur + {sy, 3'd0} + {sy, 1'b0};  // + 10 sy
                req_len <= 8'd10;
            end else begin
                req_addr <= base_cur + {ny, 7'd0} + {ny, 5'd0};  // + 160 ny
                req_len <= WORDS8;
            end
            f_m8 <= m8_cur;
            f_m2 <= m8_cur && m2_cur;
            f_len <= !m8_cur ? WORDS8 : m2_cur ? 8'd20 : 8'd10;
            req_tog <= ~req_tog;
            filling <= 1'b1;
            wbuf <= ny[0];
            done[ny[0]] <= 1'b0;
            wptr <= 10'd0;
            words_in <= 8'd0;
        end

        // the FIFO's words into the line buffer, a pixel pair a clock
        wg_s1 <= f_wg;
        wg_s2 <= wg_s1;
        // stage 1: the pair, or the byte whose colour the pair is
        s1_v <= wv;
        s1_buf <= wbuf;
        s1_ptr <= wptr;
        s1_m8 <= f_m8;
        s1_idx <= f_m2 ? wd[8*wsub[4:0] +: 8] : wd[8*wsub[5:1] +: 8];
`ifdef MUT_PAIR
        s1_e <= wd[64*wsub[1:0] + 32 +: 24];    // the pair swapped
        s1_o <= wd[64*wsub[1:0] +: 24];
`else
        s1_e <= wd[64*wsub[1:0] +: 24];
        s1_o <= wd[64*wsub[1:0] + 32 +: 24];
`endif
        // stage 2: the palette's colour is read (below); then the write
        s2_v <= s1_v;
        s2_buf <= s1_buf;
        s2_ptr <= s1_ptr;
        s2_m8 <= s1_m8;
        s2_e <= s1_e;
        s2_o <= s1_o;
        // the write itself is the line buffers' block, a clock on (ram_in)
        if (wv) begin
            wptr <= wptr + 1'b1;
            wsub <= wsub + 1'b1;
            if (pair_last) begin
                wv <= 1'b0;
                // done two clocks before the last pair is written: the
                // buffer is not read before the next line begins
                if (words_in == f_len) begin
                    filling <= 1'b0;
                    done[wbuf] <= 1'b1;
                end
            end
        end
        if (pop) begin
            wd <= f_mem[256*f_r[2:0] +: 256];
            wv <= 1'b1;
            wsub <= 6'd0;
            words_in <= words_in + 1'b1;
            f_r <= f_r + 1'b1;
            f_rg <= b2g(f_r + 1'b1);
        end

        // display: both banks are read at the pair (below); choose the half
        de1 <= (cx < H_ACTIVE) && (cy < V_ACTIVE);
        hs1 <= (cx >= HS_START) && (cx < HS_END);
        vs1 <= (cy >= VS_START) && (cy < VS_END);
        odd1 <= cx[0];
        on1 <= en_s[1];
        rgb <= (de1 && on1) ? (odd1 ? odd_q : even_q) : 24'd0;
        de <= de1;
        hs <= hs1;
        vs <= vs1;

        if (pix_rst) begin
            cx <= 11'd0;
            cy <= 10'd0;
            filling <= 1'b0;
            done <= 2'b00;
            wv <= 1'b0;
            pend <= 1'b0;
            f_r <= 4'd0;
            f_rg <= 4'd0;
            late <= 16'd0;
            s1_v <= 1'b0;
            s2_v <= 1'b0;
            m8_cur <= 1'b0;
            m2_cur <= 1'b0;
        end
    end

    // The block RAMs, each one write port and one registered read, both on
    // the pixel clock (ae350_clock_check.py refuses one on two clocks), and
    // every input from ram_in.  The line buffers: stage 2's pair, or its
    // palette colour, at {buffer, pair}; the display's read at the pair.
    always @(posedge ram_clk) begin
        if (lb_we) begin
            even_mem[lb_wa] <= lb_wde;
            odd_mem[lb_wa]  <= lb_wdo;
        end
        even_q <= even_mem[lb_ra];
        odd_q  <= odd_mem[lb_ra];
    end

    // the palette: an entry from pal_data, and stage 1's byte's colour
    always @(posedge ram_clk) begin
        if (pm_we)
            pal_mem[pm_wa] <= pm_wd;
        pal_q <= pal_mem[pm_ra];
    end
endmodule

`default_nettype wire
