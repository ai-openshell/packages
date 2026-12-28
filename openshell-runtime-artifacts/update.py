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


rev, version, kernel, output = sys.argv[1:]
images = {
    "sandbox-kernel": f"linux-lts-{kernel}",
    "sandbox": version,
}
layers = {"x86_64-linux": {}, "aarch64-linux": {}}
for image, tag in images.items():
    index = manifest(image, tag)
    refs = {
        entry["platform"]["architecture"]: entry["digest"]
        for entry in index["manifests"]
        if entry["platform"]["os"] == "linux"
    }
    for arch, system in (("amd64", "x86_64-linux"), ("arm64", "aarch64-linux")):
        blobs = manifest(image, refs[arch])["layers"]
        if len(blobs) != 1:
            sys.exit(f"{image}:{tag} ({arch}): expected 1 layer, got {len(blobs)}")
        digest = blobs[0]["digest"]
        layers[system][image] = digest.removeprefix("sha256:")

pins = {
    "openshellRev": rev,
    "openshellVersion": version,
    "kernelVersion": kernel,
    "layers": layers,
}
Path(output).write_text(json.dumps(pins, indent=2) + "\n")
