///|
fn remove_path_recursive(path : String) -> Unit raise {
  if !@fs.path_exists(path) {
    return
  }
  if @fs.is_dir(path) {
    for entry in @fs.read_dir(path) {
      remove_path_recursive(@path_utils.join_path(path, entry))
    }
    @fs.remove_dir(path)
  } else {
    @fs.remove_file(path)
  }
}

///|
fn with_temp_repo(root : String, body : (String) -> Unit raise) -> Unit raise {
  remove_path_recursive(root)
  defer remove_path_recursive(root)
  body(root)
}

///|
fn write_public_surface_fixture(
  root : String,
  rel_path : String,
  content : String,
) -> Unit raise {
  let full_path = @path_utils.join_path(root, rel_path)
  let parent = @path_utils.dirname(full_path)
  if !@fs.path_exists(parent) {
    @fs.create_dir(parent)
  }
  @fs.write_string_to_file(full_path, content)
}

///|
fn ensure_public_surface_dirs(
  root : String,
  dirs : Array[String],
) -> Unit raise {
  if !@fs.path_exists(root) {
    @fs.create_dir(root)
  }
  for rel in dirs {
    let full = @path_utils.join_path(root, rel)
    if !@fs.path_exists(full) {
      @fs.create_dir(full)
    }
  }
}

///|
fn public_surface_rules_json() -> String {
  (
    #|{
    #|  "version": 1,
    #|  "public_packages": [".", "shell", "web_apis"],
    #|  "package_groups": [],
    #|  "allowed_imports": [],
    #|  "allowlisted_import_debt": []
    #|}
    #|
  )
}

///|
fn create_valid_public_surface_repo(root : String) -> Unit raise {
  ensure_public_surface_dirs(root, [
    "scripts", "src", "src/shell", "src/web_apis", "src/cmd", "src/cmd/main", "src/internal",
    "src/internal/vm", "src/internal/vm/runtime",
  ])
  write_public_surface_fixture(
    root, "moon.mod", "name = \"dowdiness/js_engine\"\nsource = \"src\"\n",
  )
  write_public_surface_fixture(
    root,
    "scripts/architecture_boundary_rules.json",
    public_surface_rules_json(),
  )
  write_public_surface_fixture(root, "src/moon.pkg", "import {}\n")
  write_public_surface_fixture(
    root,
    "src/pkg.generated.mbti",
    (
      #|// Generated using `moon info`, DON'T EDIT IT
      #|package "dowdiness/js_engine"
      #|
      #|import {
      #|  "moonbitlang/core/json",
      #|}
      #|
      #|type Agent
      #|
    ),
  )
  write_public_surface_fixture(root, "src/web_apis/moon.pkg", "import {}\n")
  write_public_surface_fixture(
    root,
    "src/web_apis/pkg.generated.mbti",
    (
      #|// Generated using `moon info`, DON'T EDIT IT
      #|package "dowdiness/js_engine/web_apis"
      #|
      #|import {
      #|  "dowdiness/js_engine",
      #|}
      #|
      #|type Console
      #|
    ),
  )
  write_public_surface_fixture(root, "src/shell/moon.pkg", "import {}\n")
  write_public_surface_fixture(
    root,
    "src/shell/pkg.generated.mbti",
    (
      #|// Generated using `moon info`, DON'T EDIT IT
      #|package "dowdiness/js_engine/shell"
      #|
      #|type Shell
      #|
    ),
  )
  write_public_surface_fixture(
    root, "src/cmd/main/moon.pkg", "import {}\npkgtype(kind: \"executable\")\n",
  )
  write_public_surface_fixture(
    root, "src/internal/vm/runtime/moon.pkg", "import {}\n",
  )
  write_public_surface_fixture(
    root,
    "src/internal/vm/runtime/pkg.generated.mbti",
    (
      #|package "dowdiness/js_engine/internal/vm/runtime"
      #|type Value
      #|
    ),
  )
}

///|
test "current repo public surface contract passes" {
  let root = @path_utils.find_repo_root()
  let (stdout_lines, stderr_lines, code) = run_public_surface_contract(
    load_repo_context(root),
    list_surfaces=false,
  )
  assert_eq(code, 0)
  assert_eq(stderr_lines.length(), 0)
  assert_true(
    stdout_lines.any(line => {
      line.contains(
        "ok: public surface contract verified (3 public packages, 0 internal imports leaked)",
      )
    }),
  )
}

///|
test "unexpected public library package is rejected" {
  with_temp_repo("/tmp/js_engine_public_surface_unexpected_pkg", root => {
    create_valid_public_surface_repo(root)
    ensure_public_surface_dirs(root, ["src/extra"])
    write_public_surface_fixture(root, "src/extra/moon.pkg", "import {}\n")
    write_public_surface_fixture(
      root, "src/extra/pkg.generated.mbti", "package \"dowdiness/js_engine/extra\"\n",
    )
    let (_stdout, stderr_lines, code) = run_public_surface_contract(
      load_repo_context(root),
      list_surfaces=false,
    )
    assert_eq(code, 1)
    assert_true(
      stderr_lines.any(line => {
        line.contains("unexpected public library packages:")
      }),
    )
    assert_true(
      stderr_lines.any(line => line.contains("dowdiness/js_engine/extra")),
    )
  })
}

///|
test "leaked internal import in public mbti is rejected" {
  with_temp_repo("/tmp/js_engine_public_surface_internal_leak", root => {
    create_valid_public_surface_repo(root)
    write_public_surface_fixture(
      root,
      "src/pkg.generated.mbti",
      (
        #|package "dowdiness/js_engine"
        #|
        #|import {
        #|  "dowdiness/js_engine/internal/vm/runtime",
        #|  "dowdiness/js_engine/internal",
        #|}
        #|
        #|type Agent
        #|
      ),
    )
    let (_stdout, stderr_lines, code) = run_public_surface_contract(
      load_repo_context(root),
      list_surfaces=false,
    )
    assert_eq(code, 1)
    assert_true(
      stderr_lines.any(line => {
        line.contains("public .mbti files leaking internal packages:")
      }),
    )
    assert_true(
      stderr_lines.any(line => {
        line.contains("dowdiness/js_engine/internal/vm/runtime")
      }),
    )
    assert_true(
      stderr_lines.any(line => {
        line.contains("imports dowdiness/js_engine/internal")
      }),
    )
  })
}

///|
test "mismatched package declaration in public mbti is rejected" {
  with_temp_repo("/tmp/js_engine_public_surface_header_mismatch", root => {
    create_valid_public_surface_repo(root)
    write_public_surface_fixture(
      root, "src/shell/pkg.generated.mbti", "package \"dowdiness/js_engine/wrong_name\"\n",
    )
    let (_stdout, stderr_lines, code) = run_public_surface_contract(
      load_repo_context(root),
      list_surfaces=false,
    )
    assert_eq(code, 1)
    assert_true(
      stderr_lines.any(line => line.contains("public .mbti header mismatches:")),
    )
    assert_true(
      stderr_lines.any(line => line.contains("dowdiness/js_engine/wrong_name")),
    )
  })
}

///|
test "missing expected public package is rejected" {
  with_temp_repo("/tmp/js_engine_public_surface_missing_pkg", root => {
    ensure_public_surface_dirs(root, ["scripts", "src"])
    write_public_surface_fixture(
      root, "moon.mod", "name = \"dowdiness/js_engine\"\nsource = \"src\"\n",
    )
    write_public_surface_fixture(
      root,
      "scripts/architecture_boundary_rules.json",
      public_surface_rules_json(),
    )
    write_public_surface_fixture(root, "src/moon.pkg", "import {}\n")
    write_public_surface_fixture(
      root, "src/pkg.generated.mbti", "package \"dowdiness/js_engine\"\n",
    )
    let (_stdout, stderr_lines, code) = run_public_surface_contract(
      load_repo_context(root),
      list_surfaces=false,
    )
    assert_eq(code, 1)
    assert_true(
      stderr_lines.any(line => {
        line.contains("missing expected public library packages:")
      }),
    )
    assert_true(
      stderr_lines.any(line => line.contains("dowdiness/js_engine/web_apis")),
    )
  })
}

///|
test "list_surfaces prints public packages and their mbti imports" {
  with_temp_repo("/tmp/js_engine_public_surface_list", root => {
    create_valid_public_surface_repo(root)
    let (stdout_lines, stderr_lines, code) = run_public_surface_contract(
      load_repo_context(root),
      list_surfaces=true,
    )
    assert_eq(code, 0)
    assert_eq(stderr_lines.length(), 0)
    assert_true(
      stdout_lines.any(line => {
        line == "dowdiness/js_engine (src/pkg.generated.mbti)"
      }),
    )
    assert_true(
      stdout_lines.any(line => line == "  import moonbitlang/core/json"),
    )
    assert_true(
      stdout_lines.any(line => {
        line == "dowdiness/js_engine/web_apis (src/web_apis/pkg.generated.mbti)"
      }),
    )
  })
}

///|
test "missing pkg.generated.mbti in public package is rejected" {
  with_temp_repo("/tmp/js_engine_public_surface_missing_mbti", root => {
    create_valid_public_surface_repo(root)
    @fs.remove_file(@path_utils.join_path(root, "src/shell/pkg.generated.mbti"))
    let (_stdout, stderr_lines, code) = run_public_surface_contract(
      load_repo_context(root),
      list_surfaces=false,
    )
    assert_eq(code, 1)
    assert_true(
      stderr_lines.any(line => {
        line.contains("public packages missing pkg.generated.mbti:")
      }),
    )
    assert_true(
      stderr_lines.any(line => line.contains("dowdiness/js_engine/shell")),
    )
  })
}
