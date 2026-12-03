#!/usr/bin/env python3
"""Generate SoftEtherAdmin.xcodeproj from the current source tree."""
from __future__ import annotations

import hashlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent
PROJ = ROOT / "SoftEtherAdmin.xcodeproj"
APP_DIR = ROOT / "SoftEtherAdmin"
TEST_DIR = ROOT / "Tests"


def uid(name: str) -> str:
    return hashlib.md5(name.encode("utf-8")).hexdigest()[:24].upper()


def rel(path: Path) -> str:
    return path.relative_to(ROOT).as_posix()


def collect(folder: Path, suffix: str) -> list[Path]:
    return sorted(p for p in folder.rglob("*") if p.suffix == suffix and p.is_file())


def main() -> None:
    swift_app = collect(APP_DIR, ".swift")
    swift_tests = collect(TEST_DIR, ".swift")
    assets = APP_DIR / "Assets.xcassets"
    info = APP_DIR / "Info.plist"

    project_id = uid("project")
    app_target = uid("target.app")
    test_target = uid("target.tests")
    app_config_list = uid("list.app")
    test_config_list = uid("list.tests")
    project_config_list = uid("list.project")
    app_debug = uid("cfg.app.debug")
    app_release = uid("cfg.app.release")
    test_debug = uid("cfg.test.debug")
    test_release = uid("cfg.test.release")
    project_debug = uid("cfg.project.debug")
    project_release = uid("cfg.project.release")
    sources_phase = uid("phase.app.sources")
    resources_phase = uid("phase.app.resources")
    frameworks_phase = uid("phase.app.frameworks")
    test_sources_phase = uid("phase.test.sources")
    test_frameworks_phase = uid("phase.test.frameworks")
    main_group = uid("group.main")
    app_group = uid("group.app")
    test_group = uid("group.tests")
    products_group = uid("group.products")
    app_product = uid("product.app")
    test_product = uid("product.tests")
    assets_ref = uid("ref.assets")
    info_ref = uid("ref.info")
    assets_build = uid("build.assets")
    security_ref = uid("ref.security")
    security_build = uid("build.security")
    network_ref = uid("ref.network")
    network_build = uid("build.network")
    container_proxy = uid("proxy.tests")
    target_dep = uid("dep.tests")

    file_refs: dict[Path, str] = {}
    build_files: dict[Path, str] = {}
    for path in swift_app + swift_tests:
        file_refs[path] = uid(f"ref:{rel(path)}")
        build_files[path] = uid(f"build:{rel(path)}")

    def fileref_entries() -> str:
        lines = []
        for path in swift_app + swift_tests:
            lines.append(
                f"\t\t{file_refs[path]} /* {path.name} */ = "
                f"{{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {path.name}; sourceTree = \"<group>\"; }};"
            )
        lines.append(
            f"\t\t{assets_ref} /* Assets.xcassets */ = "
            "{isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = Assets.xcassets; sourceTree = \"<group>\"; };"
        )
        lines.append(
            f"\t\t{info_ref} /* Info.plist */ = "
            "{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = \"<group>\"; };"
        )
        lines.append(
            f"\t\t{app_product} /* SoftEtherAdmin.app */ = "
            "{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = SoftEtherAdmin.app; sourceTree = BUILT_PRODUCTS_DIR; };"
        )
        lines.append(
            f"\t\t{test_product} /* SoftEtherAdminTests.xctest */ = "
            "{isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = SoftEtherAdminTests.xctest; sourceTree = BUILT_PRODUCTS_DIR; };"
        )
        lines.append(
            f"\t\t{security_ref} /* Security.framework */ = "
            "{isa = PBXFileReference; lastKnownFileType = wrapper.framework; name = Security.framework; path = System/Library/Frameworks/Security.framework; sourceTree = SDKROOT; };"
        )
        lines.append(
            f"\t\t{network_ref} /* Network.framework */ = "
            "{isa = PBXFileReference; lastKnownFileType = wrapper.framework; name = Network.framework; path = System/Library/Frameworks/Network.framework; sourceTree = SDKROOT; };"
        )
        return "\n".join(lines)

    def buildfile_entries() -> str:
        lines = []
        for path in swift_app + swift_tests:
            lines.append(
                f"\t\t{build_files[path]} /* {path.name} in Sources */ = "
                f"{{isa = PBXBuildFile; fileRef = {file_refs[path]} /* {path.name} */; }};"
            )
        lines.append(
            f"\t\t{assets_build} /* Assets.xcassets in Resources */ = "
            f"{{isa = PBXBuildFile; fileRef = {assets_ref} /* Assets.xcassets */; }};"
        )
        lines.append(
            f"\t\t{security_build} /* Security.framework in Frameworks */ = "
            f"{{isa = PBXBuildFile; fileRef = {security_ref} /* Security.framework */; }};"
        )
        lines.append(
            f"\t\t{network_build} /* Network.framework in Frameworks */ = "
            f"{{isa = PBXBuildFile; fileRef = {network_ref} /* Network.framework */; }};"
        )
        return "\n".join(lines)

    # Nested groups by parent folder under SoftEtherAdmin
    nested: dict[str, list[Path]] = {}
    root_files: list[Path] = []
    for path in swift_app:
        rel_parent = path.parent.relative_to(APP_DIR).as_posix()
        if rel_parent == ".":
            root_files.append(path)
        else:
            nested.setdefault(rel_parent, []).append(path)

    nested_group_ids = {name: uid(f"group.app.{name}") for name in nested}

    nested_group_blocks = []
    for name, paths in sorted(nested.items()):
        children = "\n".join(f"\t\t\t\t{file_refs[p]} /* {p.name} */," for p in paths)
        nested_group_blocks.append(
            f"\t\t{nested_group_ids[name]} /* {name} */ = {{\n"
            f"\t\t\tisa = PBXGroup;\n"
            f"\t\t\tchildren = (\n{children}\n\t\t\t);\n"
            f"\t\t\tpath = {name};\n"
            f"\t\t\tsourceTree = \"<group>\";\n"
            f"\t\t}};"
        )

    app_children = []
    for name in sorted(nested):
        app_children.append(f"\t\t\t\t{nested_group_ids[name]} /* {name} */,")
    for path in root_files:
        app_children.append(f"\t\t\t\t{file_refs[path]} /* {path.name} */,")
    app_children.append(f"\t\t\t\t{assets_ref} /* Assets.xcassets */,")
    app_children.append(f"\t\t\t\t{info_ref} /* Info.plist */,")

    test_children = "\n".join(
        f"\t\t\t\t{file_refs[p]} /* {p.name} */," for p in swift_tests
    )
    app_source_children = "\n".join(
        f"\t\t\t\t{build_files[p]} /* {p.name} in Sources */," for p in swift_app
    )
    test_source_children = "\n".join(
        f"\t\t\t\t{build_files[p]} /* {p.name} in Sources */," for p in swift_tests
    )

    pbx = f"""// !$*UTF8*$!
{{
	archiveVersion = 1;
	classes = {{
	}};
	objectVersion = 56;
	objects = {{

/* Begin PBXBuildFile section */
{buildfile_entries()}
/* End PBXBuildFile section */

/* Begin PBXContainerItemProxy section */
		{container_proxy} /* PBXContainerItemProxy */ = {{
			isa = PBXContainerItemProxy;
			containerPortal = {project_id} /* Project object */;
			proxyType = 1;
			remoteGlobalIDString = {app_target};
			remoteInfo = SoftEtherAdmin;
		}};
/* End PBXContainerItemProxy section */

/* Begin PBXFileReference section */
{fileref_entries()}
/* End PBXFileReference section */

/* Begin PBXFrameworksBuildPhase section */
		{frameworks_phase} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
				{security_build} /* Security.framework in Frameworks */,
				{network_build} /* Network.framework in Frameworks */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{test_frameworks_phase} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
		{main_group} = {{
			isa = PBXGroup;
			children = (
				{app_group} /* SoftEtherAdmin */,
				{test_group} /* Tests */,
				{products_group} /* Products */,
				{security_ref} /* Security.framework */,
				{network_ref} /* Network.framework */,
			);
			sourceTree = "<group>";
		}};
		{app_group} /* SoftEtherAdmin */ = {{
			isa = PBXGroup;
			children = (
{chr(10).join(app_children)}
			);
			path = SoftEtherAdmin;
			sourceTree = "<group>";
		}};
{chr(10).join(nested_group_blocks)}
		{test_group} /* Tests */ = {{
			isa = PBXGroup;
			children = (
{test_children}
			);
			path = Tests;
			sourceTree = "<group>";
		}};
		{products_group} /* Products */ = {{
			isa = PBXGroup;
			children = (
				{app_product} /* SoftEtherAdmin.app */,
				{test_product} /* SoftEtherAdminTests.xctest */,
			);
			name = Products;
			sourceTree = "<group>";
		}};
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
		{app_target} /* SoftEtherAdmin */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {app_config_list} /* Build configuration list for PBXNativeTarget "SoftEtherAdmin" */;
			buildPhases = (
				{sources_phase} /* Sources */,
				{frameworks_phase} /* Frameworks */,
				{resources_phase} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
			);
			name = SoftEtherAdmin;
			productName = SoftEtherAdmin;
			productReference = {app_product} /* SoftEtherAdmin.app */;
			productType = "com.apple.product-type.application";
		}};
		{test_target} /* SoftEtherAdminTests */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {test_config_list} /* Build configuration list for PBXNativeTarget "SoftEtherAdminTests" */;
			buildPhases = (
				{test_sources_phase} /* Sources */,
				{test_frameworks_phase} /* Frameworks */,
			);
			buildRules = (
			);
			dependencies = (
				{target_dep} /* PBXTargetDependency */,
			);
			name = SoftEtherAdminTests;
			productName = SoftEtherAdminTests;
			productReference = {test_product} /* SoftEtherAdminTests.xctest */;
			productType = "com.apple.product-type.bundle.unit-test";
		}};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
		{project_id} /* Project object */ = {{
			isa = PBXProject;
			attributes = {{
				BuildIndependentTargetsInParallel = 1;
				LastSwiftUpdateCheck = 1500;
				LastUpgradeCheck = 1500;
				TargetAttributes = {{
					{app_target} = {{
						CreatedOnToolsVersion = 15.0;
					}};
					{test_target} = {{
						CreatedOnToolsVersion = 15.0;
						TestTargetID = {app_target};
					}};
				}};
			}};
			buildConfigurationList = {project_config_list} /* Build configuration list for PBXProject "SoftEtherAdmin" */;
			compatibilityVersion = "Xcode 14.0";
			developmentRegion = "zh-Hans";
			hasScannedForEncodings = 0;
			knownRegions = (
				en,
				Base,
				"zh-Hans",
			);
			mainGroup = {main_group};
			productRefGroup = {products_group} /* Products */;
			projectDirPath = "";
			projectRoot = "";
			targets = (
				{app_target} /* SoftEtherAdmin */,
				{test_target} /* SoftEtherAdminTests */,
			);
		}};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
		{resources_phase} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
				{assets_build} /* Assets.xcassets in Resources */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
		{sources_phase} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{app_source_children}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{test_sources_phase} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{test_source_children}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXSourcesBuildPhase section */

/* Begin PBXTargetDependency section */
		{target_dep} /* PBXTargetDependency */ = {{
			isa = PBXTargetDependency;
			target = {app_target} /* SoftEtherAdmin */;
			targetProxy = {container_proxy} /* PBXContainerItemProxy */;
		}};
/* End PBXTargetDependency section */

/* Begin XCBuildConfiguration section */
		{project_debug} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				COPY_PHASE_STRIP = NO;
				DEBUG_INFORMATION_FORMAT = dwarf;
				ENABLE_TESTABILITY = YES;
				GCC_DYNAMIC_NO_PIC = NO;
				GCC_OPTIMIZATION_LEVEL = 0;
				IPHONEOS_DEPLOYMENT_TARGET = 16.0;
				MTL_ENABLE_DEBUG_INFO = INCLUDE_SOURCE;
				ONLY_ACTIVE_ARCH = YES;
				SDKROOT = iphoneos;
				SWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;
				SWIFT_OPTIMIZATION_LEVEL = "-Onone";
				SWIFT_VERSION = 5.0;
			}};
			name = Debug;
		}};
		{project_release} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				COPY_PHASE_STRIP = NO;
				DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";
				IPHONEOS_DEPLOYMENT_TARGET = 16.0;
				MTL_ENABLE_DEBUG_INFO = NO;
				SDKROOT = iphoneos;
				SWIFT_COMPILATION_MODE = wholemodule;
				SWIFT_OPTIMIZATION_LEVEL = "-O";
				SWIFT_VERSION = 5.0;
				VALIDATE_PRODUCT = YES;
			}};
			name = Release;
		}};
		{app_debug} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				DEVELOPMENT_TEAM = "";
				GENERATE_INFOPLIST_FILE = NO;
				INFOPLIST_FILE = SoftEtherAdmin/Info.plist;
				INFOPLIST_KEY_CFBundleDisplayName = "SE 管理";
				INFOPLIST_KEY_LSApplicationCategoryType = "public.app-category.utilities";
				IPHONEOS_DEPLOYMENT_TARGET = 16.0;
				LD_RUNPATH_SEARCH_PATHS = "$(inherited) @executable_path/Frameworks";
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = app.softether.admin;
				PRODUCT_NAME = SoftEtherAdmin;
				SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
				SUPPORTS_MACCATALYST = NO;
				SWIFT_EMIT_LOC_STRINGS = YES;
				SWIFT_VERSION = 5.0;
				TARGETED_DEVICE_FAMILY = "1,2";
			}};
			name = Debug;
		}};
		{app_release} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				DEVELOPMENT_TEAM = "";
				GENERATE_INFOPLIST_FILE = NO;
				INFOPLIST_FILE = SoftEtherAdmin/Info.plist;
				INFOPLIST_KEY_CFBundleDisplayName = "SE 管理";
				INFOPLIST_KEY_LSApplicationCategoryType = "public.app-category.utilities";
				IPHONEOS_DEPLOYMENT_TARGET = 16.0;
				LD_RUNPATH_SEARCH_PATHS = "$(inherited) @executable_path/Frameworks";
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = app.softether.admin;
				PRODUCT_NAME = SoftEtherAdmin;
				SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
				SUPPORTS_MACCATALYST = NO;
				SWIFT_EMIT_LOC_STRINGS = YES;
				SWIFT_VERSION = 5.0;
				TARGETED_DEVICE_FAMILY = "1,2";
			}};
			name = Release;
		}};
		{test_debug} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				BUNDLE_LOADER = "$(TEST_HOST)";
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = YES;
				IPHONEOS_DEPLOYMENT_TARGET = 16.0;
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = app.softether.admin.tests;
				PRODUCT_NAME = SoftEtherAdminTests;
				SWIFT_VERSION = 5.0;
				TARGETED_DEVICE_FAMILY = "1,2";
				TEST_HOST = "$(BUILT_PRODUCTS_DIR)/SoftEtherAdmin.app/SoftEtherAdmin";
			}};
			name = Debug;
		}};
		{test_release} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				BUNDLE_LOADER = "$(TEST_HOST)";
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = YES;
				IPHONEOS_DEPLOYMENT_TARGET = 16.0;
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = app.softether.admin.tests;
				PRODUCT_NAME = SoftEtherAdminTests;
				SWIFT_VERSION = 5.0;
				TARGETED_DEVICE_FAMILY = "1,2";
				TEST_HOST = "$(BUILT_PRODUCTS_DIR)/SoftEtherAdmin.app/SoftEtherAdmin";
			}};
			name = Release;
		}};
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
		{project_config_list} /* Build configuration list for PBXProject "SoftEtherAdmin" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{project_debug} /* Debug */,
				{project_release} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{app_config_list} /* Build configuration list for PBXNativeTarget "SoftEtherAdmin" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{app_debug} /* Debug */,
				{app_release} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{test_config_list} /* Build configuration list for PBXNativeTarget "SoftEtherAdminTests" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{test_debug} /* Debug */,
				{test_release} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
/* End XCConfigurationList section */
	}};
	rootObject = {project_id} /* Project object */;
}}
"""
    PROJ.mkdir(exist_ok=True)
    (PROJ / "project.pbxproj").write_text(pbx, encoding="utf-8")
    scheme_dir = PROJ / "xcshareddata" / "xcschemes"
    scheme_dir.mkdir(parents=True, exist_ok=True)
    scheme = f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "1500"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{app_target}"
               BuildableName = "SoftEtherAdmin.app"
               BlueprintName = "SoftEtherAdmin"
               ReferencedContainer = "container:SoftEtherAdmin.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES"
      shouldAutocreateTestPlan = "YES">
      <Testables>
         <TestableReference
            skipped = "NO"
            parallelizable = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{test_target}"
               BuildableName = "SoftEtherAdminTests.xctest"
               BlueprintName = "SoftEtherAdminTests"
               ReferencedContainer = "container:SoftEtherAdmin.xcodeproj">
            </BuildableReference>
         </TestableReference>
      </Testables>
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{app_target}"
            BuildableName = "SoftEtherAdmin.app"
            BlueprintName = "SoftEtherAdmin"
            ReferencedContainer = "container:SoftEtherAdmin.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{app_target}"
            BuildableName = "SoftEtherAdmin.app"
            BlueprintName = "SoftEtherAdmin"
            ReferencedContainer = "container:SoftEtherAdmin.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""
    (scheme_dir / "SoftEtherAdmin.xcscheme").write_text(scheme, encoding="utf-8")
    print(f"Wrote {PROJ}")
    print(f"App Swift files: {len(swift_app)}")
    print(f"Test Swift files: {len(swift_tests)}")


if __name__ == "__main__":
    main()
