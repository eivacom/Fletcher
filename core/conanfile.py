# SPDX-License-Identifier: LGPL-3.0-or-later
# Copyright (C) 2026 The Fletcher Authors
#
from conan import ConanFile
from conan.errors import ConanException
from conan.tools.cmake import CMake, CMakeToolchain, CMakeDeps, cmake_layout
from conan.tools.files import copy
import os


class FletcherCoreConan(ConanFile):
    name = "fletcher-core"
    version = "0.6.0-alpha"
    description = "Fletcher Core library"
    license = "LGPL-3.0-or-later"
    package_type = "header-library"
    # settings are only needed to compile the unit tests — they play no part
    # in the package itself (headers only) and are cleared in package_id()
    # so that a single platform-independent package ID is produced.
    settings = "os", "compiler", "build_type", "arch"

    options = {"run_tests": [True, False]}
    default_options = {"run_tests": False}

    exports_sources = (
        "CMakeLists.txt",
        "include/*",
        "cmake/*",
        "tests/*",
        # Exported for the TESTS, not for documentation and not for consumers:
        # Taxonomy.PublishedNumbersMatchTheEnum reads the published error-taxonomy table out of
        # README.md at run time, so the cache build must see the same file the repository holds
        # (PDA-DEC-9, spec 5.1). package() is unchanged - nothing about the README reaches a
        # consumer's package folder.
        "README.md",
    )

    def requirements(self):
        if self.options.run_tests:
            self.test_requires("gtest/1.17.0")

    def package_id(self):
        # Clear all settings and options so the package ID is identical
        # regardless of OS, compiler or build_type — correct for a header-only library.
        self.info.clear()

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
        copy(self, "*.hpp",
             src=os.path.join(self.source_folder, "include"),
             dst=os.path.join(self.package_folder, "include"),
             keep_path=True)
        copy(self, "*.cmake",
             src=os.path.join(self.source_folder, "cmake"),
             dst=os.path.join(self.package_folder, "cmake"),
             keep_path=False)

    def package_info(self):
        self.cpp_info.includedirs = ["include"]
        self.cpp_info.libdirs     = []
        self.cpp_info.bindirs     = []
        self.cpp_info.set_property("cmake_file_name", "fletcher-core")
        self.cpp_info.set_property("cmake_target_name", "fletcher-core::fletcher-core")
        self.cpp_info.set_property("cmake_build_modules", [
            os.path.join("cmake", "fletcher-core-target.cmake"),
        ])
        self.cpp_info.builddirs = ["cmake"]
