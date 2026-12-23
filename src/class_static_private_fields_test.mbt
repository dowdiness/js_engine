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
  let (output, _) = test_run_output(src)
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
  let (output, _) = test_run_output(src)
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
  let (output, _) = test_run_output(src)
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
  let (output, _) = test_run_output(src)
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
  let (output, _) = test_run_output(src)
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
  let (output, _) = test_run_output(src)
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
  let (output, _) = test_run_output(src)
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
  let (output, _) = test_run_output(src)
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
  let (output, _) = test_run_output(src)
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
  let (output, _) = test_run_output(src)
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
  let (output, _) = test_run_output(src)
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
  let (output, _) = test_run_output(src)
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
  let (output, _) = test_run_output(src)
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
  let (output, _) = test_run_output(src)
  json_inspect(output, content=["aboom:err"])
}

///|
test "nested class reads outer static and instance private members without shadowing" {
  let src =
    #|class Outer {
    #|  static #a = 1;
    #|  #inst = 10;
    #|  #meth() { return 20; }
    #|  static Inner = class {
    #|    static #b = 2;
    #|    #c = 3;
    #|    static read() {
    #|      return Outer.#a + ":" + this.#b + ":" + (#a in Outer) + ":" + (#a in this);
    #|    }
    #|    static readInst(o) {
    #|      return o.#inst + ":" + o.#meth() + ":" + (#inst in o) + ":" + (#meth in o);
    #|    }
    #|    readAll(o) {
    #|      return Outer.#a + o.#inst + o.#meth() + this.#c;
    #|    }
    #|  };
    #|}
    #|const o = new Outer();
    #|const i = new Outer.Inner();
    #|console.log(Outer.Inner.read());
    #|console.log(Outer.Inner.readInst(o));
    #|console.log(i.readAll(o));
  let (output, _) = test_run_output(src)
  json_inspect(output, content=["1:2:true:false", "10:20:true:true", "34"])
}

///|
test "nested class shadows same-named outer private field" {
  let src =
    #|class Outer {
    #|  static #x = 1;
    #|  #y = 100;
    #|  static Inner = class {
    #|    static #x = 2;
    #|    static #y = 200;
    #|    static readInner() { return this.#x + ":" + this.#y; }
    #|    static readOuterX() { return Outer.#x; }
    #|    static hasOuterX() { return #x in Outer; }
    #|    static readOuterY(o) { return o.#y; }
    #|  };
    #|}
    #|const out = [Outer.Inner.readInner(), Outer.Inner.hasOuterX()];
    #|try { Outer.Inner.readOuterX(); } catch (e) { out.push(e instanceof TypeError); }
    #|try { Outer.Inner.readOuterY(new Outer()); } catch (e) { out.push(e instanceof TypeError); }
    #|console.log(out.join(","));
  let (output, _) = test_run_output(src)
  json_inspect(output, content=["2:200,false,true,true"])
}

///|
test "duplicate private names in class body throw SyntaxError" {
  let cases = [
    "class C { static #x = 1; #x = 2; }", "class C { static #x = 1; static #x = 2; }",
    "class C { #x = 1; #x = 2; }", "class C { #x = 1; #x() {} }", "class C { static #x = 1; get #x() {} }",
    "class C { get #x() {} static set #x(v) {} }", "class C { get #x() {} get #x() {} }",
  ]
  for code in cases {
    let threw = try {
      let _ = test_run_output(code)
      false
    } catch {
      _ => true
    }
    assert_true(threw)
  }
  let _ = test_run_output("class C { get #x() {} set #x(v) {} }")
  let _ = test_run_output("class D { static get #x() {} static set #x(v) {} }")
}

///|
test "optional chaining on static private fields" {
  let src =
    #|class C {
    #|  static #x = 42;
    #|  static #fn = function(n) { return n + 1; };
    #|  static test(target, holder) {
    #|    const a = target?.#x;
    #|    const b = holder?.cls.#x;
    #|    const c = target?.#fn(10);
    #|    return String(a) + ":" + String(b) + ":" + String(c);
    #|  }
    #|}
    #|const out = [
    #|  C.test(C, { cls: C }),
    #|  C.test(null, null),
    #|  C.test(undefined, { cls: C }),
    #|];
    #|try { C.test({}, { cls: C }); } catch (e) { out.push("bad:" + (e instanceof TypeError)); }
    #|console.log(out.join("|"));
  let (output, _) = test_run_output(src)
  json_inspect(output, content=[
    "42:42:11|undefined:undefined:undefined|undefined:42:undefined|bad:true",
  ])
}
