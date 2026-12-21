/**
  Copyright (c) 2024-2026, OCR Studio
  All rights reserved.
*/

#ifndef COCRSTUDIOSDK_C_OCR_STUDIO_IMAGE_SYSTEM_H_INCLUDED
#define COCRSTUDIOSDK_C_OCR_STUDIO_IMAGE_SYSTEM_H_INCLUDED

#include <cocrstudiosdk/c_ocr_studio_common.h>
#include <cocrstudiosdk/c_ocr_studio_image.h>

#ifdef __cplusplus
OPEN_EXTERN_C
#endif // __cplusplus

/**
 * Creates an image from an encoded file (JPEG, PNG, HEIC, ...) using the
 * mobile operating system's built-in image decoder, for formats the SDK
 * itself cannot decode (e.g. HEIC from a photo gallery).
 * The native side reads the file itself, so only the path crosses the API
 * boundary — encoded bytes are never copied into the caller's memory.
 *
 * Mobile only:
 *  - Android 11+ (API 30+): NDK AImageDecoder, resolved at runtime
 *  - iOS: ImageIO
 * On other platforms (Linux, Windows, macOS) and on older Android versions the
 * function does nothing and returns a non-zero code with a "not supported"
 * error message.
 *
 * The EXIF orientation is applied (RotateByNinety on iOS; natively by
 * AImageDecoder on Android). The resulting image owns its pixel data.
 */
OCR_STUDIO_SDK_DLL_EXPORT int COCRStudioSDKImageCreateFromSystemDecoderFile(
	COCRStudioSDKImage* out_image,
	const char* file_path,
	COCRStudioSDKErrorMessage* error_message);

#ifdef __cplusplus
CLOSE_EXTERN_C
#endif // __cplusplus

#endif // COCRSTUDIOSDK_C_OCR_STUDIO_IMAGE_SYSTEM_H_INCLUDED
