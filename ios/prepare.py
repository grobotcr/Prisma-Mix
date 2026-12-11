from pathlib import Path
import plistlib, shutil
root=Path(__file__).resolve().parent
web=root/'PrismaMix/Web'
web.mkdir(parents=True,exist_ok=True)
for name in ['index.html','style.css','app.js','studio.js','graphs.js','autoeq.js','compat.js','params.js','presets.js','autogain.js','fxdefs.js','wingfx.js','console.js']:
 shutil.copyfile(root.parent/'dist'/name,web/name)
p=web/'index.html';p.write_text(p.read_text().replace('</body>','<script src="native.js"></script></body>'))
shutil.copyfile(root/'native.js',web/'native.js')
info={'CFBundleDevelopmentRegion':'es','CFBundleDisplayName':'PRISMA MIX','CFBundleExecutable':'$(EXECUTABLE_NAME)','CFBundleIdentifier':'$(PRODUCT_BUNDLE_IDENTIFIER)','CFBundleInfoDictionaryVersion':'6.0','CFBundleName':'$(PRODUCT_NAME)','CFBundlePackageType':'APPL','CFBundleShortVersionString':'1.3.0','CFBundleVersion':'13','LSRequiresIPhoneOS':True,'UILaunchStoryboardName':'LaunchScreen','UISupportedInterfaceOrientations':['UIInterfaceOrientationPortrait','UIInterfaceOrientationLandscapeLeft','UIInterfaceOrientationLandscapeRight'],'UISupportedInterfaceOrientations~ipad':['UIInterfaceOrientationPortrait','UIInterfaceOrientationPortraitUpsideDown','UIInterfaceOrientationLandscapeLeft','UIInterfaceOrientationLandscapeRight'],'NSLocalNetworkUsageDescription':'PRISMA MIX necesita comunicarse con tu consola X32, WING o XR18 en la red Wi-Fi local.'}
(root/'PrismaMix/Info.plist').write_bytes(plistlib.dumps(info))
# Small, dependency-free Xcode project. Folder resource preserves Web paths.
ids={k:f'{i:024X}' for i,k in enumerate(['project','main','products','target','product','sources','resources','frameworks','projectConfigs','targetConfigs','debugP','releaseP','debugT','releaseT','app','mixer','web','appBuild','mixerBuild','webBuild','launch','launchBuild'],1)}
def i(k):return ids[k]
objects=[]
def obj(k,v):objects.append(i(k)+' = {'+v+'};')
obj('project',f'isa = PBXProject; attributes = {{ LastUpgradeCheck = 1500; }}; buildConfigurationList = {i("projectConfigs")}; compatibilityVersion = "Xcode 14.0"; developmentRegion = es; knownRegions = (es, Base); mainGroup = {i("main")}; productRefGroup = {i("products")}; projectDirPath = ""; projectRoot = ""; targets = ({i("target")});')
obj('main',f'isa = PBXGroup; children = ({i("app")},{i("mixer")},{i("web")},{i("launch")},{i("products")}); sourceTree = "<group>";')
obj('products',f'isa = PBXGroup; children = ({i("product")}); name = Products; sourceTree = "<group>";')
obj('product','isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = PrismaMix.app; sourceTree = BUILT_PRODUCTS_DIR;')
for k,path,typ in [('app','PrismaMix/App.swift','sourcecode.swift'),('mixer','PrismaMix/NativeMixer.swift','sourcecode.swift'),('web','PrismaMix/Web','folder'),('launch','PrismaMix/LaunchScreen.storyboard','file.storyboard')]:
 obj(k,f'isa = PBXFileReference; lastKnownFileType = {typ}; path = {path}; sourceTree = "<group>";')
 obj(k+'Build',f'isa = PBXBuildFile; fileRef = {i(k)};')
for k,typ,files in [('sources','PBXSourcesBuildPhase',['appBuild','mixerBuild']),('resources','PBXResourcesBuildPhase',['webBuild','launchBuild']),('frameworks','PBXFrameworksBuildPhase',[])]:
 obj(k,f'isa = {typ}; buildActionMask = 2147483647; files = ('+','.join(i(f) for f in files)+'); runOnlyForDeploymentPostprocessing = 0;')
obj('target',f'isa = PBXNativeTarget; buildConfigurationList = {i("targetConfigs")}; buildPhases = ({i("sources")},{i("frameworks")},{i("resources")}); buildRules = (); dependencies = (); name = PrismaMix; productName = PrismaMix; productReference = {i("product")}; productType = "com.apple.product-type.application";')
for label,a,b in [('projectConfigs','debugP','releaseP'),('targetConfigs','debugT','releaseT')]:
 obj(label,f'isa = XCConfigurationList; buildConfigurations = ({i(a)},{i(b)}); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;')
for k,name in [('debugP','Debug'),('releaseP','Release')]:obj(k,f'isa = XCBuildConfiguration; name = {name}; buildSettings = {{ SDKROOT = iphoneos; IPHONEOS_DEPLOYMENT_TARGET = 12.0; CLANG_ENABLE_MODULES = YES; }};')
for k,name in [('debugT','Debug'),('releaseT','Release')]:obj(k,f'isa = XCBuildConfiguration; name = {name}; buildSettings = {{ PRODUCT_BUNDLE_IDENTIFIER = com.gabo.prismamix; PRODUCT_NAME = "$(TARGET_NAME)"; INFOPLIST_FILE = PrismaMix/Info.plist; SWIFT_VERSION = 5.0; TARGETED_DEVICE_FAMILY = "1,2"; IPHONEOS_DEPLOYMENT_TARGET = 12.0; CODE_SIGN_STYLE = Automatic; SWIFT_OPTIMIZATION_LEVEL = "'+('-Onone' if name=='Debug' else '-O')+'"; };')
(root/'PrismaMix.xcodeproj/project.pbxproj').write_text('// !$*UTF8*$!\n{archiveVersion = 1; classes = {}; objectVersion = 56; objects = {\n'+'\n'.join(objects)+'\n}; rootObject = '+i('project')+';}\n')
