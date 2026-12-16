#pragma once

#include <cstdint>
#include <string>

// Creates a Direct3D 11 swap chain of width by height pixels for the panel and
// sizes the panel to show it pixel for pixel. With `fill` the panel keeps the size its
// layout gives it, and the frames should match that size. Call on the UI thread.
std::wstring FramePresenterInit(Windows::UI::Xaml::Controls::SwapChainPanel^ panel, int width, int height, bool fill = false);

// Frames drawn at this fraction of the screen's resolution and stretched by the GPU. Call
// before FramePresenterInit.
void FramePresenterSetRenderScale(float renderScale);

// Frame pixels per view pixel, as the presenter maps touches.
float FramePresenterScale();

// Copies a BGRA frame into the back buffer and presents it on the next vsync.
// Returns the HRESULT, or 1 when there is no swap chain. Call from one thread only.
int FramePresent(const uint32_t* pixels, int width, int height);

// Whether frame 10 reached the GPU intact, and how many frames were presented.
std::wstring FramePresenterCheck();

// The two halves of FramePresent, for a raster thread that times them apart. FrameUpload
// resizes the swap chain when the frame size changes.
int FrameUpload(const uint32_t* pixels, int width, int height);
int FrameFlip();

// FrameUpload for rows rowBytes apart. Method 1 copies with UpdateSubresource; method 2 writes
// into a dynamic texture and has the GPU copy that into the back buffer.
int FrameUploadRows(const void* pixels, int width, int height, int rowBytes, int method);

// Maps a texture for the engine to draw the next frame into, so no CPU copy is needed:
// method 3 maps a dynamic texture, method 4 a staging texture the CPU can also read.
// Returns the pixels and their row pitch, or nullptr. FrameEndDraw unmaps the texture and
// has the GPU copy it into the back buffer.
void* FrameBeginDraw(int width, int height, int method, int* rowBytes);
int FrameEndDraw();

// Pointer events on the panel go to the sink in swap chain pixels: kind 0 down, 1 move, 2 up.
void FramePresenterSetPointerSink(void (*sink)(int x, int y, int kind));
void FramePresenterPointer(float viewX, float viewY, int kind);
