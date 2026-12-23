///|
test "async generator yield* await non-promise iterable" {
  let source =
    #|async function* g() {
    #|  yield* await [42];
    #|}
    #|g().next().then(r => console.log(JSON.stringify([r.value, r.done])));
  let output = run_output_async(source)
  json_inspect(output, content=["[42,false]"])
}

///|
test "async generator yield await thenable and yield thenable" {
  let source =
    #|var thenable = { then(resolve) { resolve("a"); } };
    #|async function* g1() { yield await thenable; }
    #|async function* g2() { yield thenable; }
    #|Promise.all([
    #|  g1().next(),
    #|  g2().next()
    #|]).then(([r1, r2]) => {
    #|  console.log(JSON.stringify([r1.value, r1.done, r2.value, r2.done]));
    #|});
  let output = run_output_async(source)
  json_inspect(output, content=["[\"a\",false,\"a\",false]"])
}

///|
test "async generator yield* passes undefined to initial next and awaits non-callable then" {
  let source =
    #|var argsLengths = [];
    #|var obj = {
    #|  [Symbol.asyncIterator]() {
    #|    return {
    #|      next() {
    #|        argsLengths.push(arguments.length);
    #|        return { then: null, value: 42, done: false };
    #|      }
    #|    };
    #|  }
    #|};
    #|async function* g() { yield* obj; }
    #|g().next().then(r => {
    #|  console.log(JSON.stringify([argsLengths, r.value, r.done]));
    #|});
  let output = run_output_async(source)
  json_inspect(output, content=["[[1],42,false]"])
}

///|
test "async generator yield* rejects abrupt getters and non-object innerResult and does not unwrap innerResult.value" {
  let source =
    #|var innerPromise = Promise.resolve("ok");
    #|var asyncIterNotUnwrapped = {
    #|  [Symbol.asyncIterator]() { return this; },
    #|  next() { return { done: false, value: innerPromise }; }
    #|};
    #|async function* g1() { yield* asyncIterNotUnwrapped; }
    #|var g2Iter = {
    #|  [Symbol.asyncIterator]() { return this; },
    #|  next() { return { get then() { throw new Error("then-err"); } }; }
    #|};
    #|async function* g2() { yield* g2Iter; }
    #|var g3Iter = {
    #|  [Symbol.asyncIterator]() { return this; },
    #|  next() { return 123; }
    #|};
    #|async function* g3() { yield* g3Iter; }
    #|var g4Iter = {
    #|  [Symbol.asyncIterator]() { return this; },
    #|  next() { return { done: false, get value() { throw new Error("val-err"); } }; }
    #|};
    #|async function* g4() { yield* g4Iter; }
    #|Promise.all([
    #|  g1().next().then(r => r.value === innerPromise),
    #|  g2().next().then(() => "bad", e => e.message),
    #|  g3().next().then(() => "bad", e => e instanceof TypeError),
    #|  g4().next().then(() => "bad", e => e.message),
    #|]).then(res => console.log(JSON.stringify(res)));
  let output = run_output_async(source)
  json_inspect(output, content=["[true,\"then-err\",true,\"val-err\"]"])
}

///|
test "async generator yield* return missing method awaits return value" {
  let source =
    #|var asyncIterable = {
    #|  [Symbol.asyncIterator]() { return this; },
    #|  next() { return { value: 1, done: false }; }
    #|};
    #|async function* g() { yield* asyncIterable; }
    #|var it = g();
    #|it.next().then(() => {
    #|  var p = Promise.resolve(2).then(() => 3);
    #|  return it.return(p);
    #|}).then(r => console.log(JSON.stringify([r.value, r.done])));
  let output = run_output_async(source)
  json_inspect(output, content=["[3,true]"])
}

///|
test "async generator request queue ordering and re-entrant next" {
  let source =
    #|var resolveLate;
    #|function later() { return new Promise(r => { resolveLate = r; }); }
    #|var order = [];
    #|async function* g() {
    #|  it.next().then(r => order.push("reentrant:" + r.value));
    #|  yield later();
    #|  yield 2;
    #|}
    #|var it = g();
    #|it.next().then(r => order.push("first:" + r.value));
    #|it.next().then(r => order.push("third:" + r.done));
    #|Promise.resolve().then(() => resolveLate(1)).then(() => {
    #|  return Promise.resolve().then(() => Promise.resolve()).then(() => Promise.resolve()).then(() => Promise.resolve());
    #|}).then(() => console.log(JSON.stringify(order)));
  let output = run_output_async(source)
  json_inspect(output, content=["[\"first:1\",\"reentrant:2\",\"third:true\"]"])
}

///|
test "AsyncGeneratorPrototype receiver check and broken promise on suspendedStart return" {
  let source =
    #|async function* ag() {}
    #|var AsyncGeneratorPrototype = Object.getPrototypeOf(ag).prototype;
    #|function* sg() {}
    #|var broken = Promise.resolve(42);
    #|Object.defineProperty(broken, "constructor", {
    #|  get() { throw new Error("broken"); }
    #|});
    #|Promise.all([
    #|  AsyncGeneratorPrototype.next.call(sg()).then(() => "bad", e => e instanceof TypeError),
    #|  ag().return(broken).then(() => "bad", e => e.message),
    #|]).then(res => console.log(JSON.stringify(res)));
  let output = run_output_async(source)
  json_inspect(output, content=["[true,\"broken\"]"])
}

///|
test "async generator return expr awaits while bare return does not" {
  let source =
    #|async function* g1() { return; }
    #|async function* g2() { return undefined; }
    #|var actual = [];
    #|Promise.resolve(0)
    #|  .then(() => actual.push("tick1"))
    #|  .then(() => actual.push("tick2"))
    #|  .then(() => console.log(JSON.stringify(actual)));
    #|g1().next().then(() => actual.push("g1"));
    #|g2().next().then(() => actual.push("g2"));
  let output = run_output_async(source)
  json_inspect(output, content=["[\"tick1\",\"g1\",\"tick2\",\"g2\"]"])
}

///|
test "async generator prototype resolved after FunctionDeclarationInstantiation" {
  let source =
    #|async function* g(a = (g.prototype = null)) {}
    #|var oldProto = g.prototype;
    #|var it = g();
    #|console.log(String(Object.getPrototypeOf(it) !== oldProto));
  let output = run_output_async(source)
  json_inspect(output, content=["true"])
}

///|
test "async generator IteratorResult objects inherit from Object.prototype" {
  let source =
    #|async function* g() { yield 1; }
    #|var it = g();
    #|Promise.all([it.next(), it.next()]).then(([r1, r2]) => {
    #|  console.log(JSON.stringify([
    #|    Object.getPrototypeOf(r1) === Object.prototype,
    #|    Object.getPrototypeOf(r2) === Object.prototype,
    #|  ]));
    #|});
  let output = run_output_async(source)
  json_inspect(output, content=["[true,true]"])
}

///|
test "async generator drain queue guards against re-entrant return during completion" {
  let source =
    #|async function* g() { return 1; }
    #|var it = g();
    #|var second;
    #|Object.defineProperty(Object.prototype, "then", {
    #|  configurable: true,
    #|  get() {
    #|    delete Object.prototype.then;
    #|    second = it.return(Promise.resolve(2));
    #|    return undefined;
    #|  }
    #|});
    #|it.next().then(r1 => {
    #|  return second.then(r2 => {
    #|    console.log(JSON.stringify([r1.value, r1.done, r2.value, r2.done]));
    #|  });
    #|});
  let output = run_output_async(source)
  json_inspect(output, content=["[1,true,2,true]"])
}
