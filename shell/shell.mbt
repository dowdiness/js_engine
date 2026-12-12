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
fn classify_engine_error(err : @js_engine.EngineError) -> ShellError {
  match err {
    @js_engine.ParseFailed(diag) => ParseError(diag.message)
    @js_engine.Thrown(val, _) => JavaScriptException(val.to_string())
    @js_engine.Terminated(_, diag) => InternalError(diag.message)
    @js_engine.HostFailed(_, diag) => InternalError(diag.message)
    @js_engine.InvalidState(_, diag) => InternalError(diag.message)
    @js_engine.ConversionFailed(diag) => InternalError(diag.message)
    @js_engine.GlobalConflict(diag) => InternalError(diag.message)
    @js_engine.TypeMismatch(_) => InternalError(err.to_string())
    @js_engine.ForeignValue =>
      InternalError("Foreign value from a different Agent")
    @js_engine.ExpiredCallback =>
      InternalError("Host callback used after return")
  }
}

///|
priv struct ShellModuleHooks {
  sources : Map[String, String]
}

///|
impl @js_engine.HostHooks for ShellModuleHooks with fn load_imported_module(
  self,
  _referrer,
  specifier,
) raise {
  guard self.sources.get(specifier) is Some(source) else {
    fail("module not found: " + specifier)
  }
  @js_engine.ModuleSource(specifier~, source~)
}

///|
fn throw_js_error(
  ctx : @js_engine.CallContext,
  ctor_name : String,
  message : String,
  target? : @js_engine.Realm,
) -> @js_engine.Value raise {
  let realm = target.unwrap_or(ctx.realm())
  let ctor = realm[ctor_name]
  let err_val = ctx.construct(ctor, [message])
  ctx.throw_value(err_val)
}

///|
fn install_shell_readers(
  realm : @js_engine.Realm,
  load_script : (String, String?) -> ScriptSource raise,
  read_bytes : ((String, String?) -> Bytes raise)?,
  current_referrer : () -> String?,
) -> Unit raise @js_engine.EngineError {
  let read = realm.create_function(name="read", fn(ctx, args) raise {
    guard args.length() > 0 else {
      return throw_js_error(ctx, "TypeError", "read() requires a file name")
    }
    let file_name = args[0].to_string()
    let is_binary = args.length() > 1 && args[1].to_string() == "binary"
    if is_binary {
      guard read_bytes is Some(reader) else {
        return throw_js_error(
          ctx, "Error", "binary file reads are not available in this host",
        )
      }
      let bytes = reader(file_name, current_referrer()) catch {
        err =>
          return throw_js_error(
            ctx,
            "Error",
            "cannot read '\{file_name}': \{err}",
          )
      }
      return @js_engine.IntoValue::into_value(bytes, ctx.realm())
    }
    let loaded = load_script(file_name, current_referrer()) catch {
      err =>
        return throw_js_error(
          ctx,
          "Error",
          "cannot read '\{file_name}': \{err}",
        )
    }
    @js_engine.IntoValue::into_value(loaded.source, ctx.realm())
  })
  realm["read"] = read
  realm["readFile"] = read
}

///|
fn eval_value_in_callback(
  ctx : @js_engine.CallContext,
  source : String,
  target? : @js_engine.Realm,
) -> @js_engine.Value raise {
  try {
    match target {
      Some(r) => ctx.eval(source, realm=r)
      None => ctx.eval(source)
    }
  } catch {
    @js_engine.ParseFailed(diag) =>
      throw_js_error(ctx, "SyntaxError", diag.message, target?)
    err => raise err
  }
}

///|
fn eval_in_callback(
  ctx : @js_engine.CallContext,
  source : String,
  target? : @js_engine.Realm,
) -> Unit raise {
  ignore(eval_value_in_callback(ctx, source, target?))
}

///|
/// Install the Test262 `$262` host object and `print()` stub onto `realm`
/// using only the public `@js_engine` API.
fn install_test262_harness(
  realm : @js_engine.Realm,
) -> @js_engine.Value raise @js_engine.EngineError {
  realm["print"] = realm.create_function(name="print", fn(ctx, _args) raise {
    ctx.realm().undefined()
  })
  let agent_obj = realm.create_object()
  let unsupported_agent_methods = [
    "start", "broadcast", "getReport", "sleep", "monotonicNow",
  ]
  for method_name in unsupported_agent_methods {
    agent_obj[method_name] = realm.create_function(name=method_name, fn(
      ctx,
      _args,
    ) raise {
      throw_js_error(
        ctx,
        "TypeError",
        "$262.agent.\{method_name} is not supported",
      )
    })
  }
  let dollar262 = realm.create_object()
  dollar262["global"] = realm.global_this()
  dollar262["agent"] = agent_obj
  dollar262["gc"] = realm.create_function(name="gc", fn(ctx, _args) raise {
    ctx.realm().undefined()
  })
  dollar262["createRealm"] = realm.create_function(name="createRealm", fn(
    ctx,
    _args,
  ) raise {
    let child_realm = ctx.create_realm()
    install_test262_harness(child_realm)
  })
  dollar262["evalScript"] = realm.create_function(name="evalScript", fn(
    ctx,
    args,
  ) raise {
    let code = if args.length() > 0 { args[0].to_string() } else { "" }
    eval_value_in_callback(ctx, code, target=realm)
  })
  dollar262["detachArrayBuffer"] = realm.create_function(
    name="detachArrayBuffer",
    fn(ctx, args) raise {
      guard args.length() > 0 else {
        return throw_js_error(
          ctx, "TypeError", "$262.detachArrayBuffer requires an ArrayBuffer argument",
        )
      }
      realm.detach_array_buffer(args[0]) catch {
        @js_engine.TypeMismatch(_) =>
          return throw_js_error(
            ctx, "TypeError", "$262.detachArrayBuffer requires an ArrayBuffer argument",
          )
        err => raise err
      }
      ctx.realm().undefined()
    },
  )
  realm["$262"] = dollar262
  dollar262
}

///|
/// A persistent JavaScript shell realm built purely on the public ECMA-262
/// `@js_engine` facade and `@web_apis`.
pub struct Shell {
  priv agent : @js_engine.Agent
  priv realm : @js_engine.Realm
  priv timers : @web_apis.Timers
  priv output : Array[String]
  priv module_sources : Map[String, String]
  priv load_script : (String, String?) -> ScriptSource raise
  priv read_bytes : ((String, String?) -> Bytes raise)?
  priv load_stack : Array[String]
}

///|
fn Shell::load_referrer(self : Shell) -> String? {
  self.load_stack.last()
}

///|
fn Shell::install_load_function(
  self : Shell,
) -> Unit raise @js_engine.EngineError {
  self.realm.define_function("load", fn(ctx, args) raise {
    guard args.length() > 0 else {
      return throw_js_error(ctx, "TypeError", "load() requires a script name")
    }
    let script_name = args[0].to_string()
    let loaded = (self.load_script)(script_name, self.load_referrer()) catch {
      err =>
        return throw_js_error(
          ctx,
          "Error",
          "cannot load '\{script_name}': \{err}",
        )
    }
    self.load_stack.push(loaded.name)
    defer ignore(self.load_stack.pop())
    eval_in_callback(ctx, loaded.source)
    ctx.realm().undefined()
  })
}

///|
fn Shell::run_in_child_realm(
  self : Shell,
  ctx : @js_engine.CallContext,
  source : String,
) -> @js_engine.Value raise {
  let child_realm = ctx.create_realm()
  ignore(
    @web_apis.install_console(
      child_realm,
      mode=@web_apis.ConsoleMode::Sink(fn(_kind, text) {
        self.output.push(text)
      }),
    ),
  )
  let child_load_stack : Array[String] = []
  let child_referrer = () => {
    match child_load_stack.last() {
      Some(name) => Some(name)
      None => self.load_referrer()
    }
  }
  install_shell_readers(
    child_realm,
    self.load_script,
    self.read_bytes,
    child_referrer,
  )
  child_realm["loadString"] = child_realm.create_function(name="loadString", fn(
    child_ctx,
    load_args,
  ) raise {
    guard load_args.length() > 0 else {
      return throw_js_error(
        child_ctx, "TypeError", "loadString() requires source text",
      )
    }
    eval_in_callback(child_ctx, load_args[0].to_string())
    child_ctx.realm().undefined()
  })
  child_realm["load"] = child_realm.create_function(name="load", fn(
    child_ctx,
    load_args,
  ) raise {
    guard load_args.length() > 0 else {
      return throw_js_error(
        child_ctx, "TypeError", "load() requires a script name",
      )
    }
    let script_name = load_args[0].to_string()
    let loaded = (self.load_script)(script_name, child_referrer()) catch {
      err =>
        return throw_js_error(
          child_ctx,
          "Error",
          "cannot load '\{script_name}': \{err}",
        )
    }
    child_load_stack.push(loaded.name)
    defer ignore(child_load_stack.pop())
    eval_in_callback(child_ctx, loaded.source)
    child_ctx.realm().undefined()
  })
  eval_in_callback(ctx, source, target=child_realm)
  child_realm.global_this()
}

///|
fn Shell::install_run_string_function(
  self : Shell,
) -> Unit raise @js_engine.EngineError {
  self.realm.define_function("runString", fn(ctx, args) raise {
    let source = if args.length() == 0 { "" } else { args[0].to_string() }
    self.run_in_child_realm(ctx, source)
  })
}

///|
fn Shell::install_performance_object(
  self : Shell,
  now_ms : () -> Double,
) -> Unit raise @js_engine.EngineError {
  let perf = self.realm.create_object()
  perf["now"] = self.realm.create_function(name="now", fn(ctx, _args) raise {
    @js_engine.IntoValue::into_value(now_ms(), ctx.realm())
  })
  perf["mark"] = self.realm.create_function(name="mark", fn(ctx, _args) raise {
    ctx.realm().undefined()
  })
  perf["measure"] = self.realm.create_function(name="measure", fn(
    ctx,
    _args,
  ) raise {
    ctx.realm().undefined()
  })
  self.realm["performance"] = perf
}

///|
pub fn Shell::Shell(
  load_script~ : (String, String?) -> ScriptSource raise,
  read_bytes~ : ((String, String?) -> Bytes raise)? = None,
  now_ms~ : (() -> Double)? = None,
  annex_b~ : Bool = false,
) -> Shell {
  let output : Array[String] = []
  let module_sources : Map[String, String] = Map([])
  let hooks : ShellModuleHooks = { sources: module_sources, }
  let agent = @js_engine.Agent(hooks~, annex_b~)
  try {
    let realm = agent.create_realm()
    ignore(
      @web_apis.install_console(
        realm,
        mode=@web_apis.ConsoleMode::Sink(fn(_kind, text) { output.push(text) }),
      ),
    )
    let timers = @web_apis.install_timers(realm)
    @web_apis.install_queue_microtask(realm)
    let shell = {
      agent,
      realm,
      timers,
      output,
      module_sources,
      load_script,
      read_bytes,
      load_stack: [],
    }
    shell.install_load_function()
    install_shell_readers(realm, load_script, read_bytes, () => {
      shell.load_referrer()
    })
    shell.install_run_string_function()
    ignore(install_test262_harness(realm))
    if now_ms is Some(clock) {
      shell.install_performance_object(clock)
    }
    shell
  } catch {
    err => abort("Shell initialization failed: \{err}")
  }
}

///|
/// Resolve and execute a script as the shell entry point.
pub fn Shell::run_file(self : Shell, path : String) -> Unit raise ShellError {
  let referrer = self.load_referrer()
  let loaded = (self.load_script)(path, referrer) catch {
    err => raise InternalError("cannot load '\{path}': \{err}")
  }
  self.load_stack.push(loaded.name)
  defer ignore(self.load_stack.pop())
  self.eval(loaded.source)
}

///|
/// Evaluate source in the shell's persistent realm without changing the load
/// referrer. This is the implementation of the command-line `-e` mode.
pub fn Shell::eval(self : Shell, source : String) -> Unit raise ShellError {
  ignore(self.realm.eval(source)) catch {
    err => raise classify_engine_error(err)
  }
}

///|
/// Evaluate a pre-resolved module graph in this Shell's Realm. Host globals,
/// output, arguments, and pending jobs are shared with script evaluation.
pub fn Shell::run_modules(
  self : Shell,
  modules : Array[(String, String)],
) -> Unit raise ShellError {
  let sources : Array[@js_engine.ModuleSource] = []
  for pair in modules {
    let (specifier, source) = pair
    self.module_sources[specifier] = source
    sources.push(@js_engine.ModuleSource(specifier~, source~))
  }
  self.realm.evaluate_modules(sources) catch {
    err => raise classify_engine_error(err)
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
  let script_args : Array[String] = [script_name]
  for arg in args {
    script_args.push(arg)
  }
  try {
    self.realm["arguments"] = args
    self.realm["scriptArgs"] = script_args
  } catch {
    err => raise classify_engine_error(err)
  }
}

///|
pub fn Shell::take_output(self : Shell) -> Array[String] {
  let output = self.output.copy()
  self.output.clear()
  output
}

///|
pub fn Shell::drain_jobs(self : Shell) -> Unit raise ShellError {
  ignore(self.agent.drain_jobs()) catch {
    err => raise classify_engine_error(err)
  }
  self.timers.run_all() catch {
    err => raise classify_engine_error(err)
  }
}
