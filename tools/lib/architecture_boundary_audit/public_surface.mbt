///|
#derive(Debug)
enum MbtiSurface {
  Missing
  InvalidHeader(String)
  Present(Array[String])
}

///|
pub extend MbtiSurface with @debug.Debug::{to_repr}

///|
#derive(Debug)
struct PublicPackageSurface {
  pkg : String
  mbti_path : String
  mbti : MbtiSurface
}

///|
pub extend PublicPackageSurface with @debug.Debug::{to_repr}

///|
fn is_executable_manifest(source : String) -> Bool {
  for raw_line in source.split("\n") {
    let owned = raw_line.to_owned()
    let no_comment = match owned.find("//") {
      Some(idx) => owned[:idx].to_owned()
      None => owned
    }
    let line = no_comment.trim().to_owned()
    if line.contains("pkgtype") && line.contains("\"executable\"") {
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
    } else if line.has_prefix("import {") {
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
fn full_package_name(mod_name : String, logical_rel : String) -> String {
  if logical_rel == "." {
    mod_name
  } else {
    "\{mod_name}/\{logical_rel}"
  }
}

///|
fn discover_public_library_surfaces(
  root : String,
  mod_name : String,
) -> Array[PublicPackageSurface] raise {
  let source_dir = module_source_dir(root)
  let scan_root = match source_dir {
    Some(src) => src
    None => "."
  }
  let manifest_dirs : Array[String] = []
  collect_manifest_dirs(root, scan_root, manifest_dirs)
  manifest_dirs.sort()
  let surfaces : Array[PublicPackageSurface] = []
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
    let pkg = full_package_name(mod_name, logical_rel)
    let mbti_rel = mbti_path_for_dir(rel_dir)
    let mbti_full = @path_utils.join_path(root, mbti_rel)
    let mbti = if !@fs.is_file(mbti_full) {
      MbtiSurface::Missing
    } else {
      let (parsed_pkg, imports) = parse_mbti_header(
        @fs.read_file_to_string(mbti_full),
      )
      if parsed_pkg == "" {
        MbtiSurface::InvalidHeader("missing package declaration")
      } else if parsed_pkg != pkg {
        MbtiSurface::InvalidHeader(
          "declared package \"\{parsed_pkg}\" does not match expected \"\{pkg}\"",
        )
      } else {
        MbtiSurface::Present(imports)
      }
    }
    surfaces.push({ pkg, mbti_path: mbti_rel, mbti, })
  }
  surfaces.sort_by((a, b) => a.pkg.compare(b.pkg))
  surfaces
}

///|
fn render_public_surface_report(
  surfaces : Array[PublicPackageSurface],
  expected_public_pkgs : Array[String],
  internal_prefix : String,
  list_surfaces~ : Bool,
) -> (Array[String], Array[String], Int32) {
  let stdout_lines : Array[String] = []
  let stderr_lines : Array[String] = []
  if list_surfaces {
    for surface in surfaces {
      stdout_lines.push("\{surface.pkg} (\{surface.mbti_path})")
      match surface.mbti {
        Present(imports) =>
          for imp in imports {
            stdout_lines.push("  import \{imp}")
          }
        Missing => stdout_lines.push("  <missing pkg.generated.mbti>")
        InvalidHeader(reason) =>
          stdout_lines.push("  <invalid .mbti: \{reason}>")
      }
    }
  }
  let unexpected_pkgs : Array[String] = []
  let missing_mbti : Array[String] = []
  let invalid_mbti : Array[String] = []
  let leaked_imports : Array[String] = []
  for surface in surfaces {
    if !expected_public_pkgs.contains(surface.pkg) {
      unexpected_pkgs.push("\{surface.pkg} (\{surface.mbti_path})")
    }
    match surface.mbti {
      Missing =>
        missing_mbti.push("\{surface.pkg} (expected \{surface.mbti_path})")
      InvalidHeader(reason) =>
        invalid_mbti.push("\{surface.pkg} (\{surface.mbti_path}): \{reason}")
      Present(imports) =>
        for imp in imports {
          if imp.has_prefix(internal_prefix) {
            leaked_imports.push(
              "\{surface.pkg} (\{surface.mbti_path}) imports \{imp}",
            )
          }
        }
    }
  }
  let missing_pkgs : Array[String] = []
  for expected in expected_public_pkgs {
    if !surfaces.any(s => s.pkg == expected) {
      missing_pkgs.push(expected)
    }
  }
  if unexpected_pkgs.length() > 0 ||
    missing_pkgs.length() > 0 ||
    missing_mbti.length() > 0 ||
    invalid_mbti.length() > 0 ||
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
    if invalid_mbti.length() > 0 {
      stderr_lines.push("")
      stderr_lines.push("public .mbti header mismatches:")
      for item in invalid_mbti {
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
  let mod_name = module_name(root)
  let rules = load_rules(root)
  let expected_public_pkgs = rules.public_packages.map(rel => {
    full_package_name(mod_name, rel)
  })
  expected_public_pkgs.sort()
  let surfaces = discover_public_library_surfaces(root, mod_name)
  render_public_surface_report(
    surfaces,
    expected_public_pkgs,
    "\{mod_name}/internal/",
    list_surfaces~,
  )
}
