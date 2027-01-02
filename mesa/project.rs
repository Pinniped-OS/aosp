// Steller's Mesa, as an external project for ninja-to-soong.
//
// Translates a Mesa configured by gen-ninja.sh into an Android.bp, in
// external/mesa3d-steller. The architecture comes from STELLER_ARCH (aarch64
// or x86_64) and the drivers from drivers.sh, so the result is for one
// architecture: generate again before building the other. See README.md.
//
// Derived from ninja-to-soong's src/project/mesa3d_rpi.rs.
// Copyright 2025 ninja-to-soong authors
// Copyright 2025 KonstaKANG
// SPDX-License-Identifier: Apache-2.0

extern crate ninja_to_soong;
use ninja_to_soong::context::*;
use ninja_to_soong::ninja_parser::*;
use ninja_to_soong::ninja_target::*;
use ninja_to_soong::project::*;
use ninja_to_soong::soong_module::*;
use ninja_to_soong::soong_package::*;
use ninja_to_soong::utils::*;
use ninja_to_soong::ninja_target::common::LibraryKind;

#[no_mangle]
pub fn get_project() -> Box<dyn Project> {
    Box::new(Mesa3DSteller::default())
}

#[derive(Default)]
pub struct Mesa3DSteller {
    src_path: PathBuf,
}

const DEFAULTS: &str = "mesa3d-steller-defaults";
const RAW_DEFAULTS: &str = "mesa3d-steller-raw-defaults";
const MESON_GENERATED: &str = "meson_generated";

// Each Vulkan driver Mesa may have built, and the name Android loads it by:
// ro.hardware.vulkan=<name> finds vulkan.<name>.so. The module is
// mesa3d-steller_vulkan_<name>.
const VULKAN_DRIVERS: [(&str, &str); 6] = [
    ("src/amd/vulkan/libvulkan_radeon.so", "radeon"),
    ("src/broadcom/vulkan/libvulkan_broadcom.so", "broadcom"),
    ("src/freedreno/vulkan/libvulkan_freedreno.so", "freedreno"),
    ("src/intel/vulkan/libvulkan_intel.so", "intel"),
    ("src/panfrost/vulkan/libvulkan_panfrost.so", "panfrost"),
    ("src/virtio/vulkan/libvulkan_virtio.so", "virtio"),
];

fn arch() -> Result<String, String> {
    match std::env::var("STELLER_ARCH") {
        Ok(arch) if arch == "aarch64" || arch == "x86_64" => Ok(arch),
        _ => error!("STELLER_ARCH must be aarch64 or x86_64"),
    }
}

fn is_vulkan(target: &Path) -> bool {
    let path = path_to_string(target);
    path.contains("/vulkan/") || file_name(target).starts_with("libvulkan_")
}

impl Mesa3DSteller {
    // Generated sources carry #line directives naming the build directory.
    fn clean_gen_deps(
        &self,
        gen_deps: &Vec<PathBuf>,
        build_path: &Path,
        ctx: &Context,
    ) -> Result<(), String> {
        if !ctx.copy_to_aosp {
            return Ok(());
        }
        for gen_dep in gen_deps {
            let file_path = build_path.join(gen_dep);
            let Some(extension) = file_path.extension().and_then(|ext| ext.to_str()) else {
                continue;
            };
            if !["c", "cpp", "h"].contains(&extension) {
                continue;
            }
            write_file(
                &file_path,
                &read_file(&file_path)?
                    .lines()
                    .into_iter()
                    .filter(|line| !line.starts_with("#line"))
                    .chain(std::iter::once(""))
                    .collect::<Vec<&str>>()
                    .join("\n"),
            )?;
        }
        Ok(())
    }
    fn get_subprojects_path(&self) -> String {
        path_to_string(&self.src_path.join("subprojects"))
    }
}

impl Project for Mesa3DSteller {
    fn get_name(&self) -> &'static str {
        "mesa3d-steller"
    }
    fn get_android_path(&self) -> Result<PathBuf, String> {
        Ok(Path::new("external").join(self.get_name()))
    }
    fn generate_package(
        &mut self,
        ctx: &Context,
        _projects_map: &ProjectsMap,
    ) -> Result<String, String> {
        let arch = arch()?;
        self.src_path = ctx.get_android_path(self)?;
        let build_path = ctx.get_temp_path(Path::new(self.get_name()))?;
        let ndk_path = get_ndk_path(ctx)?;

        if !(ctx.skip_gen_ninja && build_path.exists()) {
            let script = ctx
                .get_external_project_path()?
                .parent()
                .unwrap()
                .join("gen-ninja.sh");
            execute_cmd!(
                "bash",
                [
                    &path_to_string(&script),
                    &path_to_string(&self.src_path),
                    &path_to_string(&build_path),
                    &path_to_string(&ndk_path),
                    &arch
                ]
            )?;
        }

        let mut targets = vec![
            target!("src/gbm/backends/dri/dri_gbm.so", "dri_gbm"),
            target!("src/egl/libEGL_mesa.so", "libEGL_mesa"),
            target!(
                "src/mesa/glapi/es1api/libGLESv1_CM_mesa.so",
                "libGLESv1_CM_mesa"
            ),
            target!("src/mesa/glapi/es2api/libGLESv2_mesa.so", "libGLESv2_mesa"),
            target!(
                "src/gallium/targets/dri/libgallium_dri.so",
                "libgallium_dri"
            ),
            target!("src/gbm/libgbm_mesa.so", "libgbm_mesa"),
        ];
        // Only the Vulkan drivers this configuration built.
        let build_ninja = read_file(&build_path.join("build.ninja"))?;
        for (library, name) in VULKAN_DRIVERS {
            if build_ninja.contains(&format!("build {library}:")) {
                targets.push(target!(
                    library,
                    format!("mesa3d-steller_vulkan_{name}"),
                    format!("vulkan.{name}")
                ));
            }
        }

        let mut package = SoongPackage::new(
            &["//visibility:public"],
            "mesa3d_steller_licenses",
            &[
                "SPDX-license-identifier-MIT",
                "SPDX-license-identifier-Apache-2.0",
                "SPDX-license-identifier-GPL-1.0-or-later",
                "SPDX-license-identifier-GPL-2.0-only",
            ],
            &[
                "licenses/MIT",
                "licenses/Apache-2.0",
                "licenses/GPL-1.0-or-later",
                "licenses/GPL-2.0-only",
            ],
        )
        .generate(
            NinjaTargetsToGenMap::from(&targets),
            parse_build_ninja::<MesonNinjaTarget>(&build_path)?,
            &self.src_path,
            &ndk_path,
            &build_path,
            Some(MESON_GENERATED),
            self,
            ctx,
        )?;

        let gen_deps = package
            .get_dep_gen_assets()
            .into_iter()
            .filter(|include| !include.starts_with("subprojects"))
            .collect();

        // Building all of it with the NDK creates the generated sources, and
        // shows that this configuration compiles for Android at all.
        ninja_to_soong::project::common::ninja_build(&build_path, &Vec::new(), ctx)?;

        // Subprojects bring Android.bp files of their own, which Soong would
        // read.
        if !ctx.skip_gen_ninja {
            execute_cmd!(
                "git",
                [
                    "-C",
                    &path_to_string(&self.src_path),
                    "clean",
                    "-xffd",
                    "subprojects/*"
                ]
            )?;
        }

        package.filter_gen_deps(MESON_GENERATED, &gen_deps)?;
        self.clean_gen_deps(&gen_deps, &build_path, ctx)?;
        ninja_to_soong::project::common::copy_gen_deps(gen_deps, MESON_GENERATED, &build_path, ctx, self)?;

        // The Raspberry Pi project moves the flags every library shares into
        // the defaults. With this many drivers no flag is shared by all, so
        // each module keeps its own.
        let default_module = SoongModule::new("cc_defaults")
            .add_prop("name", SoongProp::Str(String::from(DEFAULTS)))
            .add_prop(
                "defaults",
                SoongProp::VecStr(vec![String::from(RAW_DEFAULTS)]),
            );

        // No Soong namespace: minigbm's APEX takes dri_gbm and libgbm_mesa
        // from here by name. The modules are for the one architecture this
        // was generated for, and disabled for any other.
        let soong_arch = if arch == "aarch64" { "arm64" } else { "x86_64" };
        package
            .add_module(default_module)
            .add_raw_suffix(&format!(
                r#"
cc_defaults {{
    name: "{RAW_DEFAULTS}",
    vendor: true,
    enabled: false,
    arch: {{
        {soong_arch}: {{
            enabled: true,
        }},
    }},
    // Mesa's own build doesn't make warnings errors; Soong's default does,
    // and clang finds some in AMD's address library and in virgl.
    cflags: ["-Wno-error"],
    header_libs: [
        "hwvulkan_headers",
        "libdrm_headers",
        "libnativebase_headers",
    ],
    // For their headers, wherever a source includes them: which libraries
    // do is decided by rule in project.rs, and a rule can miss one.
    shared_libs: [
        "libcutils",
        "libexpat",
        "liblog",
        "libnativewindow",
        "libsync",
        "libz",
    ],
    product_variables: {{
        platform_sdk_version: {{
            cflags: ["-DANDROID_API_LEVEL=%d"],
        }},
    }},
}}
"#
            ))
            .print(ctx)
    }
    fn extend_module(&self, target: &Path, module: SoongModule) -> Result<SoongModule, String> {
        let name = file_name(target);
        let mut module = module;
        if ["libEGL_mesa.so", "libGLESv1_CM_mesa.so", "libGLESv2_mesa.so"]
            .contains(&name.as_str())
        {
            module = module.add_prop("relative_install_path", SoongProp::Str(String::from("egl")));
        }
        if name.starts_with("libvulkan_") && name.ends_with(".so") {
            module = module.add_prop("relative_install_path", SoongProp::Str(String::from("hw")));
        }
        if name == "libgbm_mesa.so" {
            module = module.add_prop(
                "export_include_dirs",
                SoongProp::VecStr(vec![String::from("src/gbm/main")]),
            );
        }

        let mut cflags = vec![
            "-Wno-asm-operand-widths",
            "-Wno-constant-conversion",
            "-Wno-enum-conversion",
            "-Wno-initializer-overrides",
            "-Wno-macro-redefined",
            "-Wno-missing-prototypes",
            "-Wno-non-virtual-dtor",
            "-Wno-pointer-arith",
        ];
        if name == "libnir.a" {
            cflags.push("-Wno-bool-conversion");
        }
        if is_vulkan(target) {
            cflags.push("-Wno-unreachable-code-loop-increment");
        }
        if name == "lib_mesa_u_gralloc.a" {
            cflags.push("-DUSE_IMAPPER4_METADATA_API");
        }

        // What Mesa takes from Android's own libraries. The Raspberry Pi
        // project lists these per library; here they follow from what kind
        // of library it is. Not checked by a Soong build yet.
        let mut shared_libs = Vec::new();
        if is_vulkan(target) {
            shared_libs.extend(["libcutils", "libnativewindow", "libsync"]);
        }
        if name == "libdri.a" || name == "libgallium.a" {
            shared_libs.push("libsync");
        }
        if name == "libmesa_util.a" {
            shared_libs.extend(["liblog", "libz"]);
        }
        if name.ends_with("_cle.a") || name == "libxmlconfig.a" {
            shared_libs.push("libexpat");
        }
        if name == "libEGL_mesa.so"
            || name == "lib_mesa_u_gralloc.a"
            || (name.starts_with("libvulkan_") && name.ends_with(".so"))
        {
            shared_libs.push("libui");
        }

        // AMD's code includes libdrm's amdgpu.h wherever it talks to the
        // kernel, not only in what links libdrm_amdgpu; the directory is
        // named too, as Android's libdrm_amdgpu may not export it.
        let mut include_dirs = Vec::new();
        let target_path = path_to_string(target);
        if target_path.contains("/amd/") || target_path.contains("radeon") {
            shared_libs.push("libdrm_amdgpu");
            include_dirs.push("external/libdrm/amdgpu");
        }

        let mut srcs = Vec::new();
        if name == "lib_mesa_u_gralloc.a" {
            srcs.push("src/util/u_gralloc/u_gralloc_imapper5_api.cpp");
        }

        module
            .add_prop("defaults", SoongProp::VecStr(vec![String::from(DEFAULTS)]))
            .extend_prop("cflags", cflags)?
            .extend_prop("shared_libs", shared_libs)?
            .extend_prop("include_dirs", include_dirs)?
            .extend_prop("srcs", srcs)
    }
    fn map_lib(&self, library: &Path, kind: LibraryKind) -> Option<(PathBuf, LibraryKind)> {
        if library.starts_with("src/android_stub") || !library.starts_with("src") {
            Some((PathBuf::from(file_stem(library)), kind))
        } else {
            None
        }
    }
    fn filter_cflag(&self, cflag: &str) -> bool {
        !cflag.starts_with("'") && cflag != "-fno-rtti"
    }
    fn filter_define(&self, define: &str) -> bool {
        !define.starts_with("ANDROID_API_LEVEL")
    }
    fn filter_gen_header(&self, _header: &Path) -> bool {
        false
    }
    fn filter_gen_source(&self, _source: &Path) -> bool {
        false
    }
    fn filter_include(&self, include: &Path) -> bool {
        !include.ends_with("android_stub")
            && !path_to_string(include).contains(&self.get_subprojects_path())
    }
    fn filter_link_flag(&self, flag: &str) -> bool {
        flag == "-Wl,--build-id=sha1" || flag == "-Wl,-Bsymbolic"
    }
    fn filter_target(&self, target: &Path) -> bool {
        let file_name = file_name(target);
        !file_name.ends_with(".o")
            && !file_name.ends_with(".def")
            && !file_name.contains("libdrm")
            && !file_name.contains("libexpat")
            && !target.starts_with("src/android_stub")
    }
}
