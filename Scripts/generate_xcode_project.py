#!/usr/bin/env python3
"""
MathPath Xcode project generator.

Generates a deterministic MathPath.xcodeproj that includes:
- The main MathPath iOS app target
- The MathPathTests unit-test target
- The MathPathUITests UI-test target

Run this script from the repository root (e.g. python3 Scripts/generate_xcode_project.py)
after adding, removing, or renaming Swift files. It is the source of truth for the
project file and shared scheme.
"""

import hashlib
import os
import sys
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Dict, List, Tuple


# --------------------------------------------------------------------------- #
#  UUID helper
# --------------------------------------------------------------------------- #
def make_uuid(*parts: str) -> str:
    """Return a deterministic 24-character uppercase hex UUID for `parts`."""
    joined = "|".join(parts)
    return hashlib.md5(joined.encode("utf-8")).hexdigest()[:24].upper()


# --------------------------------------------------------------------------- #
#  File discovery
# --------------------------------------------------------------------------- #
TARGETS = {
    "MathPath": {
        "dir": "MathPath",
        "product_type": "com.apple.product-type.application",
        "product_ext": "app",
        "testable": False,
    },
    "MathPathTests": {
        "dir": "MathPathTests",
        "product_type": "com.apple.product-type.bundle.unit-test",
        "product_ext": "xctest",
        "testable": True,
    },
    "MathPathUITests": {
        "dir": "MathPathUITests",
        "product_type": "com.apple.product-type.bundle.ui-testing",
        "product_ext": "xctest",
        "testable": True,
    },
}


def discover_files(target_dir: str) -> List[Tuple[str, str, str]]:
    """
    Return a sorted list of (rel_path, group_path, file_name) for all .swift files
    under `target_dir`.  rel_path is relative to the repo root.
    """
    files: List[Tuple[str, str, str]] = []
    base = Path(target_dir)
    if not base.exists():
        return files
    for path in sorted(base.rglob("*.swift")):
        rel = path.as_posix()
        group = path.parent.as_posix()
        files.append((rel, group, path.name))
    return files


def discover_resources(target_dir: str) -> List[Tuple[str, str, str, str]]:
    """
    Return resources for the app target as (rel_path, group_path, file_name, type).
    Type is one of: json, asset_catalog, javascript.
    """
    resources: List[Tuple[str, str, str, str]] = []
    base = Path(target_dir)
    if not base.exists():
        return resources

    # Asset catalog
    catalog = base / "Assets.xcassets"
    if catalog.is_dir():
        resources.append((catalog.as_posix(), target_dir, "Assets.xcassets", "asset_catalog"))

    # JSON resources (skip files inside the asset catalog; the whole catalog
    # is already registered as a single folder reference)
    for path in sorted(base.rglob("*.json")):
        rel = path.as_posix()
        if ".xcassets" in rel:
            continue
        group = path.parent.as_posix()
        resources.append((rel, group, path.name, "json"))

    # JavaScript resources (e.g. bundled MathJax). Same generation path as
    # JSON resources so the bundle resource phase copies them as-is at
    # build time. Xcode treats them as sourcecode.javascript for tooling
    # but does not parse their content.
    for path in sorted(base.rglob("*.js")):
        rel = path.as_posix()
        if ".xcassets" in rel:
            continue
        group = path.parent.as_posix()
        resources.append((rel, group, path.name, "javascript"))

    return resources


# --------------------------------------------------------------------------- #
#  Xcode project generation
# --------------------------------------------------------------------------- #
class XcodeProject:
    def __init__(self) -> None:
        self.uuids: Dict[str, str] = {}

        # Stable root UUIDs (do not change these identifiers; they are hashed to
        # produce deterministic UUIDs).
        self.project_uuid = self._uuid("project", "object")
        self.main_group_uuid = self._uuid("main", "group")
        self.products_group_uuid = self._uuid("products", "group")

        self.target_uuids: Dict[str, str] = {}
        self.target_product_uuids: Dict[str, str] = {}
        for target_name in TARGETS:
            self.target_uuids[target_name] = self._uuid("target", target_name)
            self.target_product_uuids[target_name] = self._uuid("product", target_name)

        self.build_config_list_project_uuid = self._uuid("buildConfigList", "project")
        self.build_config_debug_uuid = self._uuid("buildConfig", "Debug")
        self.build_config_release_uuid = self._uuid("buildConfig", "Release")

    def _uuid(self, *parts: str) -> str:
        return make_uuid(*parts)

    @property
    def app_debug_uuid(self) -> str:
        """XCBuildConfiguration UUID for the application's Debug configuration."""
        return self._uuid("buildConfig", "Debug", "MathPath")

    @property
    def app_release_uuid(self) -> str:
        """XCBuildConfiguration UUID for the application's Release configuration."""
        return self._uuid("buildConfig", "Release", "MathPath")

    def generate(self) -> str:
        target_files: Dict[str, List[Tuple[str, str, str]]] = {}
        for target_name, meta in TARGETS.items():
            target_files[target_name] = discover_files(meta["dir"])

        app_resources = discover_resources("MathPath")

        # Pre-compute file reference UUIDs and build-file UUIDs per target
        file_refs: Dict[str, Tuple[str, str, str]] = {}
        # file_rel -> (ref_uuid, file_type, file_name)
        for target_name, files in target_files.items():
            for rel, group, name in files:
                if rel not in file_refs:
                    file_refs[rel] = (
                        self._uuid("fileRef", rel),
                        "sourcecode.swift",
                        name,
                        group,
                    )

        resource_refs: Dict[str, Tuple[str, str, str, str]] = {}
        # rel -> (ref_uuid, last_known_type, name, group)
        for rel, group, name, rtype in app_resources:
            if rtype == "asset_catalog":
                resource_refs[rel] = (self._uuid("fileRef", rel), "folder.assetcatalog", name, group)
            elif rtype == "javascript":
                resource_refs[rel] = (self._uuid("fileRef", rel), "sourcecode.javascript", name, group)
            else:
                resource_refs[rel] = (self._uuid("fileRef", rel), "text.json", name, group)

        # Build file UUIDs per source file per target
        build_files: Dict[Tuple[str, str], str] = {}
        for target_name, files in target_files.items():
            for rel, _, _ in files:
                build_files[(target_name, rel)] = self._uuid("buildFile", target_name, rel)

        # Resource build file UUIDs
        resource_build_files: Dict[str, str] = {}
        for rel, _, _, _ in app_resources:
            resource_build_files[rel] = self._uuid("buildFile", "MathPath", rel)

        # Group UUIDs
        group_uuids: Dict[str, str] = {}
        all_groups: set = set()
        for target_name, files in target_files.items():
            for rel, group, name in files:
                all_groups.add(group)
                parent = str(Path(group).parent)
                while parent and parent != ".":
                    all_groups.add(parent)
                    parent = str(Path(parent).parent)

        # Resource groups
        for rel, group, _, _ in app_resources:
            all_groups.add(group)
            parent = str(Path(group).parent)
            while parent and parent != ".":
                all_groups.add(parent)
                parent = str(Path(parent).parent)

        for group in sorted(all_groups):
            group_uuids[group] = self._uuid("group", group)

        # ------------------------------------------------------------------- #
        # Build PBXFileReference section
        # ------------------------------------------------------------------- #
        file_ref_lines: List[str] = []
        for rel in sorted(file_refs):
            ref_uuid, ftype, name, group = file_refs[rel]
            file_ref_lines.append(
                f"\t\t{ref_uuid} /* {name} */ = {{"
                f"isa = PBXFileReference; lastKnownFileType = {ftype}; "
                f"path = \"{name}\"; sourceTree = \"<group>\"; }};"
            )

        for rel in sorted(resource_refs):
            ref_uuid, ftype, name, group = resource_refs[rel]
            file_ref_lines.append(
                f"\t\t{ref_uuid} /* {name} */ = {{"
                f"isa = PBXFileReference; lastKnownFileType = {ftype}; "
                f"path = \"{name}\"; sourceTree = \"<group>\"; }};"
            )

        # Product references
        for target_name in TARGETS:
            ext = TARGETS[target_name]["product_ext"]
            product_uuid = self.target_product_uuids[target_name]
            file_ref_lines.append(
                f"\t\t{product_uuid} /* {target_name}.{ext} */ = {{"
                f"isa = PBXFileReference; explicitFileType = wrapper.{('application' if ext == 'app' else 'bundle')}; "
                f"includeInIndex = 0; path = {target_name}.{ext}; sourceTree = BUILT_PRODUCTS_DIR; }};"
            )

        # ------------------------------------------------------------------- #
        # Build PBXBuildFile section (sources)
        # ------------------------------------------------------------------- #
        build_file_lines: List[str] = []
        for (target_name, rel), build_uuid in build_files.items():
            ref_uuid = file_refs[rel][0]
            name = file_refs[rel][2]
            build_file_lines.append(
                f"\t\t{build_uuid} /* {name} in Sources */ = {{"
                f"isa = PBXBuildFile; fileRef = {ref_uuid}; }};"
            )

        # Resource build files
        for rel in sorted(resource_build_files):
            build_uuid = resource_build_files[rel]
            ref_uuid = resource_refs[rel][0]
            name = resource_refs[rel][2]
            build_file_lines.append(
                f"\t\t{build_uuid} /* {name} in Resources */ = {{"
                f"isa = PBXBuildFile; fileRef = {ref_uuid}; }};"
            )

        # ------------------------------------------------------------------- #
        # PBXGroup section
        # ------------------------------------------------------------------- #
        group_children: Dict[str, List[str]] = {}
        for target_name, files in target_files.items():
            for rel, group, name in files:
                ref_uuid = file_refs[rel][0]
                group_children.setdefault(group, []).append(
                    f"\t\t\t\t{ref_uuid} /* {name} */,"
                )

        for rel, group, name, rtype in app_resources:
            ref_uuid = resource_refs[rel][0]
            group_children.setdefault(group, []).append(
                f"\t\t\t\t{ref_uuid} /* {name} */,"
            )

        # Add nested group children
        for group in sorted(group_uuids):
            parent = str(Path(group).parent)
            if parent in group_uuids and parent != group:
                child_uuid = group_uuids[group]
                group_children.setdefault(parent, []).append(
                    f"\t\t\t\t{child_uuid} /* {Path(group).name} */,"
                )

        group_sections: List[str] = []
        for group in sorted(group_uuids):
            gu = group_uuids[group]
            children = group_children.get(group, [])
            name = Path(group).name
            path = name
            if group == "MathPath":
                group_sections.append(
                    f"\t\t{gu} /* {name} */ = {{\n"
                    f"\t\t\tisa = PBXGroup;\n"
                    f"\t\t\tchildren = (\n{chr(10).join(children)}\n\t\t\t);\n"
                    f"\t\t\tname = {name};\n"
                    f"\t\t\tpath = {name};\n"
                    f"\t\t\tsourceTree = \"<group>\";\n"
                    f"\t\t}};"
                )
            else:
                group_sections.append(
                    f"\t\t{gu} /* {name} */ = {{\n"
                    f"\t\t\tisa = PBXGroup;\n"
                    f"\t\t\tchildren = (\n{chr(10).join(children)}\n\t\t\t);\n"
                    f"\t\t\tname = {name};\n"
                    f"\t\t\tpath = {path};\n"
                    f"\t\t\tsourceTree = \"<group>\";\n"
                    f"\t\t}};"
                )

        products_children = [
            f"\t\t\t\t{self.target_product_uuids[name]} /* {name}.{TARGETS[name]['product_ext']} */,"
            for name in TARGETS
        ]
        products_group = (
            f"\t\t{self.products_group_uuid} /* Products */ = {{\n"
            f"\t\t\tisa = PBXGroup;\n"
            f"\t\t\tchildren = (\n{chr(10).join(products_children)}\n\t\t\t);\n"
            f"\t\t\tname = Products;\n"
            f"\t\t\tsourceTree = \"<group>\";\n"
            f"\t\t}};"
        )

        main_group_children: List[str] = [
            f"\t\t\t\t{group_uuids['MathPath']} /* MathPath */,",
        ]
        # Test target groups must be direct children of the main group, otherwise
        # Xcode cannot resolve the test groups' sourceTree="<group>" against a
        # missing parent and falls back to the project root. That fails test-source
        # file resolution with: "Build input file cannot be found: '<file>.swift'
        # in target '<TestTarget>' from project '<Project>'".
        for target_name in ("MathPathTests", "MathPathUITests"):
            main_group_children.append(
                f"\t\t\t\t{group_uuids[target_name]} /* {target_name} */,"
            )
        main_group_children.append(
            f"\t\t\t\t{self.products_group_uuid} /* Products */,"
        )
        main_group = (
            f"\t\t{self.main_group_uuid} = {{\n"
            f"\t\t\tisa = PBXGroup;\n"
            f"\t\t\tchildren = (\n"
            + "\n".join(main_group_children)
            + "\n\t\t\t);\n"
            f"\t\t\tsourceTree = \"<group>\";\n"
            f"\t\t}};"
        )

        # ------------------------------------------------------------------- #
        # Build phases
        # ------------------------------------------------------------------- #
        framework_build_phase_uuid = self._uuid("buildPhase", "frameworks", "MathPath")
        resources_build_phase_uuid = self._uuid("buildPhase", "resources", "MathPath")
        app_sources_build_phase_uuid = self._uuid("buildPhase", "sources", "MathPath")

        framework_build_phase = (
            f"\t\t{framework_build_phase_uuid} /* Frameworks */ = {{\n"
            f"\t\t\tisa = PBXFrameworksBuildPhase;\n"
            f"\t\t\tbuildActionMask = 2147483647;\n"
            f"\t\t\tfiles = (\n"
            f"\t\t\t);\n"
            f"\t\t\trunOnlyForDeploymentPostprocessing = 0;\n"
            f"\t\t}};"
        )

        resource_build_refs = [
            f"\t\t\t\t{resource_build_files[rel]} /* {resource_refs[rel][2]} in Resources */,"
            for rel in sorted(resource_build_files)
        ]



        resources_build_phase = (
            f"\t\t{resources_build_phase_uuid} /* Resources */ = {{\n"
            f"\t\t\tisa = PBXResourcesBuildPhase;\n"
            f"\t\t\tbuildActionMask = 2147483647;\n"
            f"\t\t\tfiles = (\n{chr(10).join(resource_build_refs)}\n\t\t\t);\n"
            f"\t\t\trunOnlyForDeploymentPostprocessing = 0;\n"
            f"\t\t}};"
        )

        app_source_refs = [
            f"\t\t\t\t{build_files[('MathPath', rel)]} /* {file_refs[rel][2]} in Sources */,"
            for rel, _, _ in target_files["MathPath"]
        ]
        app_sources_build_phase = (
            f"\t\t{app_sources_build_phase_uuid} /* Sources */ = {{\n"
            f"\t\t\tisa = PBXSourcesBuildPhase;\n"
            f"\t\t\tbuildActionMask = 2147483647;\n"
            f"\t\t\tfiles = (\n{chr(10).join(app_source_refs)}\n\t\t\t);\n"
            f"\t\t\trunOnlyForDeploymentPostprocessing = 0;\n"
            f"\t\t}};"
        )

        # Test target build phases
        test_sources_build_phase_uuids: Dict[str, str] = {}
        test_frameworks_build_phase_uuids: Dict[str, str] = {}
        test_sources_build_phases: List[str] = []
        test_frameworks_build_phases: List[str] = []

        for target_name in ("MathPathTests", "MathPathUITests"):
            files = target_files[target_name]
            sources_uuid = self._uuid("buildPhase", "sources", target_name)
            test_sources_build_phase_uuids[target_name] = sources_uuid

            source_refs = [
                f"\t\t\t\t{build_files[(target_name, rel)]} /* {file_refs[rel][2]} in Sources */,"
                for rel, _, _ in files
            ]
            test_sources_build_phases.append(
                f"\t\t{sources_uuid} /* Sources */ = {{\n"
                f"\t\t\tisa = PBXSourcesBuildPhase;\n"
                f"\t\t\tbuildActionMask = 2147483647;\n"
                f"\t\t\tfiles = (\n{chr(10).join(source_refs)}\n\t\t\t);\n"
                f"\t\t\trunOnlyForDeploymentPostprocessing = 0;\n"
                f"\t\t}};"
            )

            frameworks_uuid = self._uuid("buildPhase", "frameworks", target_name)
            test_frameworks_build_phase_uuids[target_name] = frameworks_uuid
            test_frameworks_build_phases.append(
                f"\t\t{frameworks_uuid} /* Frameworks */ = {{\n"
                f"\t\t\tisa = PBXFrameworksBuildPhase;\n"
                f"\t\t\tbuildActionMask = 2147483647;\n"
                f"\t\t\tfiles = (\n"
                f"\t\t\t);\n"
                f"\t\t\trunOnlyForDeploymentPostprocessing = 0;\n"
                f"\t\t}};"
            )

        # ------------------------------------------------------------------- #
        # Native targets and dependencies
        # ------------------------------------------------------------------- #
        app_target_uuid = self.target_uuids["MathPath"]
        app_target_config_list = self._uuid("buildConfigList", "MathPath")

        target_dependency_test_uuid = self._uuid("targetDependency", "MathPathTests", "MathPath")
        target_dependency_uitest_uuid = self._uuid("targetDependency", "MathPathUITests", "MathPath")

        target_dependencies = (
            f"\t\t{target_dependency_test_uuid} /* MathPathTests -> MathPath */ = {{\n"
            f"\t\t\tisa = PBXTargetDependency;\n"
            f"\t\t\ttarget = {app_target_uuid} /* MathPath */;\n"
            f"\t\t}};\n"
            f"\t\t{target_dependency_uitest_uuid} /* MathPathUITests -> MathPath */ = {{\n"
            f"\t\t\tisa = PBXTargetDependency;\n"
            f"\t\t\ttarget = {app_target_uuid} /* MathPath */;\n"
            f"\t\t}};"
        )

        # App target
        app_native_target = (
            f"\t\t{app_target_uuid} /* MathPath */ = {{\n"
            f"\t\t\tisa = PBXNativeTarget;\n"
            f"\t\t\tbuildConfigurationList = {app_target_config_list} /* Build configuration list for PBXNativeTarget \"MathPath\" */;\n"
            f"\t\t\tbuildPhases = (\n"
            f"\t\t\t\t{app_sources_build_phase_uuid} /* Sources */,\n"
            f"\t\t\t\t{framework_build_phase_uuid} /* Frameworks */,\n"
            f"\t\t\t\t{resources_build_phase_uuid} /* Resources */,\n"
            f"\t\t\t);\n"
            f"\t\t\tbuildRules = (\n"
            f"\t\t\t);\n"
            f"\t\t\tdependencies = (\n"
            f"\t\t\t);\n"
            f"\t\t\tname = MathPath;\n"
            f"\t\t\tproductName = MathPath;\n"
            f"\t\t\tproductReference = {self.target_product_uuids['MathPath']} /* MathPath.app */;\n"
            f"\t\t\tproductType = \"com.apple.product-type.application\";\n"
            f"\t\t}};"
        )

        # Test targets
        test_native_targets: List[str] = []
        for target_name in ("MathPathTests", "MathPathUITests"):
            target_uuid = self.target_uuids[target_name]
            config_list_uuid = self._uuid("buildConfigList", target_name)
            dep_uuid = target_dependency_test_uuid if target_name == "MathPathTests" else target_dependency_uitest_uuid
            test_native_targets.append(
                f"\t\t{target_uuid} /* {target_name} */ = {{\n"
                f"\t\t\tisa = PBXNativeTarget;\n"
                f"\t\t\tbuildConfigurationList = {config_list_uuid} /* Build configuration list for PBXNativeTarget \"{target_name}\" */;\n"
                f"\t\t\tbuildPhases = (\n"
                f"\t\t\t\t{test_sources_build_phase_uuids[target_name]} /* Sources */,\n"
                f"\t\t\t\t{test_frameworks_build_phase_uuids[target_name]} /* Frameworks */,\n"
                f"\t\t\t);\n"
                f"\t\t\tbuildRules = (\n"
                f"\t\t\t);\n"
                f"\t\t\tdependencies = (\n"
                f"\t\t\t\t{dep_uuid} /* {target_name} -> MathPath */,\n"
                f"\t\t\t);\n"
                f"\t\t\tname = {target_name};\n"
                f"\t\t\tproductName = {target_name};\n"
                f"\t\t\tproductReference = {self.target_product_uuids[target_name]} /* {target_name}.xctest */;\n"
                f"\t\t\tproductType = \"{TARGETS[target_name]['product_type']}\";\n"
                f"\t\t}};"
            )

        all_native_targets = [app_native_target] + test_native_targets

        project_section = (
            f"\t\t{self.project_uuid} /* Project object */ = {{\n"
            f"\t\t\tisa = PBXProject;\n"
            f"\t\t\tattributes = {{\n"
            f"\t\t\t\tBuildIndependentTargetsInParallel = 1;\n"
            f"\t\t\t\tLastSwiftUpdateCheck = 1500;\n"
            f"\t\t\t\tLastUpgradeCheck = 1500;\n"
            f"\t\t\t\tTargetAttributes = {{\n"
            f"\t\t\t\t\t{app_target_uuid} = {{\n"
            f"\t\t\t\t\t\tCreatedOnToolsVersion = 15.0;\n"
            f"\t\t\t\t\t}};\n"
            f"\t\t\t\t}};\n"
            f"\t\t\t}};\n"
            f"\t\t\tbuildConfigurationList = {self.build_config_list_project_uuid} /* Build configuration list for PBXProject \"MathPath\" */;\n"
            f"\t\t\tcompatibilityVersion = \"Xcode 15.0\";\n"
            f"\t\t\tdevelopmentRegion = en;\n"
            f"\t\t\thasScannedForEncodings = 0;\n"
            f"\t\t\tknownRegions = (\n"
            f"\t\t\t\ten,\n"
            f"\t\t\t\tBase,\n"
            f"\t\t\t);\n"
            f"\t\t\tmainGroup = {self.main_group_uuid};\n"
            f"\t\t\tproductRefGroup = {self.products_group_uuid} /* Products */;\n"
            f"\t\t\tprojectDirPath = \"\";\n"
            f"\t\t\tprojectRoot = \"\";\n"
            f"\t\t\ttargets = (\n"
            f"\t\t\t\t{app_target_uuid} /* MathPath */,\n"
            f"\t\t\t\t{self.target_uuids['MathPathTests']} /* MathPathTests */,\n"
            f"\t\t\t\t{self.target_uuids['MathPathUITests']} /* MathPathUITests */,\n"
            f"\t\t\t);\n"
            f"\t\t}};"
        )

        # ------------------------------------------------------------------- #
        # Build configurations
        # ------------------------------------------------------------------- #
        build_config_app_debug = self._build_configuration(
            name="Debug",
            target_name="MathPath",
            is_app=True,
        )
        build_config_app_release = self._build_configuration(
            name="Release",
            target_name="MathPath",
            is_app=True,
        )

        test_build_configs: List[str] = []
        for target_name in ("MathPathTests", "MathPathUITests"):
            test_build_configs.append(self._build_configuration("Debug", target_name, is_app=False))
            test_build_configs.append(self._build_configuration("Release", target_name, is_app=False))

        #        Configuration lists
        config_lists: List[str] = []
        # The project's master configuration list and the default (application)
        # target's configuration list share the same Debug/Release entries.
        # These must reference the application's XCBuildConfiguration UUIDs
        # (which include the "MathPath" target name in their hash) so that
        # xcodebuild can resolve build settings such as
        # PRODUCT_BUNDLE_IDENTIFIER = com.mathpath.MathPath.
        config_lists.append(
            self._config_list(
                uuid=app_target_config_list,
                name="Build configuration list for PBXNativeTarget \"MathPath\"",
                debug_uuid=self.app_debug_uuid,
                release_uuid=self.app_release_uuid,
            )
        )
        for target_name in ("MathPathTests", "MathPathUITests"):
            config_lists.append(
                self._config_list(
                    uuid=self._uuid("buildConfigList", target_name),
                    name=f"Build configuration list for PBXNativeTarget \"{target_name}\"",
                    debug_uuid=self._uuid("buildConfig", "Debug", target_name),
                    release_uuid=self._uuid("buildConfig", "Release", target_name),
                )
            )

        config_lists.append(
            self._config_list(
                uuid=self.build_config_list_project_uuid,
                name="Build configuration list for PBXProject \"MathPath\"",
                debug_uuid=self.app_debug_uuid,
                release_uuid=self.app_release_uuid,
            )
        )

        # ------------------------------------------------------------------- #
        # Assemble .pbxproj
        # ------------------------------------------------------------------- #
        sections = [
            "// !$*UTF8*$!",
            "{",
            "\tarchiveVersion = 1;",
            "\tclasses = {",
            "\t};",
            "\tobjectVersion = 60;",
            "\tobjects = {",
            "",
            "/* Begin PBXBuildFile section */",
            *build_file_lines,
            "/* End PBXBuildFile section */",
            "",
            "/* Begin PBXFileReference section */",
            *file_ref_lines,
            "/* End PBXFileReference section */",
            "",
            "/* Begin PBXFrameworksBuildPhase section */",
            framework_build_phase,
            *test_frameworks_build_phases,
            "/* End PBXFrameworksBuildPhase section */",
            "",
            "/* Begin PBXGroup section */",
            main_group,
            *group_sections,
            products_group,
            "/* End PBXGroup section */",
            "",
            "/* Begin PBXNativeTarget section */",
            *all_native_targets,
            "/* End PBXNativeTarget section */",
            "",
            "/* Begin PBXProject section */",
            project_section,
            "/* End PBXProject section */",
            "",
            "/* Begin PBXResourcesBuildPhase section */",
            resources_build_phase,
            "/* End PBXResourcesBuildPhase section */",
            "",
            "/* Begin PBXSourcesBuildPhase section */",
            app_sources_build_phase,
            *test_sources_build_phases,
            "/* End PBXSourcesBuildPhase section */",
            "",
            "/* Begin PBXTargetDependency section */",
            target_dependencies,
            "/* End PBXTargetDependency section */",
            "",
            "/* Begin XCBuildConfiguration section */",
            build_config_app_debug,
            build_config_app_release,
            *test_build_configs,
            "/* End XCBuildConfiguration section */",
            "",
            "/* Begin XCConfigurationList section */",
            *config_lists,
            "/* End XCConfigurationList section */",
            "",
            "\t};",
            f"\trootObject = {self.project_uuid} /* Project object */;",
            "}",
        ]

        return "\n".join(sections)

    def _build_configuration(self, name: str, target_name: str, is_app: bool) -> str:
        uuid = self._uuid("buildConfig", name, target_name)
        if is_app:
            settings = (
                "ALWAYS_SEARCH_USER_PATHS = NO;\n"
                "\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;\n"
                "\t\t\tASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;\n"
                "\t\t\tCODE_SIGN_STYLE = Automatic;\n"
                "\t\t\tCURRENT_PROJECT_VERSION = 1;\n"
                "\t\t\tDEVELOPMENT_TEAM = \"\";\n"
                "\t\t\tENABLE_TESTABILITY = YES;\n"
                "\t\t\tINFOPLIST_FILE = MathPath/Info.plist;\n"
                "\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 17.0;\n"
                "\t\t\tLD_RUNPATH_SEARCH_PATHS = \"$(inherited) @executable_path/Frameworks\";\n"
                "\t\t\tMARKETING_VERSION = 1.0;\n"
                "\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.mathpath.MathPath;\n"
                "\t\t\tPRODUCT_NAME = \"$(TARGET_NAME)\";\n"
                "\t\t\tSDKROOT = iphoneos;\n"
                "\t\t\tSWIFT_VERSION = 5.0;\n"
                "\t\t\tTARGETED_DEVICE_FAMILY = \"1,2\";"
            )
        else:
            ld_runpath = (
                "\"$(inherited) @executable_path/Frameworks @loader_path/Frameworks\""
            )
            # UI test targets use the XCTRunner host (com.apple.product-type.bundle.ui-testing).
            # They must NOT set TEST_HOST/BUNDLE_LOADER, or xcodebuild rejects the scheme
            # with: "Invalid configuration: <UI-test> sets both USES_XCTRUNNER and either
            # TEST_HOST or RUNTIME_TEST_HOST".
            base_test_settings = (
                "ALWAYS_SEARCH_USER_PATHS = NO;\n"
                "\t\t\tCODE_SIGN_STYLE = Automatic;\n"
                "\t\t\tCURRENT_PROJECT_VERSION = 1;\n"
                "\t\t\tDEVELOPMENT_TEAM = \"\";\n"
                "\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 17.0;\n"
                f"\t\t\tLD_RUNPATH_SEARCH_PATHS = {ld_runpath};\n"
                "\t\t\tMARKETING_VERSION = 1.0;\n"
                f"\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.mathpath.{target_name};\n"
                "\t\t\tPRODUCT_NAME = \"$(TARGET_NAME)\";\n"
                "\t\t\tSDKROOT = iphoneos;\n"
                "\t\t\tSWIFT_VERSION = 5.0;\n"
                "\t\t\tTARGETED_DEVICE_FAMILY = \"1,2\";\n"
            )
            if TARGETS[target_name]["product_type"] == "com.apple.product-type.bundle.ui-testing":
                # Xcode 15+ requires UI test bundles to declare which host app
                # XCTRunner should install; TEST_TARGET_NAME points at the
                # app target name. Setting TEST_HOST/BUNDLE_LOADER is rejected
                # with "sets both USES_XCTRUNNER and either TEST_HOST or
                # RUNTIME_TEST_HOST".
                settings = (
                    base_test_settings
                    + "\t\t\tTEST_TARGET_NAME = MathPath;"
                )
            else:
                settings = (
                    base_test_settings
                    + "\t\t\tTEST_HOST = \"$(BUILT_PRODUCTS_DIR)/MathPath.app/MathPath\";\n"
                    + "\t\t\tBUNDLE_LOADER = \"$(TEST_HOST)\";"
                )
        return (
            f"\t\t{uuid} /* {name} */ = {{\n"
            f"\t\t\tisa = XCBuildConfiguration;\n"
            f"\t\t\tbuildSettings = {{\n"
            f"\t\t\t\t{settings}\n"
            f"\t\t\t}};\n"
            f"\t\t\tname = {name};\n"
            f"\t\t}};"
        )

    def _config_list(self, uuid: str, name: str, debug_uuid: str, release_uuid: str) -> str:
        return (
            f"\t\t{uuid} /* {name} */ = {{\n"
            f"\t\t\tisa = XCConfigurationList;\n"
            f"\t\t\tbuildConfigurations = (\n"
            f"\t\t\t\t{debug_uuid} /* Debug */,\n"
            f"\t\t\t\t{release_uuid} /* Release */,\n"
            f"\t\t\t);\n"
            f"\t\t\tdefaultConfigurationIsVisible = 0;\n"
            f"\t\t\tdefaultConfigurationName = Release;\n"
            f"\t\t}};"
        )

    def write_scheme(self, path: Path) -> None:
        app_target_uuid = self.target_uuids["MathPath"]

        def buildable_reference(target_name: str, buildable_name: str, blueprint_name: str) -> str:
            target_uuid = self.target_uuids[target_name]
            return (
                f"            <BuildableReference\n"
                f"               BuildableIdentifier = \"primary\"\n"
                f"               BlueprintIdentifier = \"{target_uuid}\"\n"
                f"               BuildableName = \"{buildable_name}\"\n"
                f"               BlueprintName = \"{blueprint_name}\"\n"
                f"               ReferencedContainer = \"container:MathPath.xcodeproj\">\n"
                f"            </BuildableReference>"
            )

        testable_references = []
        for target_name in ("MathPathTests", "MathPathUITests"):
            testable_references.append(
                f"         <TestableReference\n"
                f"            skipped = \"NO\"\n"
                f"            parallelizationMode = \"none\">\n"
                f"{buildable_reference(target_name, f'{target_name}.xctest', target_name)}\n"
                f"         </TestableReference>"
            )

        testables_block = "\n".join(testable_references)

        scheme = f"""<?xml version=\"1.0\" encoding=\"UTF-8\"?>
<Scheme
   version = \"1.8\">
   <BuildAction
      parallelizeBuildables = \"YES\"
      buildImplicitDependencies = \"YES\">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = \"YES\"
            buildForRunning = \"YES\"
            buildForProfiling = \"YES\"
            buildForArchiving = \"YES\"
            buildForAnalyzing = \"YES\">
{buildable_reference('MathPath', 'MathPath.app', 'MathPath')}
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = \"Debug\"
      selectedDebuggerIdentifier = \"Xcode.DebuggerFoundation.Debugger.LLDB\"
      selectedLauncherIdentifier = \"Xcode.DebuggerFoundation.Launcher.LLDB\"
      shouldUseLaunchSchemeArgsEnv = \"YES\"
      shouldAutocreateTestPlan = \"YES\">
      <Testables>
{testables_block}
      </Testables>
   </TestAction>
   <LaunchAction
      buildConfiguration = \"Debug\"
      selectedDebuggerIdentifier = \"Xcode.DebuggerFoundation.Debugger.LLDB\"
      selectedLauncherIdentifier = \"Xcode.DebuggerFoundation.Launcher.LLDB\"
      launchStyle = \"0\"
      useCustomWorkingDirectory = \"NO\"
      ignoresPersistentStateOnLaunch = \"NO\"
      debugDocumentVersioning = \"YES\"
      debugServiceExtension = \"internal\"
      allowLocationSimulation = \"YES\">
      <BuildableProductRunnable
         runnableDebuggingMode = \"0\">
{buildable_reference('MathPath', 'MathPath.app', 'MathPath')}
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = \"Release\"
      shouldUseLaunchSchemeArgsEnv = \"YES\"
      savedToolIdentifier = \"\">
      <BuildableProductRunnable
         runnableDebuggingMode = \"0\">
{buildable_reference('MathPath', 'MathPath.app', 'MathPath')}
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = \"Debug\">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = \"Release\"
      revealArchiveInOrganizer = \"YES\">
   </ArchiveAction>
</Scheme>
"""
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(scheme, encoding="utf-8")


def main() -> None:
    if not Path("MathPath").is_dir():
        print("Error: This script must be run from the repository root.", file=sys.stderr)
        print("Expected a 'MathPath' directory in the current working directory.", file=sys.stderr)
        sys.exit(1)

    project = XcodeProject()
    pbxproj = project.generate()

    xcodeproj = Path("MathPath.xcodeproj")
    xcodeproj.mkdir(exist_ok=True)
    (xcodeproj / "project.pbxproj").write_text(pbxproj, encoding="utf-8")

    project.write_scheme(xcodeproj / "xcshareddata" / "xcschemes" / "MathPath.xcscheme")

    # Ensure contents of the shared workspace directory is present
    contents_xcworkspacedata = xcodeproj / "project.xcworkspace" / "contents.xcworkspacedata"
    contents_xcworkspacedata.parent.mkdir(parents=True, exist_ok=True)
    contents_xcworkspacedata.write_text(
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<Workspace\n'
        '   version = "1.0">\n'
        '   <FileRef\n'
        '      location = "self:">\n'
        '   </FileRef>\n'
        '</Workspace>\n',
        encoding="utf-8",
    )

    print("Generated MathPath.xcodeproj/project.pbxproj")
    print("Generated MathPath.xcodeproj/xcshareddata/xcschemes/MathPath.xcscheme")
    print("Targets: MathPath, MathPathTests, MathPathUITests")


if __name__ == "__main__":
    main()
