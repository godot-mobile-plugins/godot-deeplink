#
# © 2024-present https://github.com/cengiz-pz
#

@tool
extends EditorPlugin

const PLUGIN_NAME: String = "@pluginName@"
const ANDROID_DEPENDENCIES: Array = [ @androidDependencies@ ]
const IOS_PLATFORM_VERSION: String = "@iosPlatformVersion@"
const IOS_FRAMEWORKS: Array = [ @iosFrameworks@ ]
const IOS_EMBEDDED_FRAMEWORKS: Array = [ @iosEmbeddedFrameworks@ ]
const IOS_LINKER_FLAGS: Array = [ @iosLinkerFlags@ ]
const IOS_BUNDLE_FILES: Array = [ @iosBundleFiles@ ]
const SPM_DEPENDENCIES: Array = [ @spmDependencies@ ]
const GMP_MENU_PLUGIN_CFG: String = "res://addons/GMPShared/menu/plugin.cfg"

var android_export_plugin: AndroidExportPlugin
var ios_export_plugin: IosExportPlugin


func _enter_tree() -> void:
	android_export_plugin = AndroidExportPlugin.new()
	add_export_plugin(android_export_plugin)
	ios_export_plugin = IosExportPlugin.new()
	add_export_plugin(ios_export_plugin)


func _enable_plugin() -> void:
	# Enable the bundled GMP Menu together with this plugin
	if FileAccess.file_exists(GMP_MENU_PLUGIN_CFG) and not EditorInterface.is_plugin_enabled(GMP_MENU_PLUGIN_CFG):
		EditorInterface.set_plugin_enabled(GMP_MENU_PLUGIN_CFG, true)


func _exit_tree() -> void:
	remove_export_plugin(android_export_plugin)
	android_export_plugin = null
	remove_export_plugin(ios_export_plugin)
	ios_export_plugin = null


class AndroidExportPlugin extends EditorExportPlugin:
	var _export_config: DeeplinkExportConfig

	const DEEPLINK_ACTIVITY_FORMAT = """
		<activity
			android:name="@activityClass@"
			android:theme="@android:style/Theme.Translucent.NoTitleBar.Fullscreen"
			android:excludeFromRecents="true"
			android:launchMode="singleTask"
			android:exported="true"
			android:noHistory="true">

			%s
		</activity>
"""

	const DEEPLINK_INTENT_FILTER_FORMAT = """
			<intent-filter android:label="%s" %s>
				<action android:name="android.intent.action.VIEW" />
				%s
				%s
				<data android:scheme="%s"
					android:host="%s"
					android:pathPrefix="%s" />
			</intent-filter>
"""

	const DEEPLINK_INTENT_FILTER_WITHOUT_HOST_FORMAT = """
			<intent-filter android:label="%s" %s>
				<action android:name="android.intent.action.VIEW" />
				%s
				%s
				<data android:scheme="%s"
					android:pathPrefix="%s" />
			</intent-filter>
"""

	const DEEPLINK_INTENT_FILTER_AUTO_VERIFY_PROPERTY = "android:autoVerify=\"true\""
	const DEEPLINK_INTENT_FILTER_DEFAULT_CATEGORY = "<category android:name=\"android.intent.category.DEFAULT\" />"
	const DEEPLINK_INTENT_FILTER_BROWSABLE_CATEGORY = "<category android:name=\"android.intent.category.BROWSABLE\" />"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid


	func _get_android_libraries(_platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		if debug:
			return PackedStringArray(["%s/bin/debug/%s-debug.aar" % [PLUGIN_NAME, PLUGIN_NAME]])

		return PackedStringArray(["%s/bin/release/%s-release.aar" % [PLUGIN_NAME, PLUGIN_NAME]])


	func _get_name() -> String:
		return PLUGIN_NAME


	func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String,
			_flags: int) -> void:
		_export_config = DeeplinkExportConfig.new()
		if not _export_config.export_config_file_exists() or _export_config.load_export_config_from_file() != OK:
			_export_config.load_export_config_from_node(Deeplink.Platform.Android)


	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(ANDROID_DEPENDENCIES)


	func _get_android_manifest_application_element_contents(_platform: EditorExportPlatform, _debug: bool) -> String:
		var __filters: String = ""

		for __config in _export_config.deeplinks:
			if __config.host.is_empty():
				__filters += DEEPLINK_INTENT_FILTER_WITHOUT_HOST_FORMAT % [
							__config.label,
							DEEPLINK_INTENT_FILTER_AUTO_VERIFY_PROPERTY if __config.is_auto_verify else "",
							DEEPLINK_INTENT_FILTER_DEFAULT_CATEGORY if __config.is_default else "",
							DEEPLINK_INTENT_FILTER_BROWSABLE_CATEGORY if __config.is_browsable else "",
							__config.scheme,
							__config.path_prefix
						]
			else:
				__filters += DEEPLINK_INTENT_FILTER_FORMAT % [
							__config.label,
							DEEPLINK_INTENT_FILTER_AUTO_VERIFY_PROPERTY if __config.is_auto_verify else "",
							DEEPLINK_INTENT_FILTER_DEFAULT_CATEGORY if __config.is_default else "",
							DEEPLINK_INTENT_FILTER_BROWSABLE_CATEGORY if __config.is_browsable else "",
							__config.scheme,
							__config.host,
							__config.path_prefix
						]

		return DEEPLINK_ACTIVITY_FORMAT % __filters


class IosExportPlugin extends EditorExportPlugin:
	var _spm_dependencies: Array[SpmDependency] = []
	var _export_path: String
	var _export_config: DeeplinkExportConfig

	const ENTITLEMENTS_FILE_HEADER := """<?xml version="1.0" encoding="UTF-8"?>
	<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
	<plist version="1.0">
	<dict>
		<key>com.apple.developer.associated-domains</key>
		<array>\n"""

	const ENTITLEMENTS_FILE_FOOTER := """\t\t</array>
	</dict>
	</plist>\n"""
	const EXPORT_FILE_SUFFIX := ".ipa"
	const ENTITLEMENTS_ARRAY_ITEM := "\t\t\t<string>applinks:%s</string>"

	const UNIVERSAL_LINK_SCHEMES := ["http", "https"]

	const CUSTOM_SCHEME_PLIST_ENTRY := """
	<key>CFBundleURLTypes</key>
	<array>
		<dict>
			<key>CFBundleURLName</key>
			<string>%s</string>
			<key>CFBundleURLSchemes</key>
			<array>%s
			</array>
		</dict>
	</array>
	"""

	const CUSTOM_SCHEME_ARRAY_ITEM := "\n\t\t\t\t<string>%s</string>"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformIOS


	func _get_name() -> String:
		return PLUGIN_NAME


	func _export_begin(_features: PackedStringArray, _is_debug: bool, path: String,
			_flags: int) -> void:
		# Expand manually-passed res:// or user:// paths to absolute paths
		_export_path = ProjectSettings.globalize_path(path)

		if _supports_platform(get_export_platform()):
			for __framework in IOS_FRAMEWORKS:
				add_apple_embedded_platform_framework(__framework)

			for __framework in IOS_EMBEDDED_FRAMEWORKS:
				add_apple_embedded_platform_embedded_framework(__framework)

			for __flag in IOS_LINKER_FLAGS:
				add_apple_embedded_platform_linker_flags(__flag)

			for __bundle_file in IOS_BUNDLE_FILES:
				add_apple_embedded_platform_bundle_file(__bundle_file)

			_spm_dependencies.clear()
			for __spm_dep in SPM_DEPENDENCIES:
				_spm_dependencies.append(SpmDependency.new(__spm_dep))
			_spm_dependencies.append_array(_get_extra_dependencies())

			if _spm_dependencies.is_empty():
				GmpLogger.log_info("No SPM dependencies to add. Skipping.")
			else:
				GmpLogger.log_info("Adding %d SPM dependencies." % _spm_dependencies.size())
				for __spm_dep: SpmDependency in _spm_dependencies:
					add_apple_embedded_platform_spm_package(__spm_dep.get_url(),
							__spm_dep.get_version(),
							PackedStringArray(__spm_dep.get_products()))
					GmpLogger.log_info("Added SPM dependency %s" % __spm_dep.format_to_string())

			_export_config = DeeplinkExportConfig.new()
			if not _export_config.export_config_file_exists() or _export_config.load_export_config_from_file() != OK:
				_export_config.load_export_config_from_node(Deeplink.Platform.iOS)

			# Compile a list of configured custom schemes
			var __custom_schemes: String = ""
			for __config in _export_config.deeplinks:
				if __config.scheme.to_lower() not in UNIVERSAL_LINK_SCHEMES:
					__custom_schemes += CUSTOM_SCHEME_ARRAY_ITEM % __config.scheme
					GmpLogger.info(PLUGIN_NAME, "Including custom scheme '%s'." % __config.scheme)

			# Add custom schemes to pList
			if not __custom_schemes.is_empty():
				var __entry := CUSTOM_SCHEME_PLIST_ENTRY % [get_option("application/bundle_identifier"), __custom_schemes]

				GmpLogger.info(PLUGIN_NAME, "Adding '%s' to plist." % __entry)

				add_apple_embedded_platform_plist_content(__entry)


	func _end_generate_apple_embedded_project(path: String, will_build_archive: bool) -> void:
		GmpLogger.info(PLUGIN_NAME, "Apple export project generated at: %s. Will build archive: %s"
				% [path, str(will_build_archive)])


	func _export_end() -> void:
		if _supports_platform(get_export_platform()):
			_regenerate_entitlements_file()


	func _get_extra_dependencies() -> Array[SpmDependency]:
		var __extra_dependencies:= [] as Array[SpmDependency]

		# Add any extra SPM dependencies here.

		return __extra_dependencies


	func _regenerate_entitlements_file() -> void:
		if _export_path:
			if _export_path.ends_with(EXPORT_FILE_SUFFIX):
				var __project_path := ProjectSettings.globalize_path("res://")
				GmpLogger.info(PLUGIN_NAME, "******** PROJECT PATH='%s'" % __project_path)
				var __directory_path: String

				# Non-relative export paths should already be globalized to an absolute path at this point
				if _export_path.is_absolute_path():
					__directory_path = _export_path.trim_suffix(EXPORT_FILE_SUFFIX).simplify_path()
				else:
					# Handle relative export path by combining it with the project path and simplifying
					var __p := "%s%s" % [__project_path, _export_path.trim_suffix(EXPORT_FILE_SUFFIX)]
					__directory_path = __p.simplify_path()

				if not DirAccess.dir_exists_absolute(__directory_path):
					GmpLogger.warn(PLUGIN_NAME, "Creating non-existent export directory '%s'" % __directory_path)
					DirAccess.make_dir_recursive_absolute(__directory_path)

				var __project_name := _get_project_name_from_path(__directory_path)
				var __file_path := "%s/%s.entitlements" % [__directory_path, __project_name]
				GmpLogger.info(PLUGIN_NAME, "******** ENTITLEMENTS FILE PATH='%s'" % __file_path)
				if FileAccess.file_exists(__file_path):
					DirAccess.remove_absolute(__file_path)
				var __file = FileAccess.open(__file_path, FileAccess.WRITE)
				if __file:
					__file.store_string(ENTITLEMENTS_FILE_HEADER)

					for __config in _export_config.deeplinks:
						# As opposed to Android, in iOS __config.scheme, __config.path_prefix are
						# configured on the server side for Universal Links (apple-app-site-association file)
						var __entitlement := ENTITLEMENTS_ARRAY_ITEM % __config.host

						GmpLogger.info(PLUGIN_NAME, "Adding entitlement '%s'" % __entitlement)

						__file.store_line(__entitlement)

					__file.store_string(ENTITLEMENTS_FILE_FOOTER)
					__file.close()
				else:
					GmpLogger.error(PLUGIN_NAME, "Couldn't open file '%s' for writing." % __file_path)
			else:
				GmpLogger.error(PLUGIN_NAME, "Unexpected export path '%s'" % _export_path)
		else:
			GmpLogger.error(PLUGIN_NAME, "Export path is not defined.")


	func _get_project_name_from_path(a_path: String) -> String:
		var __result = ""

		var __split = a_path.rsplit("/", false, 1)
		if __split.size() > 1:
			__result = __split[1]

		return __result
