///|
test "candidate retained class field uses its defining source plan" {
  let engine = TestHost::new()
  engine.eval(
    "globalThis.FieldHolder = class _FieldHolder { " +
    "field = () => 42; };",
  )
  engine.eval(
    (
      #|const { FieldHolder } = globalThis;
      #|const holder = new FieldHolder();
      #|var result = holder.field();
      #|function readResult() { return result; }
    ),
  )
  json_inspect(engine.call_json("readResult", []), content=42)
}

///|
test "candidate root does not lend its materializer to retained async work" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|1 ** 2;
      #|globalThis.retainedAsync = async () => {
      #|  return (() => 42)();
      #|};
      #|function readAsyncType() {
      #|  return typeof globalThis.retainedAsync;
      #|}
    ),
  )
  json_inspect(
    engine.call_json("readAsyncType", []),
    content="function",
  )
  engine.eval(
    (
      #|var result = -1;
      #|var error = "";
      #|globalThis.retainedAsync()
      #|  .then(value => { result = value; })
      #|  .catch(error => { error = `${error.name}: ${error.message}`; });
      #|function readState() { return [result, error]; }
    ),
  )
  let _ = engine.drain_microtasks()
  json_inspect(engine.call_json("readState", []), content=[42, ""])
}

///|
test "candidate root does not lend its materializer to extended async work" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|1 ** 2;
      #|globalThis.retainedAsyncExt = async (value = 40, ...rest) => {
      #|  return (() => value + rest[0])();
      #|};
    ),
  )
  engine.eval(
    (
      #|var extResult = -1;
      #|var extError = "";
      #|globalThis.retainedAsyncExt(undefined, 2)
      #|  .then(value => { extResult = value; })
      #|  .catch(error => { extError = `${error.name}: ${error.message}`; });
      #|function readExtState() {
      #|  return [extResult, extError];
      #|}
    ),
  )
  let _ = engine.drain_microtasks()
  json_inspect(engine.call_json("readExtState", []), content=[42, ""])
}
