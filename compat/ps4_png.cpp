// PNG loading for Lime through stb_image (public domain).
#include <graphics/format/PNG.h>
#include <string.h>
#define STBI_ONLY_PNG
#define STB_IMAGE_STATIC
#define STB_IMAGE_IMPLEMENTATION
#include "stb_image.h"

namespace lime {
    bool PNG::Decode (Resource* resource, ImageBuffer* imageBuffer, bool decodeData) {
        int w = 0, h = 0, comp = 0;
        stbi_uc* pixels = resource->path ? stbi_load (resource->path, &w, &h, &comp, 4)
            : stbi_load_from_memory (resource->data->b, resource->data->length, &w, &h, &comp, 4);
        if (!pixels) return false;
        if (decodeData) {
            imageBuffer->Resize (w, h, 32);
            memcpy (imageBuffer->data->buffer->b, pixels, (size_t)w * h * 4);
        } else {
            imageBuffer->width = w;
            imageBuffer->height = h;
        }
        stbi_image_free (pixels);
        return true;
    }
    bool PNG::Encode (ImageBuffer*, Bytes*) { return false; }
}
