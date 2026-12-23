///|
fn program_args(args : Array[String]) -> ArrayView[String] {
  if args.length() >= 1 {
    args[1:]
  } else {
    args[0:]
  }
}

///|
#borrow(message)
extern "c" fn stderr_write_bytes(message : Bytes) -> Unit = "moonbit_architecture_boundary_audit_stderr_write"

///|
fn exit_with_error() -> Unit {
  @sys.exit(1)
}

///|
fn eprintln(line : String) -> Unit {
  stderr_write_bytes(@utf8.encode(line + "\n"))
}

///|
fn main {
  let cmd = @argparse.Command(
    "architecture-boundary-audit",
    flags=[
      @argparse.FlagArg(
        "list-imports",
        about="Print classified package import edges.",
      ),
      @argparse.FlagArg(
        "list-representation",
        about="Print classified compiler and stdlib representation access.",
      ),
      @argparse.FlagArg(
        "list-surfaces",
        about="Print verified public library packages and their .mbti imports.",
      ),
    ],
    options=[
      @argparse.OptionArg(
        "root",
        default_values=["."],
        about="Repository root to scan (default: current directory)",
      ),
    ],
    about="Check Stage 0 architecture import boundaries and representation access against allowlist inventories.",
  )
  let matches = cmd.parse(argv=program_args(@env.args()), env=Map([])) catch {
    err => {
      eprintln("\{err}")
      exit_with_error()
      return
    }
  }
  let root = match matches.values.get("root") {
    Some(values) if values.length() > 0 => values[0]
    _ => "."
  }
  let list_imports = match matches.flags.get("list-imports") {
    Some(true) => true
    _ => false
  }
  let list_representation = match matches.flags.get("list-representation") {
    Some(true) => true
    _ => false
  }
  let list_surfaces = match matches.flags.get("list-surfaces") {
    Some(true) => true
    _ => false
  }
  let (stdout_lines, stderr_lines, code) = @audit.run(
    root~,
    list_imports~,
    list_representation~,
    list_surfaces~,
  ) catch {
    err => {
      eprintln("Error: \{err}")
      exit_with_error()
      return
    }
  }
  for line in stdout_lines {
    println(line)
  }
  for line in stderr_lines {
    eprintln(line)
  }
  if code != 0 {
    exit_with_error()
  }
}
