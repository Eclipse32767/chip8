const std = @import("std");
const sdl = @cImport({
    @cInclude("SDL2/SDL.h");
});

const QuadNibble = packed struct {
    a: u4,
    b: u4,
    c: u4,
    d: u4,
    fn parse(from: BytePair) QuadNibble {
        var res: QuadNibble = @bitCast(from); //work around endianness jank
        var tmp = res.a;
        res.a = res.b;
        res.b = tmp;
        tmp = res.c;
        res.c = res.d;
        res.d = tmp;
        return res;
    }
};
const AddrNibble = packed struct {
    a: u4,
    b: u4,
    c: u4,
};
const ByteNibble = packed struct {
    a: u4,
    b: u4,
    fn new(a: u4, b: u4) ByteNibble {
        return ByteNibble{ .a = a, .b = b };
    }
};
const BytePair = packed struct {
    a: u8,
    b: u8,
};
fn extractAddr(from: QuadNibble) Addr {
    const addr = AddrNibble{
        .a = from.d,
        .b = from.c,
        .c = from.b,
    };
    return @bitCast(addr);
}
fn extractByte(from: ByteNibble) u8 {
    return @bitCast(from);
}
fn shardByte(from: u8) ByteNibble {
    return @bitCast(from);
}
const Addr = u12;
const Opcode = union(enum) {
    const regVal = struct {
        reg: u4,
        val: u8,
        fn new(reg: u4, val: u8) regVal {
            return regVal{
                .reg = reg,
                .val = val,
            };
        }
        fn extract(from: QuadNibble) regVal {
            const out = regVal.new(from.b, extractByte(ByteNibble.new(from.d, from.c)));
            std.debug.print("register-value pair {x}{x} from {x}{x}{x}{x}\n", .{ out.reg, out.val, from.a, from.b, from.c, from.d });
            return out;
        }
    };
    const regPair = struct {
        x: u4,
        y: u4,
        fn new(x: u4, y: u4) regPair {
            return regPair{
                .x = x,
                .y = y,
            };
        }
    };
    SetI: Addr,
    CallM: Addr,
    Ret,
    VBlank,
    JMP: Addr,
    Call: Addr,
    SkpEql: regVal,
    SkpUnEql: regVal,
    SkpREql: regPair,
    CSet: regVal,
    CAdd: regVal,
    Set: regPair,
    BitOr: regPair,
    BitAnd: regPair,
    BitXor: regPair,
    Add: regPair,
    Sub: regPair,
    RShft: regPair,
    RSub: regPair,
    LShft: regPair,
    RUnEql: regPair,
    JmpPlus: Addr,
    Rand: regVal, // TODO
    // ALL BELOW IS TODO
    Draw: AddrNibble,
    KSkp: u4,
    KUnSkp: u4,
    GetDel: u4,
    AwaitKey: u4,
    SetDel: u4,
    SetSnd: u4,
    AddI: u4,
    SprIdx: u4,
    BCD: u4,
    RegDmp: u4,
    RegLd: u4,
    Other,
    fn parse(from: QuadNibble) Opcode {
        switch (from.a) {
            0x0 => {
                if (from.c == 0xE) {
                    if (from.d == 0xE) {
                        return Opcode.Ret; //ret is unimplemented
                    } else if (from.d == 0x0) {
                        return Opcode.VBlank;
                    }
                }
                return Opcode{ .CallM = extractAddr(from) }; // call is unimplemented
            },
            0xA => return Opcode{ .SetI = extractAddr(from) },
            0x1 => return Opcode{ .JMP = extractAddr(from) },
            0x2 => return Opcode{ .Call = extractAddr(from) }, //call subroutine is unimpl
            0x3 => return Opcode{ .SkpEql = regVal.extract(from) },
            0x4 => return Opcode{ .SkpUnEql = regVal.extract(from) },
            0x5 => return Opcode{ .SkpREql = regPair.new(from.b, from.c) },
            0x6 => return Opcode{ .CSet = regVal.extract(from) },
            0x7 => return Opcode{ .CAdd = regVal.extract(from) },
            0x8 => {
                switch (from.d) {
                    0x0 => return Opcode{ .Set = regPair.new(from.b, from.c) },
                    0x1 => return Opcode{ .BitOr = regPair.new(from.b, from.c) },
                    0x2 => return Opcode{ .BitAnd = regPair.new(from.b, from.c) },
                    0x3 => return Opcode{ .BitXor = regPair.new(from.b, from.c) },
                    0x4 => return Opcode{ .Add = regPair.new(from.b, from.c) },
                    0x5 => return Opcode{ .Sub = regPair.new(from.b, from.c) },
                    0x6 => return Opcode{ .RShft = regPair.new(from.b, from.c) },
                    0x7 => return Opcode{ .RSub = regPair.new(from.b, from.c) },
                    0xE => return Opcode{ .LShft = regPair.new(from.b, from.c) },
                    else => return Opcode.Other,
                }
            },
            0x9 => return Opcode{ .RUnEql = regPair.new(from.b, from.c) },
            0xB => return Opcode{ .JmpPlus = extractAddr(from) },
            0xC => return Opcode{ .CAdd = regVal.extract(from) },
            0xD => return Opcode{ .Draw = AddrNibble{ .a = from.b, .b = from.c, .c = from.d } },
            0xE => {
                switch (from.d) {
                    0x1 => return Opcode{ .KUnSkp = from.b },
                    0xE => return Opcode{ .KSkp = from.b },
                    else => return Opcode.Other,
                }
            },
            0xF => {
                switch (extractByte(ByteNibble.new(from.d, from.c))) {
                    0x07 => return Opcode{ .GetDel = from.b },
                    0x0A => return Opcode{ .AwaitKey = from.b },
                    0x15 => return Opcode{ .SetDel = from.b },
                    0x18 => return Opcode{ .SetSnd = from.b },
                    0x1E => return Opcode{ .AddI = from.b },
                    0x29 => return Opcode{ .SprIdx = from.b },
                    0x33 => return Opcode{ .BCD = from.b },
                    0x55 => return Opcode{ .RegDmp = from.b },
                    0x65 => return Opcode{ .RegLd = from.b },
                    else => return Opcode.Other,
                }
            },
            //else => unreachable,
        }
    }
};
const WorkMem = [4096]u8;
const Registers = [16]u8;
const GFX = [32][64]bool;
const Stack = [16]u12;
const Keys = [16]bool;

const CPU = struct {
    i: u12, // index reguster
    pc: u12, // program counter
    mem: WorkMem,
    regs: Registers,
    snd_timer: u8,
    del_timer: u8,
    stack: Stack,
    sp: u4,
    gfx: GFX,
    key: Keys,
    fn init() CPU {
        var cpu = CPU{
            .pc = 0x200,
            .sp = 0,
            .i = 0,
            .mem = undefined,
            .regs = undefined,
            .stack = undefined,
            .key = undefined,
            .gfx = undefined,
            .snd_timer = 0,
            .del_timer = 0,
        };
        for (&cpu.mem) |*mem| {
            mem.* = 0;
        }
        for (&cpu.regs) |*regs| {
            regs.* = 0;
        }
        for (&cpu.stack) |*stack| {
            stack.* = 0;
        }
        for (&cpu.key) |*key| {
            key.* = false;
        }
        cpu.wipeScr();
        return cpu;
    }
    fn wipeScr(s: *CPU) void {
        std.debug.print("flush!\n", .{});
        for (&s.gfx) |*row| {
            for (row) |*itm| {
                itm.* = false;
            }
        }
    }
    fn vf(s: *CPU, v: u8) void {
        s.wr(0xF, v);
    }
    fn vfc(s: *CPU, v: bool) void {
        if (v) {
            s.vf(1);
        } else {
            s.vf(0);
        }
    }
    fn wr(s: *CPU, reg: u4, v: u8) void {
        s.regs[reg] = v;
    }
    fn rd(s: *CPU, reg: u4) u8 {
        return s.regs[reg];
    }
    fn goto(s: *CPU, a: Addr) void {
        s.pc = a;
    }
    fn call(s: *CPU, a: Addr) void {
        //std.debug.print("calling {x} \n", .{a});
        s.stack[s.sp] = s.pc - 2;
        //std.debug.print("pushed {x} onto the stack \n", .{s.pc - 2});
        s.sp += 1;
        s.goto(a);
    }
    fn emulateCycle(s: *CPU) bool {
        //std.debug.print("snake is at: {d}, {d}\n", .{ s.regs[0], s.regs[1] });
        var draw = false;
        const opcode_parts = BytePair{ .a = s.mem[s.pc], .b = s.mem[s.pc + 1] };
        //std.debug.print("{x}{x}\n", .{ opcode_parts.a, opcode_parts.b });
        s.pc += 2;
        //std.debug.print("pc is: {x} \n", .{s.pc});
        const n: QuadNibble = QuadNibble.parse(opcode_parts);
        //std.debug.print("decoding: {x}{x}{x}{x} \n", .{ n.a, n.b, n.c, n.d });
        const opcode: Opcode = Opcode.parse(n);
        switch (opcode) {
            .SetI => |addr| s.i = addr,
            .Call => |addr| s.call(addr),
            .Ret => {
                s.goto(s.stack[s.sp - 1]);
                //std.debug.print("returned to {x} \n", .{s.stack[s.sp - 1]});
                s.sp -= 1;
            },
            .VBlank => {
                s.wipeScr();
                draw = true;
            },
            .JMP => |addr| {
                s.pc = addr;
                //std.debug.print("jumped to: {x} \n", .{addr});
            },
            .CallM => {},
            //.CallSub => |addr| s.call(addr),
            .SkpEql => |p| {
                if (s.regs[p.reg] == p.val) {
                    s.pc += 2;
                }
            },
            .SkpUnEql => |p| {
                if (s.regs[p.reg] != p.val) {
                    s.pc += 2;
                }
            },
            .SkpREql => |r| {
                if (s.regs[r.x] == s.regs[r.y]) {
                    s.pc += 2;
                }
            },
            .CSet => |p| s.regs[p.reg] = p.val,
            .CAdd => |p| s.regs[p.reg] +%= p.val,
            .Set => |r| s.regs[r.x] = s.regs[r.y],
            .BitOr => |r| s.regs[r.x] |= s.regs[r.y],
            .BitAnd => |r| s.regs[r.x] &= s.regs[r.y],
            .BitXor => |r| s.regs[r.x] ^= s.regs[r.y],
            .Add => |r| {
                const vx = s.regs[r.x];
                const vy = s.regs[r.y];
                const out = vx +% vy;
                s.vfc(out < vx);
                s.regs[r.x] = out;
            },
            .Sub => |r| {
                const vx = s.rd(r.x);
                const vy = s.rd(r.y);
                const out = vx +% vy;
                s.vfc(vx >= vy);
                s.regs[r.x] = out;
            },
            .RShft => |r| {
                const vx = s.rd(r.x);
                s.regs[r.x] = vx >> 1;
                s.vfc((vx % 2) == 0);
            },
            .RSub => |r| {
                const x = s.rd(r.x);
                const y = s.rd(r.y);
                s.wr(r.y, y -% x);
                s.vfc(y >= x);
            },
            .LShft => |r| {
                const x = s.rd(r.x);
                s.regs[r.x] = x << 1;
                s.vfc(x >= 128);
            },
            .RUnEql => |r| {
                if (s.rd(r.x) != s.rd(r.y)) {
                    s.pc += 2;
                }
            },
            .JmpPlus => |a| {
                s.goto(a + @as(u12, s.rd(0)));
            },
            .Draw => |a| {
                //std.debug.print("draw call! \n", .{});
                s.vf(0);
                draw = true;
                const bitset = std.bit_set.IntegerBitSet(8);
                var x: u16 = s.rd(a.a) % 64;
                var y: u16 = s.rd(a.b) % 32;
                //std.debug.print("draw params: {d}, {d}, {d}, ({d}, {d}) \n", .{ s.rd(a.a), s.rd(a.b), a.c, x, y });
                const rows = a.c;
                var addr = s.i;
                outer: for (0..rows) |_| {
                    //std.debug.print("{d}", .{loc});
                    const bits: bitset = @bitCast(s.mem[addr]);
                    addr += 1;
                    inner: for (0..8) |i| {
                        if (bits.isSet(7 - i)) {
                            //std.debug.print("wrote to: {d},{d} \n", .{ x, y });
                            if (s.gfx[y][x]) {
                                s.vf(1);
                                s.gfx[y][x] = false;
                            } else {
                                s.gfx[y][x] = true;
                            }
                            draw = true;
                        }
                        x +%= 1;
                        if (x >= 64) break :inner;
                    }
                    x -%= 8;
                    y +%= 1;
                    if (y >= 32) break :outer;
                }
            },
            .KUnSkp => |r| {
                const x = s.rd(r);
                const nibbles = shardByte(x);
                //std.debug.print("querying key: {x}", .{nibbles.a});
                if (!s.key[nibbles.a]) {
                    s.pc += 2;
                }
            },
            .GetDel => |r| s.wr(r, s.del_timer),
            .SetDel => |r| s.del_timer = s.rd(r),
            .AddI => |r| s.i +%= s.rd(r),
            .RegDmp => |r| {
                //std.debug.print("regdmp", .{});
                for (0..r) |rn| {
                    const reg = s.rd(@intCast(rn));
                    s.mem[s.i + rn] = reg;
                }
                s.i += r + 1;
            },
            .RegLd => |r| {
                //std.debug.print("regld", .{});
                for (0..r) |rn| {
                    s.regs[rn] = s.mem[s.i + rn];
                }
                s.i += r + 1;
            },
            else => std.debug.print("skipped: {x}{x}{x}{x} \n", .{ n.a, n.b, n.c, n.d }),
        }
        if (s.del_timer > 0) {
            s.del_timer -= 1;
        }
        if (s.snd_timer > 0) {
            s.snd_timer -= 1;
            if (s.snd_timer == 0) {
                std.debug.print("beep \n", .{});
            }
        }
        return draw;
    }
    fn loadGame(s: *CPU, path: []const u8) !void {
        var file = try std.fs.cwd().openFile(path, .{});
        defer file.close();
        var reader = file.reader();
        var addr: Addr = 0x200;
        while (true) {
            const byte = reader.readByte() catch break;
            //std.debug.print("{x}", .{byte});
            s.mem[addr] = byte;
            addr += 1;
        }
    }
    fn setKeys(s: *CPU) void {
        for (&s.key) |*key| {
            key.* = false;
        }
    }
};

pub fn uncook(tty: anytype) !std.posix.termios {
    //const os = std.os;
    const original = try std.posix.tcgetattr(tty.handle);
    var raw = original;
    raw.lflag.ICANON = false;
    raw.lflag.ECHO = false;
    raw.lflag.ISIG = false;
    raw.lflag.IEXTEN = false;
    raw.iflag.IXON = false;
    raw.iflag.ICRNL = false;
    raw.iflag.BRKINT = false;
    raw.iflag.INPCK = false;
    raw.iflag.ISTRIP = false;
    raw.cc[@intFromEnum(std.posix.V.MIN)] = 0;
    raw.cc[@intFromEnum(std.posix.V.TIME)] = 0;
    //raw.lflag &= ~@as(os.linux.tc_lflag_t, os.linux.ECHO | os.linux.ICANON | os.linux.ISIG | os.linux.IEXTEN);
    //raw.iflag &= ~@as(os.linux.tc_iflag_t, os.linux.IXON | os.linux.ICRNL | os.linux.BRKINT | os.linux.INPCK | os.linux.ISTRIP);
    //raw.cc[os.system.V.TIME] = 0;
    //raw.cc[os.system.V.MIN] = 1;
    try std.posix.tcsetattr(tty.handle, .FLUSH, raw);
    return original;
}

var window: *sdl.SDL_Window = undefined;
var renderer: *sdl.SDL_Renderer = undefined;

const scale = 20;

const sdlerr = error{
    SDLErr,
};

fn initSDL() sdlerr!void {
    const winflags: i32 = 0;
    const renflags: i32 = sdl.SDL_RENDERER_ACCELERATED;
    if (sdl.SDL_Init(sdl.SDL_INIT_VIDEO) < 0) {
        return sdlerr.SDLErr;
    }
    const maybewindow = sdl.SDL_CreateWindow("test", sdl.SDL_WINDOWPOS_UNDEFINED, sdl.SDL_WINDOWPOS_UNDEFINED, scale * 64, scale * 32, winflags);
    window = maybewindow orelse return sdlerr.SDLErr;
    _ = sdl.SDL_SetHint(sdl.SDL_HINT_RENDER_SCALE_QUALITY, "linear");
    const mayberen = sdl.SDL_CreateRenderer(window, -1, renflags);
    renderer = mayberen orelse return sdlerr.SDLErr;
}
fn prepareScene() void {
    _ = sdl.SDL_SetRenderDrawColor(renderer, 0, 0, 0, 255);
    _ = sdl.SDL_RenderClear(renderer);
}
fn presentScene() void {
    sdl.SDL_RenderPresent(renderer);
}
fn inputEvt() ?sdl.SDL_Event {
    var e: sdl.SDL_Event = undefined;
    if (sdl.SDL_PollEvent(&e) == 0) return null;
    return e;
}
fn drawRect(x: i32, y: i32, w: i32, h: i32) void {
    var rect: sdl.SDL_Rect = .{ .x = x, .y = y, .w = w, .h = h };
    _ = sdl.SDL_SetRenderDrawColor(renderer, 255, 255, 255, 255);
    _ = sdl.SDL_RenderFillRect(renderer, &rect);
}
fn inputHandle(k: *Keys, e: sdl.SDL_KeyboardEvent, u: bool) void {
    if (e.repeat == 0) {
        if (e.keysym.sym == sdl.SDLK_w) {
            k[5] = u;
        } else if (e.keysym.sym == sdl.SDLK_a) {
            k[7] = u;
        } else if (e.keysym.sym == sdl.SDLK_s) {
            k[0] = u;
        } else if (e.keysym.sym == sdl.SDLK_d) {
            k[9] = u;
        }
    }
}

pub fn main() !void {
    var cpu = CPU.init();
    try cpu.loadGame("br8kout");
    try initSDL();
    prepareScene();
    drawRect(10, 10, 10, 10);
    drawRect(20, 20, 10, 10);
    presentScene();
    mainloop: while (true) {
        std.time.sleep(2000000);
        while (inputEvt()) |input| {
            switch (input.type) {
                sdl.SDL_QUIT => break :mainloop,
                sdl.SDL_KEYDOWN => inputHandle(&cpu.key, input.key, true),
                sdl.SDL_KEYUP => inputHandle(&cpu.key, input.key, false),
                else => {},
            }
        }
        if (cpu.emulateCycle()) {
            prepareScene();
            for (cpu.gfx, 0..) |row, r| {
                for (row, 0..) |px, c| {
                    const y: i32 = @intCast(r);
                    const x: i32 = @intCast(c);
                    if (px) {
                        drawRect(scale * x, scale * y, scale, scale);
                    }
                }
            }
            presentScene();
        }
    }
}
