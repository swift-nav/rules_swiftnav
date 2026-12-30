# Copyright (C) 2022-2026 Swift Navigation Inc.
# Contact: Swift Navigation <dev@swift-nav.com>
#
# This source is subject to the license found in the file 'LICENSE' which must
# be distributed together with this source. All other rights reserved.

"""Module extension that fetches hermetic Doxygen binaries from upstream GitHub releases."""

load("@bazel_tools//tools/build_defs/repo:http.bzl", "http_archive")

_DOXYGEN_VERSION = "1.19.0"
_DOXYGEN_RELEASE = "Release_1_19_0"
_BASE_URL = "https://github.com/doxygen/doxygen/releases/download/" + _DOXYGEN_RELEASE

_DOXYGEN_ARCHIVES = {
    "doxygen_linux_aarch64": struct(
        asset = "doxygen-{v}.linux.arm64.bin.tar.gz".format(v = _DOXYGEN_VERSION),
        strip_prefix = "doxygen-{v}".format(v = _DOXYGEN_VERSION),
        build_file = "@rules_swiftnav//doxygen:doxygen_linux.BUILD",
        sha256 = "e08e2727a60dd1c71c8caec4e1fb81d70c1d5fd9010529b1d8d30e4239b0d513",
    ),
    "doxygen_linux_x86_64": struct(
        asset = "doxygen-{v}.linux.bin.tar.gz".format(v = _DOXYGEN_VERSION),
        strip_prefix = "doxygen-{v}".format(v = _DOXYGEN_VERSION),
        build_file = "@rules_swiftnav//doxygen:doxygen_linux.BUILD",
        sha256 = "81b3d53e3bf0d99c809b027f12778bfd5f969d30a2a474d1c1c7e38a33e7eef9",
    ),
    "doxygen_macos_arm64": struct(
        asset = "doxygen-{v}-mac-arm.zip".format(v = _DOXYGEN_VERSION),
        strip_prefix = "doxygen-{v}".format(v = _DOXYGEN_VERSION),
        build_file = "@rules_swiftnav//doxygen:doxygen_macos.BUILD",
        sha256 = "64c095b762646fdb172d7800cb30a42af54a7de1ef4e6cd517175773b4aa0c91",
    ),
}

def _doxygen_extension_impl(mctx):
    for repo_name, spec in _DOXYGEN_ARCHIVES.items():
        http_archive(
            name = repo_name,
            urls = ["{base}/{asset}".format(base = _BASE_URL, asset = spec.asset)],
            sha256 = spec.sha256,
            strip_prefix = spec.strip_prefix,
            build_file = spec.build_file,
        )

    return mctx.extension_metadata(reproducible = True)

doxygen_extension = module_extension(implementation = _doxygen_extension_impl)
