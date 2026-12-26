// Builds the compiled project file (.4DZ) with the settings that Scripts/build.sh writes.
BUILD APPLICATION(File("/PACKAGE/Settings/buildApp.4DSettings").platformPath)
File("/PACKAGE/build-result.json").setText(JSON Stringify({success: OK=1}))
QUIT 4D
