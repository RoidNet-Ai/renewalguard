# Fetch renewalguard AdMob app/unit IDs by exact name + platform and pin them in
# code/config. Logs show only last 4 digits. Secrets from env, never printed.
import os, json, urllib.request, urllib.parse, collections, pathlib, re, sys
NAMES={"renewalguard"}
data=urllib.parse.urlencode({"client_id":os.environ["ADMOB_CLIENT_ID"],"client_secret":os.environ["ADMOB_CLIENT_SECRET"],"refresh_token":os.environ["ADMOB_REFRESH_TOKEN"],"grant_type":"refresh_token"}).encode()
tok=json.load(urllib.request.urlopen("https://oauth2.googleapis.com/token",data=data))["access_token"]
def get(path):
 r=urllib.request.Request("https://admob.googleapis.com"+path,headers={"Authorization":"Bearer "+tok})
 return json.load(urllib.request.urlopen(r))
acc=get("/v1/accounts")["account"][0]["name"]
def listall(kind,key):
 out,page=[],""
 while True:
  q="?pageSize=1000"+(("&pageToken="+urllib.parse.quote(page)) if page else "")
  d=get(f"/v1/{acc}/{kind}{q}"); out+=d.get(key,[]); page=d.get("nextPageToken","")
  if not page: return out
apps=listall("apps","apps"); units=listall("adUnits","adUnits")
byapp=collections.defaultdict(list)
for u in units: byapp[u.get("appId")].append(u)
found={}
for a in apps:
 man=a.get("manualAppInfo") or {}; name=(a.get("displayName") or man.get("displayName") or "").strip()
 if name.lower() not in NAMES: continue
 if a.get("platform") in found: print("AMBIGUOUS",a.get("platform")); sys.exit(1)
 found[a.get("platform")]=a; print(f"FOUND {a.get('platform')} name={name!r} tail=...{a.get('appId','')[-4:]} approval={a.get('appApprovalState')}")
if set(found)!={"ANDROID","IOS"}: print("MISSING",sorted(set(found))); sys.exit(1)
fmt={"BANNER":"banner","INTERSTITIAL":"interstitial","REWARDED":"rewarded","NATIVE":"native","renewalguard_OPEN":"appOpen"}
ids={}
for platform,a in found.items():
 m={}
 for u in byapp.get(a["appId"],[]):
  k=fmt.get(u.get("adFormat"))
  if not k: print("UNKNOWN_FORMAT",platform,u.get("adFormat"),u.get("displayName"))
  if k:
   if k in m: print("AMBIGUOUS unit",platform,k); sys.exit(1)
   m[k]=u["adUnitId"]; print(f"UNIT {platform} {k} tail=...{u['adUnitId'][-4:]}")
 if set(m)!=set(fmt.values()): print("UNITS_INCOMPLETE",platform,sorted(m)); sys.exit(1)
 ids[platform]={"app":a["appId"],**m}
A,I=ids["ANDROID"],ids["IOS"]
content=f"""import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// AdMob ids pinned from the live AdMob records for renewalguard (Android and iOS,
/// five units each), fetched by CI by exact name and platform.
/// Dart-defines may override; release never uses a test id.
class AdConfig {{
  AdConfig._();
  static const String testPublisher = 'ca-app-pub-3940256099942544';
  static const bool proofMode = bool.fromEnvironment('ADMOB_PROOF') && !kReleaseMode;
  static const AdRequest nonPersonalized = AdRequest(nonPersonalizedAds: true);
  static const bool captureMode = bool.fromEnvironment('CAPTURE_MODE') && !kReleaseMode;
  static const String _pinnedAppAndroid = '{A["app"]}';
  static const String _pinnedAppIos = '{I["app"]}';
  static const String _pinnedBannerAndroid = '{A["banner"]}';
  static const String _pinnedBannerIos = '{I["banner"]}';
  static const String _pinnedInterAndroid = '{A["interstitial"]}';
  static const String _pinnedInterIos = '{I["interstitial"]}';
  static const String _pinnedOpenAndroid = '{A["appOpen"]}';
  static const String _pinnedOpenIos = '{I["appOpen"]}';
  static const String _pinnedNativeAndroid = '{A["native"]}';
  static const String _pinnedNativeIos = '{I["native"]}';
  static const String _pinnedRewardedAndroid = '{A["rewarded"]}';
  static const String _pinnedRewardedIos = '{I["rewarded"]}';
  static const String _envAppAndroid = String.fromEnvironment('ADMOB_renewalguard_ID_ANDROID');
  static const String _envAppIos = String.fromEnvironment('ADMOB_renewalguard_ID_IOS');
  static const String _envBannerAndroid = String.fromEnvironment('ADMOB_BANNER_ANDROID');
  static const String _envBannerIos = String.fromEnvironment('ADMOB_BANNER_IOS');
  static const String _envInterAndroid = String.fromEnvironment('ADMOB_INTERSTITIAL_ANDROID');
  static const String _envInterIos = String.fromEnvironment('ADMOB_INTERSTITIAL_IOS');
  static const String _envOpenAndroid = String.fromEnvironment('ADMOB_renewalguard_OPEN_ANDROID');
  static const String _envOpenIos = String.fromEnvironment('ADMOB_renewalguard_OPEN_IOS');
  static const String _envNativeAndroid = String.fromEnvironment('ADMOB_NATIVE_ANDROID');
  static const String _envNativeIos = String.fromEnvironment('ADMOB_NATIVE_IOS');
  static const String _envRewardedAndroid = String.fromEnvironment('ADMOB_REWARDED_ANDROID');
  static const String _envRewardedIos = String.fromEnvironment('ADMOB_REWARDED_IOS');
  static bool get isIos => defaultTargetPlatform == TargetPlatform.iOS;
  static String _real(String env,String pinned,String proof) =>
      proofMode ? proof : (env.isNotEmpty ? env : pinned);
  static String get appId => isIos
      ? _real(_envAppIos,_pinnedAppIos,'ca-app-pub-3940256099942544~1458002511')
      : _real(_envAppAndroid,_pinnedAppAndroid,'ca-app-pub-3940256099942544~3347511713');
  static String get bannerUnitId => isIos
      ? _real(_envBannerIos,_pinnedBannerIos,'ca-app-pub-3940256099942544/2934735716')
      : _real(_envBannerAndroid,_pinnedBannerAndroid,'ca-app-pub-3940256099942544/6300978111');
  static String get interstitialUnitId => isIos
      ? _real(_envInterIos,_pinnedInterIos,'ca-app-pub-3940256099942544/4411468910')
      : _real(_envInterAndroid,_pinnedInterAndroid,'ca-app-pub-3940256099942544/1033173712');
  static String get appOpenUnitId => isIos
      ? _real(_envOpenIos,_pinnedOpenIos,'ca-app-pub-3940256099942544/5575463023')
      : _real(_envOpenAndroid,_pinnedOpenAndroid,'ca-app-pub-3940256099942544/9257395921');
  static String get nativeUnitId => isIos
      ? _real(_envNativeIos,_pinnedNativeIos,'ca-app-pub-3940256099942544/3986624511')
      : _real(_envNativeAndroid,_pinnedNativeAndroid,'ca-app-pub-3940256099942544/2247696110');
  static String get rewardedUnitId => isIos
      ? _real(_envRewardedIos,_pinnedRewardedIos,'ca-app-pub-3940256099942544/1712485313')
      : _real(_envRewardedAndroid,_pinnedRewardedAndroid,'ca-app-pub-3940256099942544/5224354917');
  static final RegExp _shape = RegExp(r'^ca-app-pub-\\d{{16}}[~/]\\d+$');
  static bool isUsable(String id) =>
      _shape.hasMatch(id) && (proofMode || !id.startsWith(testPublisher));
  static bool get isConfigured => !captureMode &&
      isUsable(appId) && isUsable(bannerUnitId) &&
      isUsable(interstitialUnitId) && isUsable(appOpenUnitId) &&
      isUsable(nativeUnitId) && isUsable(rewardedUnitId);
}}
"""
pathlib.Path("lib/core/ads/ad_config.dart").write_text(content)
g=pathlib.Path("android/app/build.gradle.kts"); t=g.read_text()
if "pinnedAdmobAppId" in t:
 t=re.sub(r'val pinnedAdmobAppId = "[^"]*"',f'val pinnedAdmobAppId = "{A["app"]}"',t)
else:
 t=t.replace("val admobAppId: String =",f'val pinnedAdmobAppId = "{A["app"]}"\nval admobAppId: String = pinnedAdmobAppId.takeIf {{ System.getenv("ALLOW_TEST_ADMOB") != "true" }} ?:')
g.write_text(t)
rel=pathlib.Path("ios/Flutter/Release.xcconfig"); t=rel.read_text()
t=re.sub(r"ADMOB_renewalguard_ID_IOS=.*",f'ADMOB_renewalguard_ID_IOS={I["app"]}',t) if "ADMOB_renewalguard_ID_IOS=" in t else t.rstrip()+f'\nADMOB_renewalguard_ID_IOS={I["app"]}\n'
rel.write_text(t)
print("PINNED units=5+5 android_tail=...%s ios_tail=...%s"%(A["app"][-4:],I["app"][-4:]))
