#pragma once

#include <functional>
#include <string>

// lumia/install and its event channel lumia/install/progress, both with the JSON method codec
// (docs/how-it-works.md, "Installing packages"). install, selfUpdate, find and listSideloaded need
// the restricted packageManagement capability in the app's manifest and answer the error
// NO_CAPABILITY without it; launchFile, toDownloads and openFiles work in every app.
// Call OnInstallCall on the UI thread, since LaunchFileAsync needs it; reply may run on any thread.
void OnInstallCall(const std::string& method, Platform::String^ json, std::function<void(const std::string&)> reply);

// listen and cancel on lumia/install/progress. Any thread.
void OnInstallProgressCall(const std::string& method, std::function<void(const std::string&)> reply);
