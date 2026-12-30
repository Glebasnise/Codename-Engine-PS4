// PNG loading for Lime through stb_image (public domain).
#include <graphics/format/PNG.h>
#include <graphics/ImageBuffer.h>
#include <string.h>
#include <stddef.h>

#define STBI_ONLY_PNG
#define STB_IMAGE_STATIC
#define STB_IMAGE_IMPLEMENTATION
#include "stb_image.h"

namespace lime {

    bool PNG::Decode (Resource* resource, ImageBuffer* imageBuffer, bool decodeData) {
        int w = 0;
        int h = 0;
        int comp = 0;

        stbi_uc* pixels = resource->path
            ? stbi_load (resource->path, &w, &h, &comp, 4)
            : stbi_load_from_memory (
                resource->data->b,
                resource->data->length,
                &w,
                &h,
                &comp,
                4
            );

        if (!pixels) {
            return false;
        }

        if (w <= 0 || h <= 0) {
            stbi_image_free (pixels);
            return false;
        }

        const size_t pixelCount = (size_t)w * (size_t)h;
        const size_t byteCount = pixelCount * 4;

        // Detect real transparency from the decoded RGBA pixels.
        imageBuffer->transparent = false;

        for (size_t i = 0; i < pixelCount; ++i) {
            if (pixels[i * 4 + 3] != 255) {
                imageBuffer->transparent = true;
                break;
            }
        }

        if (decodeData) {
            // Allocate the destination buffer safely for native decoding.
            if (!imageBuffer->ResizeForDecode (w, h, 32)) {
                stbi_image_free (pixels);
                return false;
            }

            memcpy (
                imageBuffer->data->buffer->b,
                pixels,
                byteCount
            );
        } else {
            imageBuffer->width = w;
            imageBuffer->height = h;
        }

        stbi_image_free (pixels);
        return true;
    }

    bool PNG::Encode (ImageBuffer*, Bytes*) {
        return false;
    }

}



