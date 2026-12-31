"""Guard the native app's declared privacy baseline and shared Xcode target."""
from pathlib import Path
import plistlib
import xml.etree.ElementTree as ET

from openstep_parser import OpenStepDecoder


def require(condition, message):
    if not condition:
        raise SystemExit(message)


project = Path("ios/BridgeCoach.xcodeproj")
scheme = ET.parse(project / "xcshareddata/xcschemes/BridgeCoach.xcscheme")
ref = scheme.find("./BuildAction//BuildableReference")
require(ref is not None and ref.get("BuildableName") == "BridgeCoach.app",
        "The shared scheme must build BridgeCoach.app")
pbx = OpenStepDecoder.ParseFromString((project / "project.pbxproj").read_text())
objects = pbx["objects"]
root = objects[pbx["rootObject"]]
target_id = ref.get("BlueprintIdentifier")
require(target_id in root["targets"], "Scheme target missing from project")
target = objects[target_id]
configs = objects[target["buildConfigurationList"]]["buildConfigurations"]
settings = {objects[key]["name"]: objects[key]["buildSettings"] for key in configs}
for name in ("Debug", "Release"):
    config = settings[name]
    require(set(config.get("TARGETED_DEVICE_FAMILY", "").replace(" ", "").split(",")) == {"1", "2"},
            f"{name} must support iPhone and iPad")
    require({"iphoneos", "iphonesimulator"} <= set(config.get("SUPPORTED_PLATFORMS", "").split()),
            f"{name} must support devices and simulators")

resources = [
    objects[objects[file_id]["fileRef"]]["path"]
    for phase in target["buildPhases"] if objects[phase]["isa"] == "PBXResourcesBuildPhase"
    for file_id in objects[phase]["files"]
]
require(resources.count("PrivacyInfo.xcprivacy") == 1,
        "Include PrivacyInfo.xcprivacy once in the app resources")
manifest = plistlib.loads(Path("ios/BridgeCoach/PrivacyInfo.xcprivacy").read_bytes())
require(manifest.get("NSPrivacyTracking") is False, "Tracking must be disabled")
for key in ("NSPrivacyTrackingDomains", "NSPrivacyCollectedDataTypes"):
    require(manifest.get(key) == [], f"Review privacy changes to {key}")
require(manifest.get("NSPrivacyAccessedAPITypes") == [{
    "NSPrivacyAccessedAPIType": "NSPrivacyAccessedAPICategoryUserDefaults",
    "NSPrivacyAccessedAPITypeReasons": ["CA92.1"],
}], "Review declared API use against the app-only UserDefaults baseline")
print("Validated the scheme, device families, platforms and privacy declarations")
