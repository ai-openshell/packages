# SPDX-License-Identifier: Apache-2.0

import json
import sys
from pathlib import Path
from urllib.request import Request, urlopen


def manifest(image, ref):
    url = f"https://quay.io/v2/ai-openshell/{image}/manifests/{ref}"
    # Without an explicit Accept header Quay returns a legacy amd64 manifest.
    accept = "application/vnd.oci.image.index.v1+json, application/vnd.oci.image.manifest.v1+json"
    with urlopen(Request(url, headers={"Accept": accept}), timeout=30) as response:
        return json.load(response)


rev, version, kernel = sys.argv[1:]
# Only the supervisor has a base image (14 distroless layers).
images = {
    "sandbox-kernel": (f"linux-lts-{kernel}", 1),
    "sandbox": (version, 1),
    "supervisor": (version, 15),
}
layers = {"x86_64-linux": {}, "aarch64-linux": {}}
for image, (tag, expected) in images.items():
    index = manifest(image, tag)
    refs = {
        entry["platform"]["architecture"]: entry["digest"]
        for entry in index["manifests"]
        if entry["platform"]["os"] == "linux"
    }
    for arch, system in (("amd64", "x86_64-linux"), ("arm64", "aarch64-linux")):
        blobs = manifest(image, refs[arch])["layers"]
        if len(blobs) != expected:
            sys.exit(f"{image}:{tag} ({arch}): expected {expected} layers, got {len(blobs)}")
        digest = blobs[-1]["digest"]
        layers[system][image] = digest.removeprefix("sha256:")

pins = {
    "openshellRev": rev,
    "openshellVersion": version,
    "kernelVersion": kernel,
    "layers": layers,
}
Path("vm-runtime/pins.json").write_text(json.dumps(pins, indent=2) + "\n")
