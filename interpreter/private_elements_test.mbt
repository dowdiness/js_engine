///|
test "private elements static initialization and names" {
  let source =
    #|class C {
    #|  static first = this.#prototype();
    #|  static { this.#x = 7; }
    #|  static #prototype() { return this.#m.name; }
    #|  static #m() {}
    #|  static *#g() { yield this.#x; }
    #|  static async #a() {}
    #|  static set #x(v) { this.value = v; }
    #|  static get #x() { return this.value; }
    #|  static check() {
    #|    console.log(this.first, this.#g().next().value, this.#a.name, typeof this.#a().then);
    #|    console.log(#x in this, #x in {});
    #|  }
    #|}
    #|C.check();
    #|class D { static get #prototype() { return 8; } static x = this.#prototype; }
    #|console.log(D.x);
  let output = run_output(source)
  json_inspect(output, content=["#m 7 #a function", "true false", "8"])
}

///|
test "private elements instance brands precede fields and survive super" {
  let source =
    #|class A { x = this.#m(); #m() { return this.#m.name; } }
    #|class B extends A { y = this.#n(); #n() { return 2; } }
    #|class C extends B {
    #|  constructor() { super(); }
    #|  #p() { return 3; }
    #|  check() { console.log(this.x, this.y, this.#p()); }
    #|}
    #|new C().check();
  let output = run_output(source)
  json_inspect(output, content=["#m 2 3"])
}

///|
test "private elements constructor back reference" {
  let source =
    #|class C { #constructor() {} }
    #|console.log(C.prototype.constructor === C);
  let output = run_output(source)
  json_inspect(output, content=["true"])
}

///|
test "private elements accessor receivers and errors" {
  let source =
    #|class C {
    #|  get #x() { return this.v; }
    #|  set #x(v) { this.v = v; }
    #|  get #r() { return 1; }
    #|  set #w(v) {}
    #|  #m() {}
    #|  check(o) {
    #|    this.#x = 4; this.#x++; this.#x += 2;
    #|    console.log(this.#x, #x in this, #x in o);
    #|    for (const f of [()=>this.#r=1, ()=>this.#w, ()=>o.#x, ()=>o.#x=1, ()=>o.#m=1, ()=>this.#m=1]) {
    #|      try { f(); } catch(e) { console.log(e.name); }
    #|    }
    #|  }
    #|}
    #|new C().check({});
  let output = run_output(source)
  json_inspect(output, content=[
    "7 true false", "TypeError", "TypeError", "TypeError", "TypeError", "TypeError",
    "TypeError",
  ])
}

///|
test "private elements escaped names match literal references" {
  let source =
    #|class C { #\u{6F}() { return 9; } #℘ = 1; f() { return this.#o() + this.#\u2118; } }
    #|console.log(new C().f());
  let output = run_output(source)
  json_inspect(output, content=["10"])
}

///|
test "public and private instance fields initialize in source order" {
  let source =
    #|const log = [];
    #|function rec(v) { log.push(v); return v; }
    #|class C {
    #|  #a = rec("a");
    #|  b = rec("b:" + this.#a);
    #|  #c = rec("c:" + this.b);
    #|}
    #|new C();
    #|console.log(log.join(","));
  let output = run_output(source)
  json_inspect(output, content=["a,b:a,c:b:a"])
}

///|
test "duplicate private brand and private field initialization throw TypeError" {
  let source =
    #|const shared = {};
    #|class Base { constructor() { return shared; } }
    #|class WithMethod extends Base { #m() {} }
    #|class WithField extends Base { #f = 1; }
    #|new WithMethod();
    #|try { new WithMethod(); } catch (e) { console.log("method:" + e.name); }
    #|new WithField();
    #|try { new WithField(); } catch (e) { console.log("field:" + e.name); }
  let output = run_output(source)
  json_inspect(output, content=["method:TypeError", "field:TypeError"])
}
