/* Lo que el motor (Godot 4.7.2) pide y Android 6 no trae. Con esto adentro del APK, el juego se instala y arranca desde Android 6 (API 23) en vez de 7:
 *  - la cámara (libcamera2ndk y AImage*, de Android 7): el juego no la usa, así que alcanza con que existan y contesten que no hay;
 *  - cinco cosas de la biblioteca del sistema que aparecieron en Android 7. En los teléfonos nuevos se usa la del sistema.
 * Lo compila y lo mete tools/android/preparar.py. */
#include <dlfcn.h>
#include <stdio.h>
#include <stdint.h>

#define V __attribute__((visibility("default")))
#define NO(n) V int n(void) { return -10000; }          /* ACAMERA_ERROR_UNKNOWN / AMEDIA_ERROR_UNKNOWN */
#define NADA(n) V void *n(void) { return 0; }

NO(ACameraCaptureSession_setRepeatingRequest) NO(ACameraCaptureSession_stopRepeating) NO(ACameraDevice_close) NO(ACameraDevice_createCaptureRequest)
NO(ACameraDevice_createCaptureSession) NO(ACameraManager_getCameraCharacteristics) NO(ACameraManager_getCameraIdList) NO(ACameraManager_openCamera)
NO(ACameraMetadata_getConstEntry) NO(ACameraOutputTarget_create) NO(ACaptureRequest_addTarget) NO(ACaptureSessionOutputContainer_add)
NO(ACaptureSessionOutputContainer_create) NO(ACaptureSessionOutput_create) NO(AImageReader_acquireNextImage) NO(AImageReader_getWindow) NO(AImageReader_new)
NO(AImageReader_setImageListener) NO(AImage_getPlaneData) NO(AImage_getPlanePixelStride) NO(AImage_getPlaneRowStride)
NADA(ACameraManager_create) NADA(ACameraCaptureSession_close) NADA(ACameraManager_delete) NADA(ACameraManager_deleteCameraIdList) NADA(ACameraMetadata_free)
NADA(ACameraOutputTarget_free) NADA(ACaptureRequest_free) NADA(ACaptureSessionOutputContainer_free) NADA(ACaptureSessionOutput_free) NADA(AImageReader_delete)
NADA(AImage_delete)

V __attribute__((aligned(4))) const unsigned char cualquiera6[16] __asm__("in6addr_any") = {0};          /* «::», con otro nombre acá: en el sistema es un «static» */

static void *del_sistema(const char *n) {
	static void *c;
	if (!c) c = dlopen("libc.so", RTLD_NOW);
	return c ? dlsym(c, n) : 0;
}
V int fseeko64(FILE *f, int64_t a, int w) {
	static int (*s)(FILE *, int64_t, int);
	static int visto;
	if (!visto) { s = (int (*)(FILE *, int64_t, int))del_sistema("fseeko64"); visto = 1; }
	return s ? s(f, a, w) : fseeko(f, (off_t)a, w);
}
V int64_t ftello64(FILE *f) {
	static int64_t (*s)(FILE *);
	static int visto;
	if (!visto) { s = (int64_t (*)(FILE *))del_sistema("ftello64"); visto = 1; }
	return s ? s(f) : (int64_t)ftello(f);
}
V int fgetpos64(FILE *f, int64_t *p) { *p = ftello64(f); return *p < 0 ? -1 : 0; }
V int fsetpos64(FILE *f, const int64_t *p) { return fseeko64(f, *p, SEEK_SET); }
