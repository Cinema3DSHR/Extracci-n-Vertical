/* Lo que el motor (Godot 4.7.2) pide y Android 6 no trae. Con esto adentro del APK, el juego se instala y arranca desde Android 6 (API 23) en vez de 7:
 *  - la cámara (libcamera2ndk y AImage*, de Android 7): el juego no la usa, así que alcanza con que existan y contesten que no hay;
 *  - cinco cosas de la biblioteca del sistema que aparecieron en Android 7. En los teléfonos nuevos se usa la del sistema;
 *  - una red para los hilos: si uno le habló a Java y termina sin despedirse, Android 6 mata el juego («Native thread exited without calling DetachCurrentThread»).
 *    El motor lo tiene anotado como pendiente (platform/android/thread_jandroid.cpp). Acá, y sólo en Android 6, el hilo se despide solo al terminar.
 * Lo compila y lo mete tools/android/preparar.py. */
#include <android/log.h>
#include <dlfcn.h>
#include <jni.h>
#include <pthread.h>
#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#include <sys/system_properties.h>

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

static JavaVM *maq;
static struct JNIInvokeInterface tabla;
static jint (*atar)(JavaVM *, JNIEnv **, void *);
static pthread_key_t llave;
static void despedir(void *desde) {
	JNIEnv *e = 0;
	if ((*maq)->GetEnv(maq, (void **)&e, JNI_VERSION_1_6) != JNI_OK) return;          /* ya se había despedido */
	Dl_info i = {0};
	dladdr(desde, &i);
	__android_log_print(ANDROID_LOG_INFO, "antiguos", "un hilo termina sin despedirse: lo hago por el (atado desde %s +0x%lx)", i.dli_fname ? i.dli_fname : "?", (unsigned long)((char *)desde - (char *)i.dli_fbase));
	(*maq)->DetachCurrentThread(maq);
}
static jint atar_y_anotar(JavaVM *v, JNIEnv **e, void *x) {
	jint r = atar(v, e, x);
	if (r == JNI_OK) pthread_setspecific(llave, __builtin_return_address(0));
	return r;
}
__attribute__((constructor)) static void red_de_hilos(void) {
	char b[PROP_VALUE_MAX] = "";
	__system_property_get("ro.build.version.sdk", b);
	if (atoi(b) >= 24) return;
	void *art = dlopen("libart.so", RTLD_NOW);
	jint (*cuales)(JavaVM **, jsize, jsize *) = art ? (jint (*)(JavaVM **, jsize, jsize *))dlsym(art, "JNI_GetCreatedJavaVMs") : 0;
	jsize n = 0;
	if (!cuales || cuales(&maq, 1, &n) != JNI_OK || n < 1 || pthread_key_create(&llave, despedir)) return;
	tabla = **maq;
	atar = tabla.AttachCurrentThread;
	tabla.AttachCurrentThread = atar_y_anotar;
	*maq = &tabla;
	__android_log_print(ANDROID_LOG_INFO, "antiguos", "red de hilos puesta");
}
