# Copyright (C) 2022-2026 Swift Navigation Inc.
# Contact: Swift Navigation <dev@swift-nav.com>
#
# This source is subject to the license found in the file 'LICENSE' which must
# be distributed together with this source. All other rights reserved.
#
# THIS CODE AND INFORMATION IS PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND,
# EITHER EXPRESSED OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE IMPLIED
# WARRANTIES OF MERCHANTABILITY AND/OR FITNESS FOR A PARTICULAR PURPOSE.

"""Module extension that fetches content-addressed S3 objects listed in a checked-in lockfile.

Each object is stored at `s3://<bucket>/sha256/<sha256>` and downloaded with
rules_s3's `s3_file`, so fetches go through Bazel's downloader, credential
helpers and repository cache.
"""

load("@rules_s3//s3:repo_rules.bzl", "s3_file")

def _s3_data_hub_impl(rctx):
    build = [
        "load(%r, %r)" % (str(Label(":s3_data.bzl")), "s3_data_runfile"),
        "load(%r, %r)" % (str(Label("@rules_python//python:py_binary.bzl")), "py_binary"),
    ]
    for path, src in sorted(rctx.attr.files.items()):
        build.append("s3_data_runfile(name = %r, src = %r, path = %r, visibility = ['//visibility:public'])" % (path, src, path))

    # `bazel run @<hub>//:upload -- <files>` and `bazel run @<hub>//:fetch -- [<paths>]`.
    for command in ["upload", "fetch"]:
        build.append("py_binary(name = %r, main_module = 's3_data.s3_data', args = %r, deps = [%r])" % (
            command,
            ["--bucket", rctx.attr.bucket, "--lockfile", rctx.attr.lockfile, command],
            str(Label("//s3_data:s3_data_lib")),
        ))
    rctx.file("BUILD.bazel", "\n".join(build) + "\n")
    return rctx.repo_metadata(reproducible = True)

_s3_data_hub = repository_rule(
    implementation = _s3_data_hub_impl,
    attrs = {
        "bucket": attr.string(),
        "files": attr.string_dict(doc = "Workspace path -> label of the downloaded file."),
        "lockfile": attr.string(doc = "Workspace-relative path of the lockfile, rewritten by `upload`."),
    },
)

def _check_path(lockfile, path):
    if not path or path.startswith("/") or ".." in path.split("/"):
        fail("s3_data: %s: invalid path %r" % (lockfile, path))

def _s3_data_impl(mctx):
    repos = {}
    for module in mctx.modules:
        for tag in module.tags.from_lockfile:
            files = {}
            for path, sha256 in json.decode(mctx.read(tag.lockfile)).items():
                _check_path(tag.lockfile, path)

                # Paths with the same content share one repo, so the object is downloaded
                # once. The name is short, as some tools limit the length of runfiles paths.
                repo = "s3_data_" + sha256
                if repo not in repos:
                    repos[repo] = True
                    s3_file(
                        name = repo,
                        url = "s3://%s/sha256/%s" % (tag.bucket, sha256),
                        sha256 = sha256,
                        downloaded_file_path = path.split("/")[-1],
                        endpoint = tag.endpoint,
                    )
                files[path] = "@%s//file" % repo
            _s3_data_hub(
                name = tag.name,
                bucket = tag.bucket,
                files = files,
                lockfile = "/".join([p for p in [tag.lockfile.package, tag.lockfile.name] if p]),
            )

    return mctx.extension_metadata(reproducible = True)

s3_data = module_extension(
    implementation = _s3_data_impl,
    tag_classes = {
        "from_lockfile": tag_class(
            doc = "Declares a hub repo `name` with one target per lockfile entry, named by its workspace path.",
            attrs = {
                "bucket": attr.string(mandatory = True, doc = "S3 bucket holding the objects at `sha256/<sha256>`."),
                "endpoint": attr.string(default = "s3.amazonaws.com", doc = "S3 endpoint, e.g. `s3.us-west-2.amazonaws.com`."),
                "lockfile": attr.label(mandatory = True, doc = "JSON lockfile of workspace path -> sha256 in the root module."),
                "name": attr.string(mandatory = True, doc = "Name of the hub repo."),
            },
        ),
    },
)
