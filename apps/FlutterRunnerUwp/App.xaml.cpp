#include "pch.h"
#include "MainPage.xaml.h"

using namespace FlutterRunnerUwp;
using namespace Windows::UI::Xaml;

App::App()
{
    InitializeComponent();
}

void App::OnLaunched(Windows::ApplicationModel::Activation::LaunchActivatedEventArgs^ e)
{
    (void)e;
    if (Window::Current->Content == nullptr) Window::Current->Content = ref new MainPage();
    Window::Current->Activate();
}
