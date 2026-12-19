#
# © 2026-present Godot Mobile Plugins (https://github.com/godot-mobile-plugins)
#

# Checks how the Deeplink node behaves when the mobile (Android/iOS) part of the plugin is
# missing, as on a desktop build: it must report the missing singleton and fail safely. The tests
# run on a Godot editor build, like a project run from the editor, so the missing singleton is
# reported as a warning; exported builds report it as an error.
extends IntegrationTest

const SINGLETON_NAME: String = "DeeplinkPlugin"
const NOT_INITIALIZED_ERROR: String = "%s plugin not initialized" % SINGLETON_NAME

var _node: Deeplink


func before_each() -> void:
	_node = Deeplink.new()


func after_each() -> void:
	if is_instance_valid(_node):
		_node.free()
	_node = null


func test_native_singleton_is_not_available() -> void:
	assert_false(Engine.has_singleton(SINGLETON_NAME), "no native plugin is expected in headless desktop Godot")


func test_ready_warns_about_missing_singleton() -> void:
	tree.root.add_child(_node)
	await wait_frames()
	expect_warning("%s singleton not found!" % SINGLETON_NAME)


func test_initialize_fails_safely() -> void:
	tree.root.add_child(_node)
	await wait_frames()
	expect_warning("singleton not found")
	assert_eq(_node.initialize(), OK)
	expect_error(NOT_INITIALIZED_ERROR)


func test_link_getters_return_empty_strings() -> void:
	tree.root.add_child(_node)
	await wait_frames()
	expect_warning("singleton not found")
	assert_eq(_node.get_link_url(), "")
	assert_eq(_node.get_link_scheme(), "")
	assert_eq(_node.get_link_host(), "")
	assert_eq(_node.get_link_path(), "")
	expect_error(NOT_INITIALIZED_ERROR, 4)


func test_is_domain_associated_returns_false() -> void:
	tree.root.add_child(_node)
	await wait_frames()
	expect_warning("singleton not found")
	assert_false(_node.is_domain_associated("example.com"))
	expect_error(NOT_INITIALIZED_ERROR)


func test_platform_calls_fail_safely() -> void:
	tree.root.add_child(_node)
	await wait_frames()
	expect_warning("singleton not found")
	_node.navigate_to_open_by_default_settings()
	_node.clear_data()
	expect_error(NOT_INITIALIZED_ERROR, 2)


func test_all_platforms_enabled_by_default() -> void:
	assert_true(_node.is_platform_enabled(Deeplink.Platform.Android), "Android must be enabled by default")
	assert_true(_node.is_platform_enabled(Deeplink.Platform.iOS), "iOS must be enabled by default")


func test_deeplink_received_signal_is_declared() -> void:
	assert_true(_node.has_signal("deeplink_received"), "deeplink_received signal must exist")
	var __args: Array = []
	for __signal in _node.get_signal_list():
		if __signal.name == "deeplink_received":
			__args = __signal.args
	assert_eq(__args.size(), 1, "deeplink_received must have one argument")
	if __args.size() == 1:
		assert_eq(__args[0].type, TYPE_OBJECT, "deeplink_received argument must be an Object (DeeplinkUrl)")
