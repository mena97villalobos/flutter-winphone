#include <windows.h>
#include <d3d11_2.h>
#include <dxgi1_3.h>
#include <windows.ui.xaml.media.dxinterop.h>
#include <wrl/client.h>
#include <vector>
#include "FramePresenter.h"

using Microsoft::WRL::ComPtr;

static ComPtr<ID3D11Device> g_device;
static ComPtr<ID3D11DeviceContext> g_context;
static ComPtr<IDXGISwapChain1> g_swapChain;
static int g_width = 0;
static int g_height = 0;
static int g_frames = 0;
static float g_scale = 1;
static float g_renderScale = 1;
static void (*g_pointerSink)(int, int, int) = nullptr;
static std::wstring g_check = L"no frame was checked";

static std::wstring Hex(unsigned long value)
{
    wchar_t text[16];
    swprintf_s(text, L"0x%08lX", value);
    return text;
}

// Copies the back buffer to a staging texture and compares it with the frame Dart drew.
static void CheckBackBuffer(ID3D11Texture2D* backBuffer, const uint8_t* pixels, int rowBytes)
{
    D3D11_TEXTURE2D_DESC desc;
    backBuffer->GetDesc(&desc);
    desc.Usage = D3D11_USAGE_STAGING;
    desc.BindFlags = 0;
    desc.CPUAccessFlags = D3D11_CPU_ACCESS_READ;
    desc.MiscFlags = 0;
    ComPtr<ID3D11Texture2D> staging;
    HRESULT hr = g_device->CreateTexture2D(&desc, nullptr, &staging);
    if (FAILED(hr)) { g_check = L"staging texture failed, " + Hex(hr); return; }
    g_context->CopyResource(staging.Get(), backBuffer);
    D3D11_MAPPED_SUBRESOURCE mapped;
    hr = g_context->Map(staging.Get(), 0, D3D11_MAP_READ, 0, &mapped);
    if (FAILED(hr)) { g_check = L"Map failed, " + Hex(hr); return; }
    int wrong = 0;
    for (int y = 0; y < g_height; y++)
    {
        const uint32_t* row = reinterpret_cast<const uint32_t*>(static_cast<const uint8_t*>(mapped.pData) + y * mapped.RowPitch);
        const uint32_t* drawn = reinterpret_cast<const uint32_t*>(pixels + y * rowBytes);
        for (int x = 0; x < g_width; x++)
        {
            if (row[x] != drawn[x]) wrong++;
        }
    }
    g_context->Unmap(staging.Get(), 0);
    g_check = L"read back frame 10 from the GPU: " + std::to_wstring(g_width * g_height - wrong) + L" of " +
        std::to_wstring(g_width * g_height) + L" pixels match what Dart drew";
}

std::wstring FramePresenterCheck()
{
    return g_check + L", " + std::to_wstring(g_frames) + L" frames presented\n";
}

std::wstring FramePresenterInit(Windows::UI::Xaml::Controls::SwapChainPanel^ panel, int width, int height, bool fill)
{
    if (g_swapChain) return L"swap chain already set up";
    const D3D_FEATURE_LEVEL levels[] = {
        D3D_FEATURE_LEVEL_11_1, D3D_FEATURE_LEVEL_11_0, D3D_FEATURE_LEVEL_10_1,
        D3D_FEATURE_LEVEL_10_0, D3D_FEATURE_LEVEL_9_3, D3D_FEATURE_LEVEL_9_2, D3D_FEATURE_LEVEL_9_1 };
    D3D_FEATURE_LEVEL level = D3D_FEATURE_LEVEL_9_1;
    HRESULT hr = D3D11CreateDevice(nullptr, D3D_DRIVER_TYPE_HARDWARE, nullptr, D3D11_CREATE_DEVICE_BGRA_SUPPORT,
        levels, ARRAYSIZE(levels), D3D11_SDK_VERSION, &g_device, &level, &g_context);
    if (FAILED(hr)) return L"D3D11CreateDevice failed, " + Hex(hr);

    ComPtr<IDXGIDevice1> dxgiDevice;
    ComPtr<IDXGIAdapter> adapter;
    ComPtr<IDXGIFactory2> factory;
    hr = g_device.As(&dxgiDevice);
    if (SUCCEEDED(hr)) hr = dxgiDevice->GetAdapter(&adapter);
    if (SUCCEEDED(hr)) hr = adapter->GetParent(IID_PPV_ARGS(&factory));
    if (FAILED(hr)) return L"getting the DXGI factory failed, " + Hex(hr);
    dxgiDevice->SetMaximumFrameLatency(1);

    DXGI_SWAP_CHAIN_DESC1 desc = {};
    desc.Width = width;
    desc.Height = height;
    desc.Format = DXGI_FORMAT_B8G8R8A8_UNORM;
    desc.SampleDesc.Count = 1;
    desc.BufferUsage = DXGI_USAGE_RENDER_TARGET_OUTPUT;
    desc.BufferCount = 2;
    desc.SwapEffect = DXGI_SWAP_EFFECT_FLIP_SEQUENTIAL;
    desc.Scaling = DXGI_SCALING_STRETCH;
    desc.AlphaMode = DXGI_ALPHA_MODE_PREMULTIPLIED;
    hr = factory->CreateSwapChainForComposition(g_device.Get(), &desc, nullptr, &g_swapChain);
    if (FAILED(hr)) return L"CreateSwapChainForComposition failed, " + Hex(hr);

    ComPtr<ISwapChainPanelNative> native;
    hr = reinterpret_cast<IUnknown*>(panel)->QueryInterface(IID_PPV_ARGS(&native));
    if (SUCCEEDED(hr)) hr = native->SetSwapChain(g_swapChain.Get());
    if (FAILED(hr)) return L"SetSwapChain failed, " + Hex(hr);

    // A composition swap chain maps one pixel to one view pixel, so shrink it back to
    // physical pixels and size the panel to match.
    float scale = static_cast<float>(
        Windows::Graphics::Display::DisplayInformation::GetForCurrentView()->RawPixelsPerViewPixel);
    if (scale <= 0) scale = 1;
    scale *= g_renderScale;
    g_scale = scale;
    if (!fill)
    {
        panel->Width = width / scale;
        panel->Height = height / scale;
    }
    ComPtr<IDXGISwapChain2> swapChain2;
    if (SUCCEEDED(g_swapChain.As(&swapChain2)))
    {
        DXGI_MATRIX_3X2_F matrix = {};
        matrix._11 = 1.0f / scale;
        matrix._22 = 1.0f / scale;
        swapChain2->SetMatrixTransform(&matrix);
    }
    g_width = width;
    g_height = height;
    wchar_t text[128];
    swprintf_s(text, L"swap chain %dx%d, feature level %x.%x, %.2f physical pixels per view pixel",
        width, height, level >> 12, (level >> 8) & 0xf, scale);
    return text;
}

int FrameUpload(const uint32_t* pixels, int width, int height)
{
    return FrameUploadRows(pixels, width, height, width * 4, 1);
}

static ComPtr<ID3D11Texture2D> g_dynamic;
static ComPtr<ID3D11Texture2D> g_staging;
static ID3D11Texture2D* g_mapped = nullptr;
static D3D11_MAPPED_SUBRESOURCE g_mappedData;

static HRESULT MatchSize(int width, int height)
{
    if (width == g_width && height == g_height) return S_OK;
    HRESULT hr = g_swapChain->ResizeBuffers(2, width, height, DXGI_FORMAT_B8G8R8A8_UNORM, 0);
    if (FAILED(hr)) return hr;
    g_width = width;
    g_height = height;
    g_dynamic.Reset();
    g_staging.Reset();
    return S_OK;
}

static HRESULT MakeTexture(ComPtr<ID3D11Texture2D>& texture, bool staging)
{
    if (texture) return S_OK;
    ComPtr<ID3D11Texture2D> backBuffer;
    HRESULT hr = g_swapChain->GetBuffer(0, IID_PPV_ARGS(&backBuffer));
    if (FAILED(hr)) return hr;
    D3D11_TEXTURE2D_DESC desc;
    backBuffer->GetDesc(&desc);
    desc.Usage = staging ? D3D11_USAGE_STAGING : D3D11_USAGE_DYNAMIC;
    desc.BindFlags = staging ? 0 : D3D11_BIND_SHADER_RESOURCE;
    desc.CPUAccessFlags = staging ? D3D11_CPU_ACCESS_READ | D3D11_CPU_ACCESS_WRITE : D3D11_CPU_ACCESS_WRITE;
    desc.MiscFlags = 0;
    return g_device->CreateTexture2D(&desc, nullptr, &texture);
}

void* FrameBeginDraw(int width, int height, int method, int* rowBytes)
{
    if (!g_swapChain) return nullptr;
    // A frame the engine dropped after drawing leaves its texture mapped.
    if (g_mapped != nullptr) g_context->Unmap(g_mapped, 0);
    g_mapped = nullptr;
    if (FAILED(MatchSize(width, height))) return nullptr;
    ComPtr<ID3D11Texture2D>& texture = method == 4 ? g_staging : g_dynamic;
    if (FAILED(MakeTexture(texture, method == 4))) return nullptr;
    HRESULT hr = g_context->Map(texture.Get(), 0,
        method == 4 ? D3D11_MAP_READ_WRITE : D3D11_MAP_WRITE_DISCARD, 0, &g_mappedData);
    if (FAILED(hr)) return nullptr;
    g_mapped = texture.Get();
    *rowBytes = static_cast<int>(g_mappedData.RowPitch);
    return g_mappedData.pData;
}

int FrameEndDraw()
{
    if (g_mapped == nullptr) return 1;
    std::vector<uint8_t> check;
    if (g_frames + 1 == 10)
    {
        check.resize(static_cast<size_t>(g_width) * 4 * g_height);
        for (int y = 0; y < g_height; y++)
            memcpy(&check[static_cast<size_t>(y) * g_width * 4],
                static_cast<const uint8_t*>(g_mappedData.pData) + y * g_mappedData.RowPitch, g_width * 4);
    }
    g_context->Unmap(g_mapped, 0);
    ComPtr<ID3D11Texture2D> backBuffer;
    HRESULT hr = g_swapChain->GetBuffer(0, IID_PPV_ARGS(&backBuffer));
    if (FAILED(hr)) return hr;
    g_context->CopyResource(backBuffer.Get(), g_mapped);
    g_mapped = nullptr;
    if (++g_frames == 10) CheckBackBuffer(backBuffer.Get(), check.data(), g_width * 4);
    return S_OK;
}

int FrameUploadRows(const void* pixels, int width, int height, int rowBytes, int method)
{
    if (!g_swapChain) return 1;
    HRESULT hr = MatchSize(width, height);
    if (FAILED(hr)) return hr;
    ComPtr<ID3D11Texture2D> backBuffer;
    hr = g_swapChain->GetBuffer(0, IID_PPV_ARGS(&backBuffer));
    if (FAILED(hr)) return hr;
    const uint8_t* bytes = static_cast<const uint8_t*>(pixels);
    if (method == 2)
    {
        hr = MakeTexture(g_dynamic, false);
        if (FAILED(hr)) return hr;
        ID3D11Texture2D* dynamic = g_dynamic.Get();
        D3D11_MAPPED_SUBRESOURCE mapped;
        hr = g_context->Map(dynamic, 0, D3D11_MAP_WRITE_DISCARD, 0, &mapped);
        if (FAILED(hr)) return hr;
        uint8_t* target = static_cast<uint8_t*>(mapped.pData);
        if (static_cast<int>(mapped.RowPitch) == rowBytes && rowBytes == width * 4)
            memcpy(target, bytes, static_cast<size_t>(rowBytes) * height);
        else
            for (int y = 0; y < height; y++)
                memcpy(target + y * mapped.RowPitch, bytes + y * rowBytes, width * 4);
        g_context->Unmap(dynamic, 0);
        g_context->CopyResource(backBuffer.Get(), dynamic);
    }
    else
    {
        g_context->UpdateSubresource(backBuffer.Get(), 0, nullptr, pixels, rowBytes, 0);
    }
    if (++g_frames == 10) CheckBackBuffer(backBuffer.Get(), bytes, rowBytes);
    return S_OK;
}

int FrameFlip()
{
    if (!g_swapChain) return 1;
    return g_swapChain->Present(1, 0);
}

int FramePresent(const uint32_t* pixels, int width, int height)
{
    int hr = FrameUpload(pixels, width, height);
    return hr == S_OK ? FrameFlip() : hr;
}

void FramePresenterSetPointerSink(void (*sink)(int x, int y, int kind))
{
    g_pointerSink = sink;
}

float FramePresenterScale() { return g_scale; }
void FramePresenterSetRenderScale(float renderScale) { g_renderScale = renderScale > 0 && renderScale <= 1 ? renderScale : 1; }

void FramePresenterPointer(float viewX, float viewY, int kind)
{
    if (g_pointerSink != nullptr)
        g_pointerSink(static_cast<int>(viewX * g_scale), static_cast<int>(viewY * g_scale), kind);
}
