/*
 * snixembed segfaults when a tray app quits while a menu call is still pending (Zalo's "Quit").
 * libdbusmenu-gtk 18.10 connects its client's "root-changed" to the menu and never disconnects
 * it in dispose(), so a client that outlives the menu calls into freed memory.
 * This ties that one handler to the menu's lifetime. Preload into snixembed only.
 *
 * Build: gcc -shared -fPIC -O2 -o fix.so fix.c $(pkg-config --cflags --libs gobject-2.0)
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <string.h>
#include <glib-object.h>

typedef gulong (*connect_fn)(gpointer, const gchar *, GCallback, gpointer, GClosureNotify, GConnectFlags);

gulong g_signal_connect_data(gpointer instance, const gchar *signal, GCallback handler,
                             gpointer data, GClosureNotify notify, GConnectFlags flags)
{
    static connect_fn real;
    if (!real)
        real = (connect_fn)dlsym(RTLD_NEXT, "g_signal_connect_data");

    if (!notify && strcmp(signal, "root-changed") == 0 &&
        strcmp(G_OBJECT_TYPE_NAME(instance), "DbusmenuGtkClient") == 0 && G_IS_OBJECT(data)) {
        if (g_getenv("SNIXEMBED_FIX_DEBUG"))
            g_printerr("snixembed-fix: tied root-changed to its menu\n");
        return g_signal_connect_object(instance, signal, handler, data, flags);
    }
    return real(instance, signal, handler, data, notify, flags);
}
