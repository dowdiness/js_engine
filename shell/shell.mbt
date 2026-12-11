///|
/// A host-loaded script source paired with its resolved identity.
pub struct ScriptSource {
  name : String
  source : String
}

///|
pub fn ScriptSource::ScriptSource(
  name~ : String,
  source~ : String,
) -> ScriptSource {
  { name, source, }
}

///|
/// Structured error raised by `Shell` operations.
pub(all) suberror ShellError {
  ParseError(String)
  JavaScriptException(String)
  InternalError(String)
}

///|
pub impl Show for ShellError with fn output(self, logger) {
  match self {
    ParseError(msg) => logger.write_string("ParseError: " + msg)
    JavaScriptException(msg) => logger.write_string(msg)
    InternalError(msg) => logger.write_string("InternalError: " + msg)
  }
}

///|
fn classify_runtime_error(err : Error) -> ShellError {
  match err {
    @runtime.JsException(value) => JavaScriptException(value.to_string())
    _ =>
      match @errors.name_message_if_js_error(err) {
        Some(("InternalError", message)) => InternalError(message)
        Some((name, message)) => JavaScriptException(name + ": " + message)
        None => InternalError(err.to_string())
      }
  }
}

///|
fn install_host_global(
  interp : @interpreter.Interpreter,
  name : String,
  value : @runtime.Value,
) -> Unit {
  interp.global.def_builtin(name, value)
  match interp.global_this {
    @runtime.Object(data) => {
      data.bag.properties[name] = value
      data.bag.descriptors[name] = {
        writable: true,
        enumerable: false,
        configurable: true,
        getter: None,
        setter: None,
        is_accessor: false,
      }
    }
    _ => ()
  }
}

///|
/// Evaluate a script loaded by a host function while preserving JavaScript
/// exceptions for the currently-active execution. Parse failures become
/// JavaScript SyntaxErrors at this boundary.
fn eval_shell_loaded(
  interp : @interpreter.Interpreter,
  source : String,
) -> Unit raise {
  let program = @parser.parse(source, goal=@token.Script) catch {
    err => raise @errors.SyntaxError(message=err.to_string())
  }
  if @engine_candidate_mode.candidate_mode_enabled() {
    ignore(@compiler.run_candidate_program(interp, program.stmts))
  } else {
    ignore(interp.run(program.stmts))
  }
}

///|
fn copy_bytes_into_arraybuffer(
  interp : @interpreter.Interpreter,
  bytes : Bytes,
) -> @runtime.Value raise {
  let prototype = interp.global.get("[[ArrayBufferPrototype]]")
  let buffer = @stdlib.make_arraybuffer_object(
    interp.realm_state,
    bytes.length(),
    prototype,
  )
  guard @stdlib.get_buffer_id(buffer) is Some(buffer_id) else {
    raise @errors.InternalError(message="failed to allocate ArrayBuffer")
  }
  guard @stdlib.get_arraybuffer_bytes(interp.realm_state, buffer_id)
    is Some(destination) else {
    raise @errors.InternalError(message="failed to access ArrayBuffer")
  }
  for i in 0..<bytes.length() {
    destination[i] = bytes[i].to_int()
  }
  buffer
}

///|
fn make_shell_reader(
  interp : @interpreter.Interpreter,
  load_script : (String, String?) -> ScriptSource raise,
  read_bytes : ((String, String?) -> Bytes raise)?,
  current_referrer : () -> String?,
) -> @runtime.Value {
  @runtime.make_native_func(
    name="read",
    length=1,
    realm_state=Some(interp.realm_state),
    fn(args) raise {
      guard args.length() > 0 else {
        raise @errors.TypeError(message="read() requires a file name")
      }
      let file_name = interp.to_js_string(args[0])
      let is_binary = args.length() > 1 &&
        interp.to_js_string(args[1]) == "binary"
      if is_binary {
        guard read_bytes is Some(reader) else {
          raise @errors.InternalError(
            message="binary file reads are not available in this host",
          )
        }
        let bytes = reader(file_name, current_referrer()) catch {
          err =>
            raise @errors.InternalError(
              message="cannot read '\{file_name}': \{err}",
            )
        }
        return copy_bytes_into_arraybuffer(interp, bytes)
      }
      let loaded = load_script(file_name, current_referrer()) catch {
        err =>
          raise @errors.InternalError(
            message="cannot read '\{file_name}': \{err}",
          )
      }
      @runtime.String_(loaded.source)
    },
  )
}

///|
/// A persistent JavaScript shell realm. The host owns filesystem policy and
/// supplies script loading as a capability; the shell owns evaluation order,
/// the load stack, and JavaScript-visible host functions.
pub struct Shell {
  priv interp : @interpreter.Interpreter
  priv load_script : (String, String?) -> ScriptSource raise
  priv read_bytes : ((String, String?) -> Bytes raise)?
  priv load_stack : Array[String]
}

///|
fn Shell::install_load_function(self : Shell) -> Unit {
  let load = @runtime.make_native_func(
    name="load",
    length=1,
    realm_state=Some(self.interp.realm_state),
    fn(args) raise {
      guard args.length() > 0 else {
        raise @errors.TypeError(message="load() requires a script name")
      }
      let script_name = self.interp.to_js_string(args[0])
      self.load_runtime(script_name)
      @runtime.Undefined
    },
  )
  install_host_global(self.interp, "load", load)
}

///|
fn Shell::install_read_functions(self : Shell) -> Unit {
  let read = make_shell_reader(self.interp, self.load_script, self.read_bytes, () => {
    self.load_referrer()
  })
  install_host_global(self.interp, "read", read)
  install_host_global(self.interp, "readFile", read)
}

///|
fn Shell::run_in_child_realm(
  self : Shell,
  source : String,
  annex_b : Bool,
) -> @runtime.Value raise {
  let child = @interpreter.new_interpreter(
    annex_b~,
    console_output_sink=Some(fn(kind, text) raise {
      self.interp.host.emit_console_output(kind, text)
    }),
  )
  let child_load_stack : Array[String] = []
  let child_referrer = () => {
    if child_load_stack.length() == 0 {
      self.load_referrer()
    } else {
      Some(child_load_stack[child_load_stack.length() - 1])
    }
  }
  let child_read = make_shell_reader(
    child,
    self.load_script,
    self.read_bytes,
    child_referrer,
  )
  let load_string = @runtime.make_native_func(
    name="loadString",
    length=1,
    realm_state=Some(child.realm_state),
    fn(load_args) raise {
      guard load_args.length() > 0 else {
        raise @errors.TypeError(message="loadString() requires source text")
      }
      let loaded_source = child.to_js_string(load_args[0])
      eval_shell_loaded(child, loaded_source)
      @runtime.Undefined
    },
  )
  let child_load = @runtime.make_native_func(
    name="load",
    length=1,
    realm_state=Some(child.realm_state),
    fn(load_args) raise {
      guard load_args.length() > 0 else {
        raise @errors.TypeError(message="load() requires a script name")
      }
      let script_name = child.to_js_string(load_args[0])
      let loaded = (self.load_script)(script_name, child_referrer()) catch {
        err =>
          raise @errors.InternalError(
            message="cannot load '\{script_name}': \{err}",
          )
      }
      child_load_stack.push(loaded.name)
      defer ignore(child_load_stack.pop())
      eval_shell_loaded(child, loaded.source)
      @runtime.Undefined
    },
  )
  install_host_global(child, "loadString", load_string)
  install_host_global(child, "load", child_load)
  install_host_global(child, "read", child_read)
  install_host_global(child, "readFile", child_read)
  eval_shell_loaded(child, source)
  child.global_this
}

///|
fn Shell::install_run_string_function(self : Shell, annex_b : Bool) -> Unit {
  let run_string = @runtime.make_native_func(
    name="runString",
    length=1,
    realm_state=Some(self.interp.realm_state),
    fn(args) raise {
      let source = if args.length() == 0 {
        ""
      } else {
        self.interp.to_js_string(args[0])
      }
      self.run_in_child_realm(source, annex_b)
    },
  )
  install_host_global(self.interp, "runString", run_string)
}

///|
fn Shell::install_performance_object(
  self : Shell,
  now_ms : () -> Double,
) -> Unit {
  let realm = Some(self.interp.realm_state)
  let now = @runtime.make_native_func(name="now", realm_state=realm, fn(_args) {
    @runtime.Number(now_ms())
  })
  let mark = @runtime.make_native_func(
    name="mark",
    length=1,
    realm_state=realm,
    fn(_args) { @runtime.Undefined },
  )
  let measure = @runtime.make_native_func(
    name="measure",
    length=1,
    realm_state=realm,
    fn(_args) { @runtime.Undefined },
  )
  let performance = @runtime.make_host_object(
    name="Performance",
    proto=@runtime.get_obj_proto(realm_state=realm),
    methods=Map::from_array([("now", now), ("mark", mark), ("measure", measure)]),
  )
  install_host_global(self.interp, "performance", performance)
}

///|
pub fn Shell::Shell(
  load_script~ : (String, String?) -> ScriptSource raise,
  read_bytes~ : ((String, String?) -> Bytes raise)? = None,
  now_ms~ : (() -> Double)? = None,
  annex_b~ : Bool = false,
) -> Shell {
  let shell = {
    interp: @interpreter.new_interpreter(annex_b~),
    load_script,
    read_bytes,
    load_stack: [],
  }
  shell.install_load_function()
  shell.install_read_functions()
  shell.install_run_string_function(annex_b)
  if now_ms is Some(clock) {
    shell.install_performance_object(clock)
  }
  shell
}

///|
fn Shell::load_referrer(self : Shell) -> String? {
  if self.load_stack.length() == 0 {
    None
  } else {
    Some(self.load_stack[self.load_stack.length() - 1])
  }
}

///|
fn Shell::load(self : Shell, request : String) -> Unit raise ShellError {
  let referrer = self.load_referrer()
  let loaded = (self.load_script)(request, referrer) catch {
    err => raise InternalError("cannot load '\{request}': \{err}")
  }
  self.load_stack.push(loaded.name)
  defer ignore(self.load_stack.pop())
  self.eval(loaded.source)
}

///|
/// `load()` runs inside an active JavaScript call. Keep runtime exceptions in
/// their native form so the outer evaluation reports the original JS error.
fn Shell::load_runtime(self : Shell, request : String) -> Unit raise {
  let referrer = self.load_referrer()
  let loaded = (self.load_script)(request, referrer) catch {
    err =>
      raise @errors.InternalError(message="cannot load '\{request}': \{err}")
  }
  self.load_stack.push(loaded.name)
  defer ignore(self.load_stack.pop())
  eval_shell_loaded(self.interp, loaded.source)
}

///|
/// Resolve and execute a script as the shell entry point.
pub fn Shell::run_file(self : Shell, path : String) -> Unit raise ShellError {
  self.load(path)
}

///|
/// Evaluate source in the shell's persistent realm without changing the load
/// referrer. This is the implementation of the command-line `-e` mode.
pub fn Shell::eval(self : Shell, source : String) -> Unit raise ShellError {
  let program = match @parser.parse_diagnostic(source, goal=@token.Script) {
    Ok(program) => program
    Err(failure) => raise ParseError(failure.message())
  }
  if @engine_candidate_mode.candidate_mode_enabled() {
    ignore(@compiler.run_candidate_program(self.interp, program.stmts)) catch {
      err => raise classify_runtime_error(err)
    }
  } else {
    ignore(self.interp.run(program.stmts)) catch {
      err => raise classify_runtime_error(err)
    }
  }
}

///|
/// Evaluate a pre-resolved module graph in this Shell's Realm. Host globals,
/// output, arguments, and pending jobs are shared with script evaluation.
pub fn Shell::run_modules(
  self : Shell,
  modules : Array[(String, String)],
) -> Unit raise ShellError {
  ignore(self.interp.run_modules(modules)) catch {
    err => raise classify_runtime_error(err)
  }
}

///|
/// Install command-line arguments without parsing an extra JavaScript setup
/// program. `arguments` follows d8/JSC and excludes the script name;
/// `scriptArgs` follows QuickJS and includes it as element zero.
pub fn Shell::set_arguments(
  self : Shell,
  script_name : String,
  args : Array[String],
) -> Unit raise ShellError {
  let arguments_json = Json::array(args.map(arg => Json::string(arg)))
  let script_args : Array[String] = [script_name]
  for arg in args {
    script_args.push(arg)
  }
  let script_args_json = Json::array(script_args.map(arg => Json::string(arg)))
  let arguments = @runtime.json_to_realm_value(
    self.interp.realm_state,
    arguments_json,
  ) catch {
    @runtime.JsonBridgeFailure(message) => raise InternalError(message)
  }
  let script_arguments = @runtime.json_to_realm_value(
    self.interp.realm_state,
    script_args_json,
  ) catch {
    @runtime.JsonBridgeFailure(message) => raise InternalError(message)
  }
  self.interp.global.def_builtin("arguments", arguments)
  self.interp.global.def_builtin("scriptArgs", script_arguments)
  ignore(
    self.interp.set_property(
      self.interp.global_this,
      "arguments",
      arguments,
      @token.Loc::default(),
    ),
  ) catch {
    err => raise classify_runtime_error(err)
  }
  ignore(
    self.interp.set_property(
      self.interp.global_this,
      "scriptArgs",
      script_arguments,
      @token.Loc::default(),
    ),
  ) catch {
    err => raise classify_runtime_error(err)
  }
}

///|
pub fn Shell::take_output(self : Shell) -> Array[String] {
  let output = self.interp.host.output.copy()
  self.interp.host.output.clear()
  output
}

///|
pub fn Shell::drain_jobs(self : Shell) -> Unit raise ShellError {
  while self.interp.host.microtask_queue.length() > 0 {
    self.interp.run_microtasks() catch {
      err => raise classify_runtime_error(err)
    }
  }
  self.interp.run_timers() catch {
    err => raise classify_runtime_error(err)
  }
}
