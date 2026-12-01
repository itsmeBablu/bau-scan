"""Offline archive preflight, not a substitute for Apple's distribution validation."""
import json
import pathlib
import plistlib
import subprocess
import sys
import re

def require(condition, message):
    if not condition:
        raise ValueError(message)


archive = pathlib.Path(sys.argv[1])
app = archive / 'Products/Applications/dWalkScan.app'
with (app / 'Info.plist').open('rb') as stream:
    info = plistlib.load(stream)
require(info['CFBundleIdentifier'] == 'io.github.itsmebablu.dwalkscan', 'Not the production bundle')
require(sorted(info['UIDeviceFamily']) == [1, 2], 'Must support iPhone and iPad')
require(info['MinimumOSVersion'] == '18.0', "Archive requirement failed: info['MinimumOSVersion'] == '18.0'")
require(info['CFBundleDisplayName'] == 'dWalkScan', "Archive requirement failed: info['CFBundleDisplayName'] == 'dWalkScan'")
submission = json.loads((pathlib.Path(__file__).resolve().parents[1] / 'release/app-store/submission.json').read_text(encoding='utf-8'))
require(info['CFBundleShortVersionString'] == submission['version'] and info['CFBundleVersion'] == submission['build'], 'Archive version/build differs from submission.json; update and verify both before uploading')
require(int(info.get('DTXcode', '0')) >= 2600, 'Xcode 26+ is required for current App Store uploads')
sdk = re.fullmatch(r'iphoneos(\d+)(?:\.\d+)*', info.get('DTSDKName', ''))
require(sdk is not None and int(sdk[1]) >= 26, 'iOS 26+ device SDK required')
require(info['NSCameraUsageDescription'] and info['NSMicrophoneUsageDescription'], "Archive requirement failed: info['NSCameraUsageDescription'] and info['NSMicrophoneUsageDescription']")
require(info['ITSAppUsesNonExemptEncryption'] is False, "Archive requirement failed: info['ITSAppUsesNonExemptEncryption'] is False")
require(not info.get('GIDClientID') and not info.get('GIDServerClientID') and not info.get('TechnicalGoogleAIServiceURL'), 'Unreleased online configuration')
require(any('io.github.itsmebablu.dwalkscan.project' in x.get('LSItemContentTypes', []) for x in info.get('CFBundleDocumentTypes', [])), 'Whole-project document registration missing; regenerate project')
require(len(info['UISupportedInterfaceOrientations~ipad']) == 4, "Archive requirement failed: len(info['UISupportedInterfaceOrientations~ipad']) == 4")
require(all((app / (language+'.lproj') / 'InfoPlist.strings').is_file() for language in ['en','de']), 'Localized camera/microphone descriptions absent')
require((app / 'ThirdPartyNotices.txt').is_file(), 'Open-source notices absent')
require((app / 'Assets.car').is_file(), 'Compiled icon/assets absent')
with (app / 'PrivacyInfo.xcprivacy').open('rb') as stream:
    privacy = plistlib.load(stream)
require(privacy['NSPrivacyTracking'] is False, "Archive requirement failed: privacy['NSPrivacyTracking'] is False")
require({x['NSPrivacyAccessedAPIType'] for x in privacy['NSPrivacyAccessedAPITypes']} >= {'NSPrivacyAccessedAPICategoryUserDefaults', 'NSPrivacyAccessedAPICategoryFileTimestamp', 'NSPrivacyAccessedAPICategoryDiskSpace'}, "Archive requirement failed: {x['NSPrivacyAccessedAPIType'] for x in privacy['NSPrivacyAccessedAPITypes']} >= {'NSPrivacyAccessedAPICategoryUserDefaults', 'NSPrivacyAccessedAPICategoryFileTimestamp', 'NSPrivacyAccessedAPICategoryDiskSpace'}")
require(list(app.rglob('GoogleSignIn*.bundle/PrivacyInfo.xcprivacy')), 'Google SDK privacy manifest missing')
require(not list(app.rglob('Sparkle.framework')), 'Mac updater must not ship in iOS app')
require((archive / 'dSYMs/dWalkScan.app.dSYM').is_dir(), 'Release symbols missing')
architectures = subprocess.check_output(['xcrun','lipo','-archs',str(app / 'dWalkScan')],text=True).strip()
require(architectures == 'arm64', architectures)
print(json.dumps({'status':'passed-offline-preflight','bundle':info['CFBundleIdentifier'],
    'version':info['CFBundleShortVersionString'],'build':info['CFBundleVersion'],
    'devices':['iPhone','iPad'],'minimumOS':info['MinimumOSVersion'],'architecture':architectures,
    'privacyManifests':len(list(app.rglob('PrivacyInfo.xcprivacy'))),
    'distributionValidation':'Not performed; requires approved Developer Program enrollment and signing'},indent=2))
