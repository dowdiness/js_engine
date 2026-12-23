///|
priv enum MbtiSurface {
  Missing
  InvalidHeader(String)
  Present(Array[String])
}

///|
priv struct PublicPackageSurface {
  pkg : String
  mbti_path : String
  mbti : MbtiSurface
}

///|
fn is_executable_manifest(source : String) -> Bool {
  for raw_line in source.split("\n") {
    let line = match raw_line.find("//") {
      Some(idx) => raw_line[:idx].trim()
      None => raw_line.trim()
    }
    if line =~ re"pkgtype[ \t]*\([ \t]*kind[ \t]*:[ \t]*\"executable\"[ \t]*\)" {
      return true
    }
  }
  false
}

///|
fn first_quoted_string(view : StringView) -> String? {
  lexmatch view {
    (re"\"[^\"]*\"" as quoted, before=_, after=_) =>
      Some(quoted[1:quoted.length() - 1].to_owned())
    _ => None
  }
}

///|
fn parse_mbti_header(source : String) -> (String?, Array[String]) {
  let imports : Array[String] = []
  let mut pkg_name : String? = None
  let mut in_import_block = false
  for raw_line in source.split("\n") {
    let line = raw_line.trim()
    if in_import_block {
      match line {
        ['}', ..] => in_import_block = false
        _ => if first_quoted_string(line) is Some(imp) { imports.push(imp) }
      }
    } else {
      match line {
        [.. "package ", .. rest] =>
          if first_quoted_string(rest) is Some(name) {
            pkg_name = Some(name)
          }
        [.. "import {", ..] => in_import_block = true
        _ => ()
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
fn is_internal_package(pkg : String, internal_root : String) -> Bool {
  pkg == internal_root || pkg.has_prefix("\{internal_root}/")
}

///|
fn in_module_source_dir(rel_dir : String, source_dir : String?) -> Bool {
  match source_dir {
    None => true
    Some(src) => rel_dir == src || rel_dir.has_prefix("\{src}/")
  }
}

///|
fn discover_public_library_surfaces(
  ctx : RepoContext,
) -> Array[PublicPackageSurface] raise {
  let surfaces : Array[PublicPackageSurface] = []
  for manifest in ctx.manifests {
    guard in_module_source_dir(manifest.rel_dir, ctx.source_dir) else {
      continue
    }
    guard !is_internal_package(manifest.logical_rel, "internal") else {
      continue
    }
    guard !is_executable_manifest(manifest.source) else { continue }
    let pkg = full_package_name(ctx.mod_name, manifest.logical_rel)
    let mbti_rel = mbti_path_for_dir(manifest.rel_dir)
    let mbti_full = @path_utils.join_path(ctx.root, mbti_rel)
    let mbti = if !@fs.path_exists(mbti_full) || !@fs.is_file(mbti_full) {
      MbtiSurface::Missing
    } else {
      let (parsed_pkg, imports) = parse_mbti_header(
        @fs.read_file_to_string(mbti_full),
      )
      match parsed_pkg {
        None => MbtiSurface::InvalidHeader("missing package declaration")
        Some(declared) if declared != pkg =>
          MbtiSurface::InvalidHeader(
            "declared package \"\{declared}\" does not match expected \"\{pkg}\"",
          )
        Some(_) => MbtiSurface::Present(imports)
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
  internal_root : String,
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
  let expected_set = Set::from_array(expected_public_pkgs)
  let discovered_set = Set::from_array(surfaces.map(s => s.pkg))
  let unexpected_pkgs : Array[String] = []
  let missing_mbti : Array[String] = []
  let invalid_mbti : Array[String] = []
  let leaked_imports : Array[String] = []
  for surface in surfaces {
    if !expected_set.contains(surface.pkg) {
      unexpected_pkgs.push("\{surface.pkg} (\{surface.mbti_path})")
    }
    match surface.mbti {
      Missing =>
        missing_mbti.push("\{surface.pkg} (expected \{surface.mbti_path})")
      InvalidHeader(reason) =>
        invalid_mbti.push("\{surface.pkg} (\{surface.mbti_path}): \{reason}")
      Present(imports) =>
        for imp in imports {
          if is_internal_package(imp, internal_root) {
            leaked_imports.push(
              "\{surface.pkg} (\{surface.mbti_path}) imports \{imp}",
            )
          }
        }
    }
  }
  let missing_pkgs : Array[String] = []
  for expected in expected_public_pkgs {
    if !discovered_set.contains(expected) {
      missing_pkgs.push(expected)
    }
  }
  let sections = [
    ("unexpected public library packages:", unexpected_pkgs),
    ("missing expected public library packages:", missing_pkgs),
    ("public packages missing pkg.generated.mbti:", missing_mbti),
    ("public .mbti header mismatches:", invalid_mbti),
    ("public .mbti files leaking internal packages:", leaked_imports),
  ]
  if sections.any(section => section.1.length() > 0) {
    stderr_lines.push("public surface contract failed:")
    for section in sections {
      let (heading, items) = section
      if items.length() > 0 {
        stderr_lines.push("")
        stderr_lines.push(heading)
        for item in items {
          stderr_lines.push("- \{item}")
        }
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
  ctx : RepoContext,
  list_surfaces~ : Bool,
) -> (Array[String], Array[String], Int32) raise {
  let expected_public_pkgs = ctx.rules.public_packages.map(rel => {
    full_package_name(ctx.mod_name, rel)
  })
  expected_public_pkgs.sort()
  let surfaces = discover_public_library_surfaces(ctx)
  render_public_surface_report(
    surfaces,
    expected_public_pkgs,
    "\{ctx.mod_name}/internal",
    list_surfaces~,
  )
}
