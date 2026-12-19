//
// © 2024-present https://github.com/cengiz-pz
//

#import <Foundation/Foundation.h>

#import "deeplink_logger.h"
#import "deeplink_plugin.h"
#import "deeplink_plugin_bootstrap.h"

#import "core/config/engine.h"

// Hooking the iOS application delegate (Godot 4.8+):
// Plugins that need UIApplicationDelegate / UIWindowSceneDelegate callbacks register a
// service object with the engine's delegate. On Godot 4.8 the header and class were
// renamed; include "drivers/apple_embedded/godot_app_delegate_apple_embedded.h" and
// call [GDTAppDelegate addService:myService] (4.7 used "godot_app_delegate.h" and
// GDTApplicationDelegate). Register the service from the init function below.

DeeplinkPlugin *deeplink_plugin;

void deeplink_plugin_init() {
	os_log_debug(deeplink_log, "DeeplinkPlugin: Initializing plugin at timestamp: %f",
			[[NSDate date] timeIntervalSince1970]);
	deeplink_plugin = memnew(DeeplinkPlugin);
	Engine::get_singleton()->add_singleton(Engine::Singleton("DeeplinkPlugin", deeplink_plugin));
	os_log_debug(deeplink_log, "DeeplinkPlugin: Singleton registered");
}

void deeplink_plugin_deinit() {
	os_log_debug(deeplink_log, "DeeplinkPlugin: Deinitializing plugin");
	if (deeplink_plugin) {
		memdelete(deeplink_plugin);
		deeplink_plugin = nullptr;
	}
}
