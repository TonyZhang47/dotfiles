/* Reload ~/.config/gtk-3.0/gtk.css in a running GTK3 app.
 * Nemo reads that file once at start. Wallpaper colors land there, so
 * without this module the theme script had to kill Nemo and open it again.
 */
#include <gtk/gtk.h>

static GtkCssProvider *css_provider;
static GtkCssProvider *dark_provider;
static GFileMonitor *dir_monitor;
static guint reload_id;

static void drop_provider(GtkCssProvider **provider)
{
    GdkScreen *screen = gdk_screen_get_default();
    if (*provider == NULL)
        return;
    if (screen != NULL)
        gtk_style_context_remove_provider_for_screen(screen, GTK_STYLE_PROVIDER(*provider));
    g_clear_object(provider);
}

static void load_provider(GtkCssProvider **provider, const char *path, guint priority)
{
    GdkScreen *screen = gdk_screen_get_default();
    GFile *file;
    GError *error = NULL;

    drop_provider(provider);
    if (screen == NULL || !g_file_test(path, G_FILE_TEST_EXISTS))
        return;

    file = g_file_new_for_path(path);
    *provider = gtk_css_provider_new();
    gtk_style_context_add_provider_for_screen(screen, GTK_STYLE_PROVIDER(*provider), priority);
    gtk_css_provider_load_from_file(*provider, file, &error);
    if (error != NULL) {
        g_warning("cssreload: %s", error->message);
        g_error_free(error);
    }
    g_object_unref(file);
}

static gboolean reload_css(gpointer data)
{
    const gchar *config = g_get_user_config_dir();
    g_autofree gchar *css = g_build_filename(config, "gtk-3.0", "gtk.css", NULL);
    g_autofree gchar *dark = g_build_filename(config, "gtk-3.0", "gtk-dark.css", NULL);

    (void)data;
    reload_id = 0;
    load_provider(&css_provider, css, GTK_STYLE_PROVIDER_PRIORITY_USER + 1);
    load_provider(&dark_provider, dark, GTK_STYLE_PROVIDER_PRIORITY_USER + 2);
    return G_SOURCE_REMOVE;
}

static void queue_reload(GFileMonitor *monitor, GFile *file, GFile *other,
                         GFileMonitorEvent event, gpointer data)
{
    (void)monitor;
    (void)file;
    (void)other;
    (void)data;
    if (event != G_FILE_MONITOR_EVENT_CHANGED &&
        event != G_FILE_MONITOR_EVENT_CHANGES_DONE_HINT &&
        event != G_FILE_MONITOR_EVENT_CREATED &&
        event != G_FILE_MONITOR_EVENT_ATTRIBUTE_CHANGED)
        return;
    if (reload_id != 0)
        g_source_remove(reload_id);
    reload_id = g_timeout_add(80, reload_css, NULL);
}

__attribute__((visibility("default")))
void gtk_module_init(gint *argc, gchar ***argv)
{
    const gchar *config = g_get_user_config_dir();
    g_autofree gchar *dir_path = g_build_filename(config, "gtk-3.0", NULL);
    GFile *dir;

    (void)argc;
    (void)argv;
    dir = g_file_new_for_path(dir_path);
    dir_monitor = g_file_monitor_directory(dir, G_FILE_MONITOR_NONE, NULL, NULL);
    g_object_unref(dir);
    if (dir_monitor != NULL)
        g_signal_connect(dir_monitor, "changed", G_CALLBACK(queue_reload), NULL);
}
