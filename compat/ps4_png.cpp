// PNG loading for Lime through stb_image (public domain).

#include <graphics/format/PNG.h>
#include <graphics/ImageBuffer.h>

#include <limits.h>
#include <stddef.h>
#include <string.h>

#define STBI_ONLY_PNG
#define STB_IMAGE_STATIC
#define STB_IMAGE_IMPLEMENTATION
#include "stb_image.h"

namespace lime {

    bool PNG::Decode (
        Resource* resource,
        ImageBuffer* imageBuffer,
        bool decodeData
    ) {
        int width = 0;
        int height = 0;
        int sourceChannels = 0;

        stbi_uc* pixels = nullptr;

        if (resource->path) {
            pixels = stbi_load(
                resource->path,
                &width,
                &height,
                &sourceChannels,
                4
            );
        } else {
            if (!resource->data || !resource->data->b) {
                return false;
            }

            pixels = stbi_load_from_memory(
                resource->data->b,
                resource->data->length,
                &width,
                &height,
                &sourceChannels,
                4
            );
        }

        if (!pixels) {
            return false;
        }

        if (width <= 0 || height <= 0) {
            stbi_image_free(pixels);
            return false;
        }

        // ImageBuffer::Resize uses an int for the allocation size.
        // Reject dimensions that could overflow it.
        const long long byteCount64 =
            (long long)width * (long long)height * 4LL;

        if (byteCount64 <= 0 || byteCount64 > INT_MAX) {
            stbi_image_free(pixels);
            return false;
        }

        const size_t pixelCount =
            (size_t)width * (size_t)height;

        const size_t byteCount =
            (size_t)byteCount64;

        // stb_image returns RGBA because the requested channel count is 4.
        // Mark the image transparent only when at least one pixel has alpha.
        bool hasTransparency = false;

        for (size_t i = 0; i < pixelCount; ++i) {
            if (pixels[i * 4 + 3] != 255) {
                hasTransparency = true;
                break;
            }
        }

        imageBuffer->transparent = hasTransparency;
        imageBuffer->premultiplied = false;
        imageBuffer->format = RGBA32;
        imageBuffer->bitsPerPixel = 32;

        if (decodeData) {
            // Use Resize(), which exists in the Lime version pinned
            // by this repository. ResizeForDecode() is not available there.
            imageBuffer->Resize(width, height, 32);

            if (
                !imageBuffer->data ||
                !imageBuffer->data->buffer ||
                !imageBuffer->data->buffer->b
            ) {
                stbi_image_free(pixels);
                return false;
            }

            memcpy(
                imageBuffer->data->buffer->b,
                pixels,
                byteCount
            );
        } else {
            imageBuffer->width = width;
            imageBuffer->height = height;
        }

        stbi_image_free(pixels);
        return true;
    }


    bool PNG::Encode(ImageBuffer*, Bytes*) {
        return false;
    }

}
