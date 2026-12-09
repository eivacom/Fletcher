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


class FletcherPubsubConan(ConanFile):
    name = "fletcher-pubsub"
    version = "0.6.0-alpha"
    description = "Fletcher PubSub library"
    license = "LGPL-3.0-or-later"
    package_type = "static-library"
    settings = "os", "compiler", "build_type", "arch"

    # fPIC, and why a static library in this tree needs it stated.
    #
    # Round BIND adds `c-abi/`, the first component packaged as a SHARED library:
    # it links this archive into `libfletcher-c-abi.so`. Without the option Conan
    # never sets CMAKE_POSITION_INDEPENDENT_CODE, and the link fails with
    # "relocation R_X86_64_TPOFF32 against `__tls_guard' can not be used when
    # making a shared object" — found by the first Linux lane run of PR #129, on a
    # tree where every local Windows build was green.
    #
    # Deleted on Windows in config_options(): the flag has no meaning for MSVC, and
    # keeping the option there would change package IDs for no reason.
    options = {"run_tests": [True, False], "fPIC": [True, False]}
    default_options = {"run_tests": False, "fPIC": True}

    exports_sources = (
        "CMakeLists.txt",
        "src/*",
        "include/*",
        "cmake/*",
        "tests/*",
        "third_party/*",
    )

    def requirements(self):
        self.requires("fletcher-core/0.6.0-alpha", transitive_headers=True)
        if self.options.run_tests:
            self.test_requires("gtest/1.17.0")

    def package_id(self):
        del self.info.options.run_tests

    def config_options(self):
        if self.settings.os == "Windows":
            del self.options.fPIC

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
        # Public pubsub headers.
        copy(self, "*.hpp",
             src=os.path.join(self.source_folder, "include"),
             dst=os.path.join(self.package_folder, "include"),
             keep_path=True)
        # Vendored nanoarrow public headers — exposed because they appear in
        # pubsub's public interface (owned_schema.hpp, schema_ipc.hpp). flatcc
        # headers are nanoarrow_ipc.c implementation details and not shipped.
        copy(self, "*.h",
             src=os.path.join(self.source_folder, "third_party", "nanoarrow", "nanoarrow"),
             dst=os.path.join(self.package_folder, "include", "nanoarrow"),
             keep_path=False)
        copy(self, "*.hpp",
             src=os.path.join(self.source_folder, "third_party", "nanoarrow", "nanoarrow"),
             dst=os.path.join(self.package_folder, "include", "nanoarrow"),
             keep_path=False)
        # Built static libraries (pubsub + vendored nanoarrow).
        copy(self, "*.a",
             src=self.build_folder,
             dst=os.path.join(self.package_folder, "lib"),
             keep_path=False)
        copy(self, "*.lib",
             src=self.build_folder,
             dst=os.path.join(self.package_folder, "lib"),
             keep_path=False)
        # CMake target alias module.
        copy(self, "*.cmake",
             src=os.path.join(self.source_folder, "cmake"),
             dst=os.path.join(self.package_folder, "cmake"),
             keep_path=False)
        # The vendored nanoarrow (with the flatcc it bundles, both Apache-2.0) is
        # compiled into this package and into everything that links it, but is not in
        # the Conan graph, so its licence text travels here for the third-party notice
        # deployer (gateway/deployers/third_party_licenses.py, BIND-9a-0, D-BIND-140).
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

    def package_info(self):
        # Link order: pubsub first, then nanoarrow (pubsub depends on nanoarrow).
        self.cpp_info.libs = ["fletcher-pubsub", "nanoarrow"]
        self.cpp_info.includedirs = ["include"]
        self.cpp_info.set_property("cmake_file_name", "fletcher-pubsub")
        self.cpp_info.set_property("cmake_target_name", "fletcher-pubsub::fletcher-pubsub")
        self.cpp_info.set_property("cmake_build_modules", [
            os.path.join("cmake", "fletcher-pubsub-target.cmake"),
        ])
        self.cpp_info.builddirs = ["cmake"]
