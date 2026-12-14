using Queue.Groups;
using Queue.Subgroups;
using Queue.Tasks;
using Queue.Backup;

namespace Queue {

    // Application shell. Owns the controllers and wires sidebar and task panel
    // together, presenting dialogs and toasts on behalf of the modules.
    [GtkTemplate(ui = "/io/github/dprietob/queue/ui/window.ui")]
    public class Window : Adw.ApplicationWindow
    {
        private delegate void GroupEnteredCallback(string name, string color, bool completed_to_end);
        private delegate void SubgroupEnteredCallback(string name, string color);
        private delegate void TaskEnteredCallback(string title, string description, bool important,
            string color, int priority, int subgroup_id);
        private delegate void ConfirmedCallback();

        [GtkChild]
        private unowned Adw.ToastOverlay toast_overlay;
        [GtkChild]
        private unowned Adw.NavigationSplitView split_view;

        private Settings settings;
        private Database database;
        private GroupSidebarController group_controller;
        private SubgroupController subgroup_controller;
        private TaskListController task_controller;
        private BackupController backup_controller;
        private GroupSidebar sidebar;
        private TaskListPanel panel;

        public Window (Gtk.Application application, Database database)
        {
            Object(application: application);

            settings = new Settings(Config.APP_ID);
            settings.bind("window-width", this, "default-width", SettingsBindFlags.DEFAULT);
            settings.bind("window-height", this, "default-height", SettingsBindFlags.DEFAULT);
            settings.bind("window-maximized", this, "maximized", SettingsBindFlags.DEFAULT);

            this.database = database;
            group_controller = new GroupSidebarController(database);
            subgroup_controller = new SubgroupController(database);
            task_controller = new TaskListController(database);
            backup_controller = new BackupController(database);

            sidebar = new GroupSidebar(group_controller);
            panel = new TaskListPanel(task_controller, subgroup_controller);
            split_view.sidebar = sidebar;
            split_view.content = panel;

            register_actions();
            install_selection_shortcuts();
            connect_signals();
            panel.show_empty();
        }

        private void register_actions()
        {
            var export_action = new SimpleAction("export-backup", null);
            export_action.activate.connect(() => on_export_backup());
            add_action(export_action);

            var import_action = new SimpleAction("import-backup", null);
            import_action.activate.connect(() => on_import_backup());
            add_action(import_action);

            var new_task_action = new SimpleAction("new-task", null);
            new_task_action.activate.connect(() => on_new_task_shortcut());
            add_action(new_task_action);

            var new_group_action = new SimpleAction("new-group", null);
            new_group_action.activate.connect(() => on_new_group_shortcut());
            add_action(new_group_action);

            var new_subgroup_action = new SimpleAction("new-subgroup", null);
            new_subgroup_action.activate.connect(() => on_new_subgroup_shortcut());
            add_action(new_subgroup_action);

            var search_action = new SimpleAction("search", null);
            search_action.activate.connect(() => on_search_shortcut());
            add_action(search_action);

            var next_group_action = new SimpleAction("next-group", null);
            next_group_action.activate.connect(() => on_next_group_shortcut());
            add_action(next_group_action);

            var previous_group_action = new SimpleAction("previous-group", null);
            previous_group_action.activate.connect(() => on_previous_group_shortcut());
            add_action(previous_group_action);

            var filter_all_action = new SimpleAction("filter-all", null);
            filter_all_action.activate.connect(() => on_filter_all_shortcut());
            add_action(filter_all_action);

            var filter_pending_action = new SimpleAction("filter-pending", null);
            filter_pending_action.activate.connect(() => on_filter_pending_shortcut());
            add_action(filter_pending_action);

            var filter_completed_action = new SimpleAction("filter-completed", null);
            filter_completed_action.activate.connect(() => on_filter_completed_shortcut());
            add_action(filter_completed_action);

            var application = (Gtk.Application) this.application;
            application.set_accels_for_action("win.export-backup", { "<Control><Shift>e" });
            application.set_accels_for_action("win.import-backup", { "<Control><Shift>i" });
            application.set_accels_for_action("win.new-task", { "<Control>n" });
            application.set_accels_for_action("win.new-group", { "<Control><Shift>n" });
            application.set_accels_for_action("win.new-subgroup", { "<Control><Shift>g" });
            application.set_accels_for_action("win.search", { "<Control>f" });
            application.set_accels_for_action("win.next-group", { "<Control>Page_Down" });
            application.set_accels_for_action("win.previous-group", { "<Control>Page_Up" });
            application.set_accels_for_action("win.filter-all", { "<Control>1" });
            application.set_accels_for_action("win.filter-pending", { "<Control>2" });
            application.set_accels_for_action("win.filter-completed", { "<Control>3" });
        }

        // Edits or deletes the focused group/task row through the row actions.
        // A local controller (bubble phase) is used instead of application
        // accelerators so text widgets consume Ctrl+E and Delete first.
        private void install_selection_shortcuts()
        {
            var shortcuts = new Gtk.ShortcutController();
            shortcuts.scope = Gtk.ShortcutScope.LOCAL;

            shortcuts.add_shortcut(new Gtk.Shortcut.with_arguments(
                    Gtk.ShortcutTrigger.parse_string("<Control>e"),
                    new Gtk.CallbackAction(on_row_shortcut),
                    "s", "row.edit"));

            shortcuts.add_shortcut(new Gtk.Shortcut.with_arguments(
                    Gtk.ShortcutTrigger.parse_string("Delete"),
                    new Gtk.CallbackAction(on_row_shortcut),
                    "s", "row.delete"));

            // Disambiguate from Gtk.ShortcutManager.add_controller: this must
            // attach the controller to the widget so it receives key events.
            ((Gtk.Widget) this).add_controller(shortcuts);
        }

        // Activates the row action named by the shortcut on the focused row.
        private bool on_row_shortcut(Gtk.Widget widget, GLib.Variant? arguments)
        {
            if (arguments == null) {
                return false;
            }
            return activate_focused_row_action(arguments.get_string());
        }

        // Activates a row action on the focused group or task row. Returns false
        // when the key does not belong to a row, so text widgets keep handling it.
        private bool activate_focused_row_action(string action_name)
        {
            if (has_visible_dialog()) {
                return false;
            }

            var focused_widget = get_focus();
            if (focused_widget == null) {
                return false;
            }

            return focused_widget.activate_action(action_name, null);
        }

        // Window accelerators keep firing while an Adw.Dialog is presented, so
        // shortcuts are ignored in that case to avoid stacking dialogs or
        // stealing keys from their text fields.
        private bool has_visible_dialog()
        {
            return get_visible_dialog() != null;
        }

        private bool can_use_group_shortcut()
        {
            if (has_visible_dialog()) {
                return false;
            }
            if (panel.has_group()) {
                return true;
            }
            toast_overlay.add_toast(new Adw.Toast(_("Select a group first.")));
            return false;
        }

        private void on_new_task_shortcut()
        {
            if (can_use_group_shortcut()) {
                on_create_task();
            }
        }

        private void on_new_group_shortcut()
        {
            if (!has_visible_dialog()) {
                on_create_group();
            }
        }

        private void on_new_subgroup_shortcut()
        {
            if (can_use_group_shortcut()) {
                on_create_subgroup();
            }
        }

        private void on_search_shortcut()
        {
            if (can_use_group_shortcut()) {
                panel.focus_search();
            }
        }

        private void on_next_group_shortcut()
        {
            if (!has_visible_dialog()) {
                sidebar.select_next_group();
            }
        }

        private void on_previous_group_shortcut()
        {
            if (!has_visible_dialog()) {
                sidebar.select_previous_group();
            }
        }

        private void on_filter_all_shortcut()
        {
            if (can_use_group_shortcut()) {
                panel.show_all_tasks();
            }
        }

        private void on_filter_pending_shortcut()
        {
            if (can_use_group_shortcut()) {
                panel.show_pending_tasks();
            }
        }

        private void on_filter_completed_shortcut()
        {
            if (can_use_group_shortcut()) {
                panel.show_completed_tasks();
            }
        }

        private void connect_signals()
        {
            sidebar.group_selected.connect(on_group_selected);
            sidebar.create_requested.connect(on_create_group);
            sidebar.edit_requested.connect(on_edit_group);
            sidebar.delete_requested.connect(on_delete_group);

            panel.create_requested.connect(() => on_create_task(default_task_subgroup_id()));
            panel.create_subgroup_task_requested.connect(on_create_task);
            panel.edit_requested.connect(on_edit_task);
            panel.delete_requested.connect(on_delete_task);
            panel.create_subgroup_requested.connect(on_create_subgroup);
            panel.edit_subgroup_requested.connect(on_edit_subgroup);
            panel.delete_subgroup_requested.connect(on_delete_subgroup);
            panel.sort_mode_changed.connect(on_sort_mode_changed);
        }

        private void on_group_selected(Group group)
        {
            panel.show_group(group);
            split_view.show_content = true;
        }

        private void on_create_group()
        {
            prompt_group(_("New Group"), "", "", false, (name, color, completed_to_end) => {
                Group ? created;
                report(group_controller.create(name, color, completed_to_end, out created));
                if (created != null) {
                    sidebar.select_group(created);
                }
            });
        }

        private void on_edit_group(Group group)
        {
            prompt_group(_("Edit Group"), group.name, group.color, group.completed_to_end,
                (name, color, completed_to_end) => {
                report(group_controller.update(group, name, color, completed_to_end));
                panel.apply_group_settings();
            });
        }

        private void on_delete_group(Group group)
        {
            var body = _("\"%s\" and all of its tasks will be permanently deleted.")
                .printf(group.name);
            confirm_deletion(_("Delete Group?"), body, () => {
                var was_selected = panel.current_group_id() == group.id;
                group_controller.remove(group);
                if (was_selected) {
                    panel.show_empty();
                }
            });
        }

        // When the group already has subgroups, new tasks go to the first one
        // so they are visible immediately; otherwise they belong to the group.
        private int default_task_subgroup_id()
        {
            if (subgroup_controller.count() == 0) {
                return Subgroup.NO_SUBGROUP;
            }
            return ((Subgroup) subgroup_controller.subgroups.get_item(0)).id;
        }

        private void on_create_task(int subgroup_id = Subgroup.NO_SUBGROUP)
        {
            prompt_task(_("New Task"), "", "", false, "",
                Queue.Tasks.Task.PRIORITY_NORMAL, subgroup_id,
                (title, description, important, color, priority, selected_subgroup) => {
                report(task_controller.create(title, description, important, color, priority,
                selected_subgroup));
            });
        }

        private void on_edit_task(Queue.Tasks.Task task)
        {
            prompt_task(_("Edit Task"), task.title, task.description, task.important,
                task.color, task.priority, task.subgroup_id,
                (title, description, important, color, priority, selected_subgroup) => {
                report(task_controller.update(task, title, description, important, color, priority,
                selected_subgroup));
                panel.apply_group_settings();
            });
        }

        private void on_delete_task(Queue.Tasks.Task task)
        {
            var body = _("\"%s\" will be permanently deleted.").printf(task.title);
            confirm_deletion(_("Delete Task?"), body, () => {
                task_controller.remove(task);
            });
        }

        private void on_create_subgroup()
        {
            if (panel.selected_group() == null) {
                toast_overlay.add_toast(new Adw.Toast(_("Select a group first.")));
                return;
            }

            prompt_subgroup(_("New Subgroup"), "", "", (name, color) => {
                Subgroup? created;
                var error = subgroup_controller.create(name, color, out created);
                if (error != null) {
                    report(error);
                    return;
                }
                panel.reload();
            });
        }

        private void on_edit_subgroup(Subgroup subgroup)
        {
            prompt_subgroup(_("Edit Subgroup"), subgroup.name, subgroup.color, (name, color) => {
                var error = subgroup_controller.update(subgroup, name, color);
                if (error != null) {
                    report(error);
                    return;
                }
                panel.reload();
            });
        }

        private void on_delete_subgroup(Subgroup subgroup)
        {
            var task_count = task_controller.count_tasks_in_subgroup(subgroup.id);
            var other_count = subgroup_controller.count() - 1;

            if (task_count == 0) {
                var body = _("\"%s\" will be permanently deleted.").printf(subgroup.name);
                confirm_deletion(_("Delete Subgroup?"), body, () => {
                    subgroup_controller.remove(subgroup, Subgroup.NO_SUBGROUP);
                    panel.reload();
                });
                return;
            }

            if (other_count == 0) {
                var body = _(
                    "\"%s\" will be permanently deleted. Its tasks will return to the group.")
                    .printf(subgroup.name);
                confirm_deletion(_("Delete Subgroup?"), body, () => {
                    subgroup_controller.remove(subgroup, Subgroup.NO_SUBGROUP);
                    panel.reload();
                });
                return;
            }

            prompt_subgroup_destination(subgroup, task_count);
        }

        // Asks where the tasks of a deleted subgroup should be moved.
        private void prompt_subgroup_destination(Subgroup subgroup, int task_count)
        {
            var dialog = new Adw.AlertDialog(
                _("Delete Subgroup?"),
                _("\"%s\" will be permanently deleted. Choose where to move its %d tasks.")
                .printf(subgroup.name, task_count));

            dialog.add_response("cancel", _("Cancel"));
            dialog.add_response("delete", _("Move and Delete"));
            dialog.set_response_appearance("delete", Adw.ResponseAppearance.DESTRUCTIVE);
            dialog.default_response = "cancel";
            dialog.close_response = "cancel";

            int[] destination_ids = {};
            var names = new Gtk.StringList(null);
            for (uint index = 0; index < subgroup_controller.subgroups.get_n_items(); index++) {
                var candidate = (Subgroup) subgroup_controller.subgroups.get_item(index);
                if (candidate.id == subgroup.id) {
                    continue;
                }
                destination_ids += candidate.id;
                names.append(candidate.name);
            }

            var dropdown = new Gtk.DropDown(names, null);
            dropdown.selected = 0;

            var row = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 12);
            row.append(new Gtk.Label(_("Move tasks to")) {
                hexpand = true, xalign = 0
            });
            row.append(dropdown);
            dialog.extra_child = row;

            dialog.response.connect((response) => {
                if (response != "delete") {
                    return;
                }
                var selected = dropdown.selected;
                if (selected >= destination_ids.length) {
                    return;
                }
                subgroup_controller.remove(subgroup, destination_ids[selected]);
                panel.reload();
                toast_overlay.add_toast(new Adw.Toast(_("Subgroup deleted.")));
            });
            dialog.present(this);
        }

        private void on_sort_mode_changed(int sort_mode)
        {
            var group = panel.selected_group();
            if (group == null) {
                return;
            }
            group_controller.set_sort_mode(group, sort_mode);
        }

        // Shows a toast when a controller reports a validation error.
        private void report(string? error)
        {
            if (error != null) {
                toast_overlay.add_toast(new Adw.Toast(error));
            }
        }

        // Wraps a dialog form so it scrolls inside short windows while keeping
        // the action buttons reachable: an AdwDialog can never grow past its
        // parent window, so tall content would otherwise be clipped.
        private Gtk.Widget build_dialog_layout(Gtk.Widget content, Gtk.Widget buttons)
        {
            var scroller = new Gtk.ScrolledWindow() {
                hscrollbar_policy = Gtk.PolicyType.AUTOMATIC,
                vscrollbar_policy = Gtk.PolicyType.AUTOMATIC,
                propagate_natural_height = true,
                child = content
            };
            var layout = new Adw.ToolbarView() {
                content = scroller
            };
            layout.add_bottom_bar(buttons);
            return layout;
        }

        // Dialog to create or edit a group: a name entry, a color picker and
        // the completed-to-end switch. The color defaults to transparent and
        // an unchanged transparent value is stored as an empty string.
        private void prompt_group(string heading, string name, string color,
            bool completed_to_end, owned GroupEnteredCallback callback)
        {
            var dialog = new Adw.Dialog() {
                title = heading,
                content_width = 360
            };

            var title_label = new Gtk.Label(heading) {
                halign = Gtk.Align.START,
                wrap = true
            };
            title_label.add_css_class("title-2");

            var entry = new Gtk.Entry() {
                placeholder_text = _("Group name"),
                text = name,
                activates_default = true,
                max_length = Groups.GroupStoreValidator.MAXIMUM_LENGTH,
                hexpand = true
            };

            var color_button = new Gtk.ColorDialogButton(new Gtk.ColorDialog() {
                with_alpha = true
            });
            var initial_color = Gdk.RGBA() {
                red = 0, green = 0, blue = 0, alpha = 0
            };
            if (color != "") {
                initial_color.parse(color);
            }
            color_button.set_rgba(initial_color);

            var color_row = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 12);
            color_row.append(new Gtk.Label(_("Color")) {
                hexpand = true, xalign = 0
            });
            color_row.append(color_button);

            var completed_switch = new Gtk.Switch() {
                active = completed_to_end,
                valign = Gtk.Align.CENTER
            };
            var completed_row = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 12);
            completed_row.append(new Gtk.Label(_("Move completed tasks to the end")) {
                hexpand = true, xalign = 0
            });
            completed_row.append(completed_switch);

            var cancel_button = new Gtk.Button.with_label(_("Cancel"));
            var save_button = new Gtk.Button.with_label(_("Save"));
            save_button.add_css_class("suggested-action");

            var buttons = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 6) {
                halign = Gtk.Align.END,
                margin_top = 12,
                margin_bottom = 24,
                margin_start = 24,
                margin_end = 24
            };
            buttons.append(cancel_button);
            buttons.append(save_button);

            var content = new Gtk.Box(Gtk.Orientation.VERTICAL, 12) {
                margin_top = 24,
                margin_bottom = 12,
                margin_start = 24,
                margin_end = 24
            };
            content.append(title_label);
            content.append(entry);
            content.append(color_row);
            content.append(completed_row);
            dialog.child = build_dialog_layout(content, buttons);

            dialog.default_widget = save_button;
            dialog.focus_widget = entry;

            cancel_button.clicked.connect(() => dialog.close());
            save_button.clicked.connect(() => {
                var chosen = color_button.get_rgba();
                var color_value = chosen.alpha == 0 ? "" : chosen.to_string();
                callback(entry.text, color_value, completed_switch.active);
                dialog.close();
            });
            dialog.present(this);
        }

        // Dialog to create or edit a subgroup: a name entry plus a color picker.
        private void prompt_subgroup(string heading, string name, string color,
            owned SubgroupEnteredCallback callback)
        {
            var dialog = new Adw.Dialog() {
                title = heading,
                content_width = 360
            };

            var title_label = new Gtk.Label(heading) {
                halign = Gtk.Align.START,
                wrap = true
            };
            title_label.add_css_class("title-2");

            var entry = new Gtk.Entry() {
                placeholder_text = _("Subgroup name"),
                text = name,
                activates_default = true,
                max_length = SubgroupStoreValidator.MAXIMUM_LENGTH,
                hexpand = true
            };

            var color_button = new Gtk.ColorDialogButton(new Gtk.ColorDialog() {
                with_alpha = true
            });
            var initial_color = Gdk.RGBA() {
                red = 0, green = 0, blue = 0, alpha = 0
            };
            if (color != "") {
                initial_color.parse(color);
            }
            color_button.set_rgba(initial_color);

            var color_row = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 12);
            color_row.append(new Gtk.Label(_("Color")) {
                hexpand = true, xalign = 0
            });
            color_row.append(color_button);

            var cancel_button = new Gtk.Button.with_label(_("Cancel"));
            var save_button = new Gtk.Button.with_label(_("Save"));
            save_button.add_css_class("suggested-action");

            var buttons = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 6) {
                halign = Gtk.Align.END,
                margin_top = 12,
                margin_bottom = 24,
                margin_start = 24,
                margin_end = 24
            };
            buttons.append(cancel_button);
            buttons.append(save_button);

            var content = new Gtk.Box(Gtk.Orientation.VERTICAL, 12) {
                margin_top = 24,
                margin_bottom = 12,
                margin_start = 24,
                margin_end = 24
            };
            content.append(title_label);
            content.append(entry);
            content.append(color_row);
            dialog.child = build_dialog_layout(content, buttons);

            dialog.default_widget = save_button;
            dialog.focus_widget = entry;

            cancel_button.clicked.connect(() => dialog.close());
            save_button.clicked.connect(() => {
                var chosen = color_button.get_rgba();
                var color_value = chosen.alpha == 0 ? "" : chosen.to_string();
                callback(entry.text, color_value);
                dialog.close();
            });
            dialog.present(this);
        }

        // Dialog to create or edit a task: title, description, importance,
        // optional color, priority and subgroup.
        private void prompt_task(string heading, string initial_title, string initial_description,
            bool initial_important, string initial_color, int initial_priority,
            int initial_subgroup_id, owned TaskEnteredCallback callback)
        {
            var dialog = new Adw.Dialog() {
                title = heading,
                content_width = 640
            };

            var title_label = new Gtk.Label(heading) {
                halign = Gtk.Align.START,
                wrap = true
            };
            title_label.add_css_class("title-2");

            var entry = new Gtk.Entry() {
                placeholder_text = _("Title"),
                text = initial_title,
                activates_default = true,
                max_length = Tasks.TaskStoreValidator.MAXIMUM_TITLE_LENGTH,
                hexpand = true
            };

            var description_editor = new Tasks.DescriptionEditor();
            description_editor.set_markdown(initial_description);

            var important_switch = new Gtk.Switch() {
                active = initial_important,
                valign = Gtk.Align.CENTER
            };
            var important_row = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 12);
            important_row.append(new Gtk.Label(_("Important")) {
                hexpand = true, xalign = 0
            });
            important_row.append(important_switch);

            var color_button = new Gtk.ColorDialogButton(new Gtk.ColorDialog() {
                with_alpha = true
            });
            var initial_rgba = Gdk.RGBA() {
                red = 0, green = 0, blue = 0, alpha = 0
            };
            if (initial_color != "") {
                initial_rgba.parse(initial_color);
            }
            color_button.set_rgba(initial_rgba);

            var color_row = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 12);
            color_row.append(new Gtk.Label(_("Color")) {
                hexpand = true, xalign = 0
            });
            color_row.append(color_button);

            var priority_names = new Gtk.StringList(null);
            priority_names.append(_("Very high"));
            priority_names.append(_("High"));
            priority_names.append(_("Normal"));
            priority_names.append(_("Low"));
            priority_names.append(_("Very low"));
            var priority_dropdown = new Gtk.DropDown(priority_names, null);
            priority_dropdown.selected = 4 - initial_priority;

            var priority_row = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 12);
            priority_row.append(new Gtk.Label(_("Priority")) {
                hexpand = true, xalign = 0
            });
            priority_row.append(priority_dropdown);

            int[] subgroup_ids = {};
            var subgroup_names = new Gtk.StringList(null);
            // Keep a task that belongs to the group itself (for example after
            // importing a backup) from being reassigned just by editing it.
            if (initial_subgroup_id == Subgroup.NO_SUBGROUP
                && subgroup_controller.subgroups.get_n_items() > 0) {
                subgroup_names.append(_("No subgroup"));
                subgroup_ids += Subgroup.NO_SUBGROUP;
            }
            for (uint index = 0; index < subgroup_controller.subgroups.get_n_items(); index++) {
                var subgroup = (Subgroup) subgroup_controller.subgroups.get_item(index);
                subgroup_names.append(subgroup.name);
                subgroup_ids += subgroup.id;
            }

            Gtk.DropDown? subgroup_dropdown = null;
            var subgroup_row = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 12);
            if (subgroup_ids.length > 0) {
                subgroup_dropdown = new Gtk.DropDown(subgroup_names, null);
                uint selected_index = 0;
                for (var index = 0; index < subgroup_ids.length; index++) {
                    if (subgroup_ids[index] == initial_subgroup_id) {
                        selected_index = index;
                    }
                }
                subgroup_dropdown.selected = selected_index;
                subgroup_row.append(new Gtk.Label(_("Subgroup")) {
                    hexpand = true, xalign = 0
                });
                subgroup_row.append(subgroup_dropdown);
            }

            var cancel_button = new Gtk.Button.with_label(_("Cancel"));
            var save_button = new Gtk.Button.with_label(_("Save"));
            save_button.add_css_class("suggested-action");

            var buttons = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 6) {
                halign = Gtk.Align.END,
                margin_top = 12,
                margin_bottom = 24,
                margin_start = 24,
                margin_end = 24
            };
            buttons.append(cancel_button);
            buttons.append(save_button);

            var content = new Gtk.Box(Gtk.Orientation.VERTICAL, 12) {
                margin_top = 24,
                margin_bottom = 12,
                margin_start = 24,
                margin_end = 24
            };
            content.append(title_label);
            content.append(entry);
            content.append(description_editor);
            content.append(important_row);
            content.append(color_row);
            content.append(priority_row);
            if (subgroup_dropdown != null) {
                content.append(subgroup_row);
            }

            // The dialog cannot grow past its parent window, so keep the form
            // scrollable and pin the buttons: on a short window the fields
            // scroll while Save and Cancel stay reachable.
            dialog.child = build_dialog_layout(content, buttons);

            dialog.default_widget = save_button;
            dialog.focus_widget = entry;

            cancel_button.clicked.connect(() => dialog.close());
            save_button.clicked.connect(() => {
                var chosen = color_button.get_rgba();
                var color_value = chosen.alpha == 0 ? "" : chosen.to_string();
                var priority = 4 - (int) priority_dropdown.selected;

                var subgroup_id = Subgroup.NO_SUBGROUP;
                if (subgroup_dropdown != null) {
                    var selected = subgroup_dropdown.selected;
                    if (selected < subgroup_ids.length) {
                        subgroup_id = subgroup_ids[selected];
                    }
                }

                var description = description_editor.get_markdown();
                callback(entry.text, description, important_switch.active, color_value, priority, subgroup_id);
                dialog.close();
            });
            dialog.present(this);
        }

        private void confirm_deletion(string heading, string body, owned ConfirmedCallback callback)
        {
            var dialog = new Adw.AlertDialog(heading, body);

            dialog.add_response("cancel", _("Cancel"));
            dialog.add_response("delete", _("Delete"));
            dialog.set_response_appearance("delete", Adw.ResponseAppearance.DESTRUCTIVE);
            dialog.default_response = "cancel";
            dialog.close_response = "cancel";

            dialog.response.connect((response) => {
                if (response == "delete") {
                    callback();
                }
            });
            dialog.present(this);
        }

        private void on_export_backup()
        {
            if (has_visible_dialog()) {
                return;
            }

            var dialog = new Gtk.FileDialog() {
                title = _("Export Backup"),
                initial_name = "queue-backup.json"
            };
            dialog.save.begin(this, null, (object, result) => {
                File file;
                try {
                    file = dialog.save.end(result);
                } catch (Error error) {
                    return;
                }

                var progress_bar = new Gtk.ProgressBar();
                var progress_dialog = build_progress_dialog(_("Exporting Backup…"), progress_bar);
                progress_dialog.present(this);

                backup_controller.export(file,
                (fraction) => progress_bar.fraction = fraction,
                (export_error) => {
                    progress_dialog.force_close();
                    report_backup(export_error, _("Backup exported."));
                });
            });
        }

        private void on_import_backup()
        {
            if (has_visible_dialog()) {
                return;
            }

            var dialog = new Gtk.FileDialog() {
                title = _("Restore Backup")
            };
            dialog.open.begin(this, null, (object, result) => {
                File file;
                try {
                    file = dialog.open.end(result);
                } catch (Error error) {
                    return;
                }

                // With no existing groups there is nothing to replace, so the
                // backup can be restored without the destructive warning.
                if (group_controller.groups.get_n_items() == 0) {
                    restore_backup(file);
                } else {
                    confirm_restore(file);
                }
            });
        }

        // Warns that the restore wipes all current data before proceeding.
        private void confirm_restore(File file)
        {
            var dialog = new Adw.AlertDialog(
                _("Restore Backup?"),
                _(
                    "All current groups and tasks will be permanently deleted and replaced with the contents of the backup file."));

            dialog.add_response("cancel", _("Cancel"));
            dialog.add_response("restore", _("Delete and Restore"));
            dialog.set_response_appearance("restore", Adw.ResponseAppearance.DESTRUCTIVE);
            dialog.default_response = "cancel";
            dialog.close_response = "cancel";

            dialog.response.connect((response) => {
                if (response != "restore") {
                    return;
                }
                restore_backup(file);
            });
            dialog.present(this);
        }

        // Replaces all data with the backup contents, reporting progress.
        private void restore_backup(File file)
        {
            var progress_bar = new Gtk.ProgressBar();
            var progress_dialog = build_progress_dialog(_("Restoring Backup…"), progress_bar);
            progress_dialog.present(this);

            backup_controller.import(file,
                (fraction) => progress_bar.fraction = fraction,
                (import_error) => {
                progress_dialog.force_close();
                if (import_error == null) {
                    group_controller.load();
                    panel.show_empty();
                }
                report_backup(import_error, _("Backup restored."));
            });
        }

        // Builds a non-dismissable dialog showing a progress bar for a backup
        // operation.
        private Adw.Dialog build_progress_dialog(string title, Gtk.ProgressBar progress_bar)
        {
            progress_bar.show_text = true;
            progress_bar.hexpand = true;

            var title_label = new Gtk.Label(title) {
                halign = Gtk.Align.START
            };
            title_label.add_css_class("title-2");

            var content = new Gtk.Box(Gtk.Orientation.VERTICAL, 18) {
                margin_top = 24,
                margin_bottom = 24,
                margin_start = 24,
                margin_end = 24
            };
            content.append(title_label);
            content.append(progress_bar);

            return new Adw.Dialog() {
                       title = title,
                       content_width = 360,
                       can_close = false,
                       child = content
            };
        }

        private void report_backup(string? error, string success_message)
        {
            if (error != null) {
                toast_overlay.add_toast(new Adw.Toast(error));
            } else {
                toast_overlay.add_toast(new Adw.Toast(success_message));
            }
        }
    }
}
