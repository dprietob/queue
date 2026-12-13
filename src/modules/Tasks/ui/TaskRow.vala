namespace Queue.Tasks {

    [GtkTemplate(ui = "/io/github/dprietob/queue/ui/task-row.ui")]
    public class TaskRow : Gtk.ListBoxRow
    {

        [GtkChild]
        private unowned Gtk.Box content_box;
        [GtkChild]
        private unowned Gtk.Image drag_handle;
        [GtkChild]
        private unowned Gtk.CheckButton check_button;
        [GtkChild]
        private unowned Gtk.Image priority_icon;
        [GtkChild]
        private unowned Gtk.Image important_icon;
        [GtkChild]
        private unowned Gtk.Image completed_icon;
        [GtkChild]
        private unowned Gtk.Label title_label;
        [GtkChild]
        private unowned Gtk.ToggleButton expand_button;
        [GtkChild]
        private unowned Gtk.Revealer description_revealer;
        [GtkChild]
        private unowned Gtk.Label description_label;
        [GtkChild]
        private unowned Gtk.MenuButton menu_button;
        [GtkChild]
        private unowned Gtk.Button edit_item;
        [GtkChild]
        private unowned Gtk.Button delete_item;

        private Gtk.CssProvider color_provider = new Gtk.CssProvider();

        public Task task { get; private set; }

        public signal void toggle_requested(Task task);
        public signal void edit_requested(Task task);
        public signal void delete_requested(Task task);
        // Emitted when a property that affects metrics, filters or ordering
        // changes, so the panel can refresh its sections.
        public signal void task_changed();

        public TaskRow (Task task)
        {
            this.task = task;

            check_button.active = task.done;
            refresh_title();
            refresh_description();
            refresh_completed();
            refresh_priority();
            refresh_color();
            important_icon.visible = task.important;

            content_box.get_style_context().add_provider(
                color_provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION);

            task.notify["done"].connect(on_task_done_changed);
            task.notify["completed_at"].connect(refresh_completed);
            task.notify["title"].connect(refresh_title);
            task.notify["description"].connect(refresh_description);
            task.notify["important"].connect(on_task_important_changed);
            task.notify["priority"].connect(on_task_priority_changed);
            task.notify["color"].connect(refresh_color);
            task.notify["subgroup_id"].connect(on_task_subgroup_changed);

            check_button.toggled.connect(() => {
                if (check_button.active != task.done) {
                    toggle_requested(task);
                }
            });
            expand_button.toggled.connect(() => {
                description_revealer.reveal_child = expand_button.active;
                expand_button.icon_name = expand_button.active
                    ? "pan-down-symbolic" : "pan-end-symbolic";
            });
            install_menu_actions();
        }

        // Hides the drag handle when manual ordering is not available.
        public void set_reorder_enabled(bool enabled)
        {
            drag_handle.visible = enabled;
        }

        private void install_menu_actions()
        {
            var actions = new SimpleActionGroup();

            var edit_action = new SimpleAction("edit", null);
            edit_action.activate.connect(() => edit_requested(task));
            actions.add_action(edit_action);

            var delete_action = new SimpleAction("delete", null);
            delete_action.activate.connect(() => delete_requested(task));
            actions.add_action(delete_action);

            insert_action_group("row", actions);

            // The custom popover does not dismiss itself on activation.
            edit_item.clicked.connect(() => menu_button.popdown());
            delete_item.clicked.connect(() => menu_button.popdown());
        }

        private void on_task_done_changed(GLib.ParamSpec pspec)
        {
            check_button.active = task.done;
            refresh_title();
            refresh_completed();
            task_changed();
        }

        private void on_task_important_changed(GLib.ParamSpec pspec)
        {
            important_icon.visible = task.important;
            task_changed();
        }

        private void on_task_priority_changed(GLib.ParamSpec pspec)
        {
            refresh_priority();
            task_changed();
        }

        private void on_task_subgroup_changed(GLib.ParamSpec pspec)
        {
            task_changed();
        }

        private void refresh_description()
        {
            var description = task.description.strip();
            var has_description = description != "";

            description_label.set_markup(TaskDescriptionMarkup.to_pango(description));
            expand_button.visible = has_description;
            if (!has_description) {
                expand_button.active = false;
            }
        }

        private void refresh_completed()
        {
            completed_icon.visible = task.done;
            completed_icon.tooltip_text = completion_tooltip();
        }

        private string completion_tooltip()
        {
            var utc = new DateTime.from_iso8601(task.completed_at.replace(" ", "T") + "Z", null);
            if (utc == null) {
                return _("Completed");
            }
            return _("Completed on %s").printf(utc.to_local().format("%x %X"));
        }

        private void refresh_title()
        {
            if (task.done) {
                title_label.add_css_class("dim-label");
                title_label.set_markup("<s>%s</s>".printf(Markup.escape_text(task.title)));
            } else {
                title_label.remove_css_class("dim-label");
                title_label.set_text(task.title);
            }
        }

        private void refresh_priority()
        {
            priority_icon.remove_css_class("error");
            priority_icon.remove_css_class("warning");
            priority_icon.remove_css_class("dim-label");

            switch (task.priority) {
            case Task.PRIORITY_VERY_HIGH:
                priority_icon.icon_name = "go-top-symbolic";
                priority_icon.tooltip_text = _("Very high priority");
                priority_icon.add_css_class("error");
                break;

            case Task.PRIORITY_HIGH:
                priority_icon.icon_name = "go-up-symbolic";
                priority_icon.tooltip_text = _("High priority");
                priority_icon.add_css_class("warning");
                break;

            case Task.PRIORITY_LOW:
                priority_icon.icon_name = "go-down-symbolic";
                priority_icon.tooltip_text = _("Low priority");
                priority_icon.add_css_class("dim-label");
                break;

            case Task.PRIORITY_VERY_LOW:
                priority_icon.icon_name = "go-bottom-symbolic";
                priority_icon.tooltip_text = _("Very low priority");
                priority_icon.add_css_class("dim-label");
                break;

            default:
                priority_icon.icon_name = "go-next-symbolic";
                priority_icon.tooltip_text = _("Normal priority");
                priority_icon.add_css_class("dim-label");
                break;
            }
        }

        private void refresh_color()
        {
            if (task.color == "") {
                content_box.remove_css_class("task-color-border");
                color_provider.load_from_string(".task-color-border { }");
                return;
            }

            content_box.add_css_class("task-color-border");
            color_provider.load_from_string(
                ".task-color-border { border-left: 3px solid %s; }".printf(task.color));
        }
    }
}
