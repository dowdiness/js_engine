///| End-to-end tests for static private class fields (issue #530).

///|
test "static private field basic read via class name and this" {
  let src =
    #|class C {
    #|  static #x = 42;
    #|  static getByClass() { return C.#x; }
    #|  static getByThis() { return this.#x; }
    #|}
    #|console.log(C.getByClass() + ":" + C.getByThis());
  let (output, _) = @js_engine.run(src)
  json_inspect(output, content=["42:42"])
}

///|
test "static private field uninitialized defaults to undefined" {
  let src =
    #|class C {
    #|  static #x;
    #|  static getX() { return C.#x; }
    #|  static hasX(o) { return #x in o; }
    #|}
    #|console.log((C.getX() === undefined) + ":" + C.hasX(C));
  let (output, _) = @js_engine.run(src)
  json_inspect(output, content=["true:true"])
}

///|
test "static private field initializer binds this to class constructor" {
  let src =
    #|class C {
    #|  static pub = 10;
    #|  static #x = this.pub * 2;
    #|  static #y = this.#x + 5;
    #|  static #self = this === C;
    #|  static read() { return this.#x + ":" + this.#y + ":" + this.#self; }
    #|}
    #|console.log(C.read());
  let (output, _) = @js_engine.run(src)
  json_inspect(output, content=["20:25:true"])
}

///|
test "static private fields execute in source order with public fields and static blocks" {
  let src =
    #|var log = [];
    #|class C {
    #|  static a = (log.push("a"), 1);
    #|  static #x = (log.push("#x"), this.a + 1);
    #|  static { log.push("block:" + this.#x); this.#x += 10; }
    #|  static #y = (log.push("#y"), this.#x * 2);
    #|  static b = (log.push("b"), this.#y);
    #|  static summary() { return log.join(",") + "|" + this.#x + ":" + this.#y + ":" + this.b; }
    #|}
    #|console.log(C.summary());
  let (output, _) = @js_engine.run(src)
  json_inspect(output, content=["a,#x,block:2,#y,b|12:24:24"])
}

///|
test "static private field not present before its initializer finishes" {
  let src =
    #|var out = [];
    #|try { class A { static #x = this.#x; } } catch (e) { out.push("self:" + (e instanceof TypeError)); }
    #|class B {
    #|  static {
    #|    out.push("before_in:" + (#x in this));
    #|    try { this.#x; } catch (e) { out.push("before_read:" + (e instanceof TypeError)); }
    #|  }
    #|  static #x = (out.push("during_in:" + (#x in this)), 7);
    #|  static {
    #|    out.push("after_in:" + (#x in this));
    #|    out.push("after_read:" + this.#x);
    #|  }
    #|}
    #|console.log(out.join(","));
  let (output, _) = @js_engine.run(src)
  json_inspect(output, content=[
    "self:true,before_in:false,before_read:true,during_in:false,after_in:true,after_read:7",
  ])
}

///|
test "static private field mutation operators" {
  let src =
    #|class C {
    #|  static #n = 1;
    #|  static #opt = null;
    #|  static test() {
    #|    const a = C.#n++;
    #|    const b = ++this.#n;
    #|    const c = (C.#n += 10);
    #|    const d = (this.#n *= 2);
    #|    C.#n = 5;
    #|    const e = (C.#opt ??= 99);
    #|    const f = (C.#opt ||= 100);
    #|    const g = (C.#opt &&= 7);
    #|    return [a, b, c, d, C.#n, e, f, g].join(",");
    #|  }
    #|}
    #|console.log(C.test());
  let (output, _) = @js_engine.run(src)
  json_inspect(output, content=["1,3,13,26,5,99,99,7"])
}

///|
test "static private field access from constructor and instance methods" {
  let src =
    #|class Counter {
    #|  static #count = 0;
    #|  constructor() { Counter.#count++; }
    #|  getCount() { return Counter.#count; }
    #|  tryInstanceRead() { try { return this.#count; } catch (e) { return e instanceof TypeError; } }
    #|}
    #|const a = new Counter();
    #|const b = new Counter();
    #|console.log(a.getCount() + ":" + b.getCount() + ":" + a.tryInstanceRead());
  let (output, _) = @js_engine.run(src)
  json_inspect(output, content=["2:2:true"])
}

///|
test "static private field throws TypeError on subclass and unrelated receivers" {
  let src =
    #|class Base {
    #|  static #x = 10;
    #|  static getThisX() { return this.#x; }
    #|  static setThisX(v) { this.#x = v; }
    #|  static getBaseX() { return Base.#x; }
    #|}
    #|class Sub extends Base {}
    #|function throwsTypeError(fn) {
    #|  try { fn(); return false; } catch (e) { return e instanceof TypeError; }
    #|}
    #|console.log([
    #|  throwsTypeError(() => Sub.getThisX()),
    #|  throwsTypeError(() => Sub.setThisX(20)),
    #|  throwsTypeError(() => Base.getThisX.call({})),
    #|  throwsTypeError(() => Base.setThisX.call({}, 20)),
    #|  throwsTypeError(() => Base.getThisX.call(new Base())),
    #|  throwsTypeError(() => Base.getThisX.call(null)),
    #|  throwsTypeError(() => Base.getThisX.call(42)),
    #|  Sub.getBaseX() === 10
    #|].join(","));
  let (output, _) = @js_engine.run(src)
  json_inspect(output, content=["true,true,true,true,true,true,true,true"])
}

///|
test "static private field ergonomic brand checks isolate static and instance members" {
  let src =
    #|class C {
    #|  static #sx = 1;
    #|  #iy = 2;
    #|  #im() { return 3; }
    #|  static hasSX(o) { return #sx in o; }
    #|  static hasIY(o) { return #iy in o; }
    #|  static hasIM(o) { return #im in o; }
    #|  static callIM(o) { return o.#im(); }
    #|  static readIY(o) { return o.#iy; }
    #|}
    #|class Sub extends C {}
    #|const inst = new C();
    #|function throwsTypeError(fn) {
    #|  try { fn(); return false; } catch (e) { return e instanceof TypeError; }
    #|}
    #|console.log([
    #|  C.hasSX(C),
    #|  C.hasSX(inst),
    #|  C.hasSX(Sub),
    #|  C.hasSX({}),
    #|  C.hasIY(C),
    #|  C.hasIY(inst),
    #|  C.hasIM(C),
    #|  C.hasIM(inst),
    #|  throwsTypeError(() => C.callIM(C)),
    #|  C.callIM(inst) === 3,
    #|  throwsTypeError(() => C.readIY(C)),
    #|  throwsTypeError(() => C.hasSX(null)),
    #|  throwsTypeError(() => C.hasSX(123))
    #|].join(","));
  let (output, _) = @js_engine.run(src)
  json_inspect(output, content=[
    "true,false,false,false,false,true,false,true,true,true,true,true,true",
  ])
}

///|
test "static private field same name in base and subclass stay distinct" {
  let src =
    #|class Base {
    #|  static #x = "base";
    #|  static getBase() { return Base.#x; }
    #|}
    #|class Sub extends Base {
    #|  static #x = "sub";
    #|  static getSub() { return Sub.#x; }
    #|  static getThis() { return this.#x; }
    #|}
    #|let crossErr = false;
    #|try { Sub.getThis.call(Base); } catch (e) { crossErr = e instanceof TypeError; }
    #|console.log(Base.getBase() + ":" + Sub.getBase() + ":" + Sub.getSub() + ":" + Sub.getThis() + ":" + crossErr);
  let (output, _) = @js_engine.run(src)
  json_inspect(output, content=["base:base:sub:sub:true"])
}

///|
test "static private field holding callable function and optional call" {
  let src =
    #|class C {
    #|  static #fn = function(x) { return this === C ? x * 3 : -1; };
    #|  static #nil = null;
    #|  static run(x) { return C.#fn(x) + ":" + C.#fn?.(x + 1) + ":" + C.#nil?.(x); }
    #|}
    #|console.log(C.run(4));
  let (output, _) = @js_engine.run(src)
  json_inspect(output, content=["12:15:undefined"])
}

///|
test "anonymous class expression and super access in static private field" {
  let src =
    #|class Base { static v = 10; static dbl(n) { return n * 2; } }
    #|const Anon = class extends Base {
    #|  static #x = super.v + super.dbl(5);
    #|  static getX() { return this.#x; }
    #|};
    #|console.log(Anon.getX());
  let (output, _) = @js_engine.run(src)
  json_inspect(output, content=["20"])
}

///|
test "static private field works on non-extensible class and allows #prototype" {
  let src =
    #|class C {
    #|  static { Object.freeze(this); }
    #|  static #prototype = 123;
    #|  static getProtoPrivate() { return C.#prototype; }
    #|}
    #|console.log(C.getProtoPrivate() + ":" + (typeof C.prototype));
  let (output, _) = @js_engine.run(src)
  json_inspect(output, content=["123:object"])
}

///|
test "throwing static private field initializer stops later static elements" {
  let src =
    #|var events = "";
    #|function boom() { events += "boom"; throw "err"; }
    #|try {
    #|  class C {
    #|    static #a = (events += "a", 1);
    #|    static #b = boom();
    #|    static #c = (events += "c", 3);
    #|    static { events += "block"; }
    #|  }
    #|} catch (e) { events += ":" + e; }
    #|console.log(events);
  let (output, _) = @js_engine.run(src)
  json_inspect(output, content=["aboom:err"])
}
