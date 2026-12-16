#pragma once

#include "MainPage.g.h"
#include <string>

namespace FlutterRunnerUwp
{
    // The whole app: one panel that shows the Flutter app full screen (docs/how-it-works.md).
    public ref class MainPage sealed
    {
    public:
        MainPage();

    private:
        void Start(int seconds, int script);
        std::string Remote(const std::string& path);
        bool started;
    };
}
