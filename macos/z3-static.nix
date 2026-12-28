# SPDX-License-Identifier: Apache-2.0
#
# Z3 as a static library, so the binaries that use it have no native
# dependency. Core links it statically too, with its vendored-z3 feature.
{ z3 }:
(z3.override { pythonBindings = false; }).overrideAttrs (old: {
  cmakeFlags = (old.cmakeFlags or [ ]) ++ [
    "-DZ3_BUILD_LIBZ3_SHARED=OFF"
    "-DZ3_BUILD_PYTHON_BINDINGS=OFF"
  ];
})
