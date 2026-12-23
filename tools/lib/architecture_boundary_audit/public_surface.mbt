///|
const ROOT_MODULE_NAME = "dowdiness/js_engine"

///|
const INTERNAL_PACKAGE_PREFIX = "dowdiness/js_engine/internal/"

///|
let allowed_public_library_packages : Array[String] = [
  "dowdiness/js_engine", "dowdiness/js_engine/shell", "dowdiness/js_engine/web_apis",
]

///|
#derive(Debug)
struct PublicPackageSurface {
  pkg : String
  mbti_path : String
  imports : Array[String]
}

///|
pub extend PublicPackageSurface with @debug.Debug::{to_repr}

///|
fn is_executable_manifest(source : String) -> Bool {
  for raw_line in source.split("\n") {
    let no_comment = match raw_line.to_owned().find("//") {
      Some(idx) => raw_line.to_owned()[:idx].to_owned()
      None => raw_line.to_owned()
    }
    let line = no_comment.trim().to_owned()
    if line.contains("pkgtype") && line.contains("\"executable\"") {
      return true
    }
    if line.has_prefix("is-main") && line.contains("true") {
      return true
    }
  }
  false
}

///|
fn parse_mbti_header(source : String) -> (String, Array[String]) {
  let imports : Array[String] = []
  let mut pkg_name = ""
  let mut in_import_block = false
  for raw_line in source.split("\n") {
    let line = raw_line.trim().to_owned()
    if line.has_prefix("package ") {
      let strings = quoted_strings(line)
      if strings.length() > 0 {
        pkg_name = strings[0]
      }
    } else if line.has_prefix("import {") || line == "import {" {
      in_import_block = true
    } else if in_import_block {
      if line.has_prefix("}") {
        in_import_block = false
      } else {
        for s in quoted_strings(line) {
          imports.push(s)
        }
      }
    }
  }
  (pkg_name, imports)
}

///|
fn mbti_path_for_dir(rel_dir : String) -> String {
  if rel_dir == "." || rel_dir == "" {
    "pkg.generated.mbti"
  } else {
    @path_utils.join_path(rel_dir, "pkg.generated.mbti")
  }
}

///|
fn discover_public_library_surfaces(
  root : String,
) -> (Array[PublicPackageSurface], Array[String]) raise {
  let source_dir = module_source_dir(root)
  let scan_root = match source_dir {
    Some(src) => src
    None => "."
  }
  let manifest_dirs : Array[String] = []
  collect_manifest_dirs(root, scan_root, manifest_dirs)
  manifest_dirs.sort()
  let surfaces : Array[PublicPackageSurface] = []
  let missing_mbti : Array[String] = []
  for rel_dir in manifest_dirs {
    let logical_rel = package_rel_path(rel_dir, source_dir)
    if logical_rel == "internal" || logical_rel.has_prefix("internal/") {
      continue
    }
    let manifest_path = @path_utils.join_path(root, manifest_rel_path(rel_dir))
    let manifest_source = @fs.read_file_to_string(manifest_path)
    if is_executable_manifest(manifest_source) {
      continue
    }
    let pkg = if logical_rel == "." {
      ROOT_MODULE_NAME
    } else {
      "\{ROOT_MODULE_NAME}/\{logical_rel}"
    }
    let mbti_rel = mbti_path_for_dir(rel_dir)
    let mbti_full = @path_utils.join_path(root, mbti_rel)
    if !@fs.is_file(mbti_full) {
      missing_mbti.push("\{pkg} (expected \{mbti_rel})")
      continue
    }
    let mbti_source = @fs.read_file_to_string(mbti_full)
    let (parsed_pkg, imports) = parse_mbti_header(mbti_source)
    let effective_pkg = if parsed_pkg != "" { parsed_pkg } else { pkg }
    surfaces.push({ pkg: effective_pkg, mbti_path: mbti_rel, imports, })
  }
  surfaces.sort_by((a, b) => a.pkg.compare(b.pkg))
  (surfaces, missing_mbti)
}

///|
fn render_public_surface_report(
  surfaces : Array[PublicPackageSurface],
  missing_mbti : Array[String],
  list_surfaces~ : Bool,
) -> (Array[String], Array[String], Int32) {
  let stdout_lines : Array[String] = []
  let stderr_lines : Array[String] = []
  if list_surfaces {
    for surface in surfaces {
      stdout_lines.push("\{surface.pkg} (\{surface.mbti_path})")
      for imp in surface.imports {
        stdout_lines.push("  import \{imp}")
      }
    }
  }
  let unexpected_pkgs : Array[String] = []
  let leaked_imports : Array[String] = []
  for surface in surfaces {
    if !allowed_public_library_packages.contains(surface.pkg) {
      unexpected_pkgs.push("\{surface.pkg} (\{surface.mbti_path})")
    }
    for imp in surface.imports {
      if imp.has_prefix(INTERNAL_PACKAGE_PREFIX) {
        leaked_imports.push(
          "\{surface.pkg} (\{surface.mbti_path}) imports \{imp}",
        )
      }
    }
  }
  let missing_pkgs : Array[String] = []
  for expected in allowed_public_library_packages {
    let present = surfaces.any(s => s.pkg == expected) ||
      missing_mbti.any(m => m.has_prefix("\{expected} "))
    if !present {
      missing_pkgs.push(expected)
    }
  }
  if unexpected_pkgs.length() > 0 ||
    missing_pkgs.length() > 0 ||
    missing_mbti.length() > 0 ||
    leaked_imports.length() > 0 {
    stderr_lines.push("public surface contract failed:")
    if unexpected_pkgs.length() > 0 {
      stderr_lines.push("")
      stderr_lines.push("unexpected public library packages:")
      for item in unexpected_pkgs {
        stderr_lines.push("- \{item}")
      }
    }
    if missing_pkgs.length() > 0 {
      stderr_lines.push("")
      stderr_lines.push("missing expected public library packages:")
      for item in missing_pkgs {
        stderr_lines.push("- \{item}")
      }
    }
    if missing_mbti.length() > 0 {
      stderr_lines.push("")
      stderr_lines.push("public packages missing pkg.generated.mbti:")
      for item in missing_mbti {
        stderr_lines.push("- \{item}")
      }
    }
    if leaked_imports.length() > 0 {
      stderr_lines.push("")
      stderr_lines.push("public .mbti files leaking internal packages:")
      for item in leaked_imports {
        stderr_lines.push("- \{item}")
      }
    }
    (stdout_lines, stderr_lines, 1)
  } else {
    stdout_lines.push(
      "ok: public surface contract verified (\{surfaces.length()} public packages, 0 internal imports leaked)",
    )
    (stdout_lines, stderr_lines, 0)
  }
}

///|
fn run_public_surface_contract(
  root~ : String,
  list_surfaces~ : Bool,
) -> (Array[String], Array[String], Int32) raise {
  let (surfaces, missing_mbti) = discover_public_library_surfaces(root)
  render_public_surface_report(surfaces, missing_mbti, list_surfaces~)
}
