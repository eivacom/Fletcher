# SPDX-License-Identifier: LGPL-3.0-or-later
# Copyright (C) 2026 The Fletcher Authors
#
from conan import ConanFile
from conan.tools.cmake import CMake, CMakeToolchain, CMakeDeps, cmake_layout
from conan.errors import ConanException
from conan.tools.files import copy, save
import json
import os
import re


class FletcherProtocPluginConan(ConanFile):
    name = "fletcher-protoc"
    version = "0.6.1-alpha"
    description = "A protoc plugin that generates C++ and TypeScript code for the Fletcher wire format"
    license = "LGPL-3.0-or-later"
    package_type = "application"
    settings = "os", "compiler", "build_type", "arch"

    options = {"run_tests": [True, False]}
    default_options = {
        "run_tests": False,
        # Link protobuf statically so the plugin binary is self-contained.
        # protoc spawns fletcher-protoc(.exe) as a subprocess with no Conan
        # environment active, so a shared protobuf would not be found at runtime.
        # Pinned in the recipe (not a workflow -o flag) so the intent travels
        # with the package; static is also the default now that the profiles no
        # longer force *:shared=True.
        "protobuf/*:shared": False,
    }

    exports_sources = (
        "CMakeLists.txt",
        "src/*",
        "include/*",
        "cmake/*",
        "tests/*",
        "third_party/*",
    )

    def requirements(self):
        self.requires("protobuf/3.21.12", visible=True)
        if self.options.run_tests:
            # test_requires (rather than requires) so gtest does NOT show up in
            # self.dependencies.host during package() — otherwise its DLLs would
            # be copied next to fletcher-protoc.exe on Windows, leaking test-only
            # binaries into the shipped package. package_id() ignores run_tests,
            # so a run_tests=True build must produce the same package contents
            # as a run_tests=False build.
            self.test_requires("gtest/1.17.0")

    def package_id(self):
        del self.info.options.run_tests

    def export_sources(self):
        # D-BIND-201: Fletcher's LICENSE, COPYING (the LGPL-3.0 and the GPL-3.0 text it
        # incorporates) and LICENSE-EXCEPTION are at the repository root, above this recipe;
        # package() ships all three.
        for name in ("LICENSE", "COPYING", "LICENSE-EXCEPTION"):
            if not copy(self, name, src=os.path.join(self.recipe_folder, ".."),
                        dst=self.export_sources_folder):
                raise ConanException(f"{name} is not at the repository root above {self.recipe_folder}")

    def layout(self):
        cmake_layout(self)

    def generate(self):
        deps = CMakeDeps(self)
        deps.generate()
        tc = CMakeToolchain(self)
        if self.options.run_tests:
            tc.cache_variables["FLETCHER_BUILD_TESTS"] = "ON"
        tc.generate()

    def build(self):
        cmake = CMake(self)
        cmake.configure()
        cmake.build()
        if self.options.run_tests:
            cmake.test()

    def package(self):
        # D-BIND-201: Fletcher's own licence texts, under licenses/ as Conan packages carry them.
        for name in ("LICENSE", "COPYING", "LICENSE-EXCEPTION"):
            copy(self, name, src=self.source_folder, dst=os.path.join(self.package_folder, "licenses"))
        # Package the executable.
        copy(self, "fletcher-protoc*",
             src=os.path.join(self.build_folder, str(self.settings.build_type)),
             dst=os.path.join(self.package_folder, "bin"),
             keep_path=False)
        # Single-config generators (Make/Ninja, any OS) build into build_folder itself.
        for exe in ("fletcher-protoc", "fletcher-protoc.exe"):
            copy(self, exe,
                 src=self.build_folder,
                 dst=os.path.join(self.package_folder, "bin"),
                 keep_path=False)
        # Bundle dependency DLLs next to the exe on Windows. protoc spawns
        # fletcher-protoc.exe as a plugin subprocess with no Conan environment
        # active, so DLLs must be co-located (first entry in Windows DLL search).
        if self.settings.os == "Windows":
            for dep in self.dependencies.host.values():
                for bindir in dep.cpp_info.bindirs:
                    copy(self, "*.dll", src=bindir,
                         dst=os.path.join(self.package_folder, "bin"),
                         keep_path=False)
        # Package the CMake target module.
        copy(self, "*.cmake",
             src=os.path.join(self.source_folder, "cmake"),
             dst=os.path.join(self.package_folder, "cmake"),
             keep_path=False)
        # The vendored nanoarrow (with the flatcc it bundles, both Apache-2.0) is
        # compiled into the plugin but is not in the Conan graph, so its licence text
        # travels here for the third-party notice deployer, as fletcher-pubsub does
        # (gateway/deployers/third_party_licenses.py; BIND-9a review B4).
        vendored = os.path.join(self.package_folder, "licenses", "vendored", "nanoarrow")
        copy(self, "LICENSE.txt",
             src=os.path.join(self.source_folder, "third_party", "nanoarrow"),
             dst=vendored, keep_path=False)
        # BIND-9b-7 (D-BIND-152, D-BIND-166): the Apache-2.0 NOTICE files travel with the code,
        # nanoarrow's own and the one of the flatcc it bundles (nanoarrow's flatcc copy dropped
        # it; taken from flatcc upstream, identical at v0.6.1 and master).
        copy(self, "NOTICE.txt",
             src=os.path.join(self.source_folder, "third_party", "nanoarrow"),
             dst=vendored, keep_path=False)
        copy(self, "NOTICE",
             src=os.path.join(self.source_folder, "third_party", "nanoarrow", "flatcc"),
             dst=os.path.join(vendored, "flatcc"), keep_path=False)
        # The portable headers flatcc bundles: their folder licence and the four files that carry
        # their own (BSD-3-Clause and MIT), all compiled in through the flatcc runtime.
        copy(self, "LICENSE*",
             src=os.path.join(self.source_folder, "third_party", "nanoarrow", "flatcc", "portable"),
             dst=os.path.join(vendored, "flatcc", "portable"), keep_path=False)
        # The version is read from the vendored header, so a re-vendoring updates it.
        header = os.path.join(self.source_folder, "third_party", "nanoarrow", "nanoarrow", "nanoarrow.h")
        with open(header, encoding="utf-8") as handle:
            match = re.search(r'#define NANOARROW_VERSION "([^"]+)"', handle.read())
        if not match:
            raise ConanException(f"no NANOARROW_VERSION in {header}")
        save(self, os.path.join(vendored, "vendored.json"), json.dumps({
            "name": "nanoarrow", "version": match.group(1), "license": "Apache-2.0",
            "homepage": "https://github.com/apache/arrow-nanoarrow"}, indent=2))
        # Package Fletcher's public proto option definitions for consumers.
        copy(self, "*.proto",
             src=os.path.join(self.source_folder, "include"),
             dst=os.path.join(self.package_folder, "include"),
             keep_path=True)

    def package_info(self):
        # No libraries to link — this package only provides the plugin executable
        # and a CMake module that creates the imported target.
        self.cpp_info.libdirs = []
        self.cpp_info.includedirs = ["include"]
        self.cpp_info.set_property("cmake_build_modules", [
            os.path.join("cmake", "fletcher-protoc-target.cmake"),
        ])
        self.cpp_info.builddirs = ["cmake"]
