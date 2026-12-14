using Queue.Groups;
using Queue.Subgroups;

namespace Queue.Tasks {

    // Presents the tasks of the selected group and turns user gestures into
    // controller calls. With subgroups, the tasks are shown in one section per
    // subgroup; without subgroups the original flat list is kept.
    [GtkTemplate(ui = "/io/github/dprietob/queue/ui/task-list-panel.ui")]
    public class TaskListPanel : Adw.NavigationPage
    {

        [GtkChild]
        private unowned Gtk.Button add_button;
        [GtkChild]
        private unowned Gtk.Button add_first_task_button;
        [GtkChild]
        private unowned Gtk.Button subgroup_button;
        [GtkChild]
        private unowned Gtk.Stack stack;
        [GtkChild]
        private unowned Gtk.Box sections_box;
        [GtkChild]
        private unowned Gtk.ToggleButton search_button;
        [GtkChild]
        private unowned Gtk.SearchBar search_bar;
        [GtkChild]
        private unowned Gtk.SearchEntry search_entry;
        [GtkChild]
        private unowned Gtk.DropDown state_filter;
        [GtkChild]
        private unowned Gtk.DropDown sort_dropdown;
        [GtkChild]
        private unowned Gtk.Box status_bar;
        [GtkChild]
        private unowned Gtk.Label total_label;
        [GtkChild]
        private unowned Gtk.Label pending_label;
        [GtkChild]
        private unowned Gtk.Label completed_label;
        [GtkChild]
        private unowned Gtk.Label important_label;

        // Options of the status drop-down, matching the order in the .ui file.
        private const uint STATE_ALL = 0;
        private const uint STATE_PENDING = 1;
        private const uint STATE_COMPLETED = 2;

        // Options of the sort drop-down, matching the order in the .ui file.
        private const uint SORT_UI_PRIORITY = 0;
        private const uint SORT_UI_CREATED = 1;
        private const uint SORT_UI_CUSTOM = 2;

        private TaskListController controller;
        private SubgroupController subgroup_controller;
        private bool group_selected = false;
        private bool syncing_sort_dropdown = false;
        private Group? current_group;
        private SubgroupSection[] sections = {};
        private Gtk.CssProvider subgroup_provider = new Gtk.CssProvider();

        public signal void create_requested();
        public signal void create_subgroup_task_requested(int subgroup_id);
        public signal void edit_requested(Task task);
        public signal void delete_requested(Task task);
        public signal void create_subgroup_requested();
        public signal void edit_subgroup_requested(Subgroup subgroup);
        public signal void delete_subgroup_requested(Subgroup subgroup);
        public signal void sort_mode_changed(int sort_mode);

        public TaskListPanel (TaskListController controller, SubgroupController subgroup_controller)
        {
            this.controller = controller;
            this.subgroup_controller = subgroup_controller;

            section_provider_setup();

            add_button.clicked.connect(() => create_requested());
            add_first_task_button.clicked.connect(() => create_requested());
            subgroup_button.clicked.connect(() => create_subgroup_requested());

            search_bar.connect_entry(search_entry);
            search_bar.key_capture_widget = this;
            search_button.bind_property("active", search_bar, "search-mode-enabled",
                BindingFlags.BIDIRECTIONAL | BindingFlags.SYNC_CREATE);
            search_entry.search_changed.connect(() => {
                refresh_filters();
                update_reorder_enabled();
            });
            state_filter.notify["selected"].connect(() => {
                refresh_filters();
                update_reorder_enabled();
            });
            sort_dropdown.notify["selected"].connect(() => on_sort_changed());

            controller.tasks.items_changed.connect(() => {
                refresh();
                update_reorder_enabled();
                schedule_section_check();
            });
            subgroup_controller.subgroups.items_changed.connect(() => {
                if (group_selected) {
                    rebuild_sections();
                    refresh();
                }
            });
        }

        public void show_group(Group group)
        {
            title = group.name;
            group_selected = true;
            current_group = group;
            reset_search();
            subgroup_controller.load_group(group.id);
            controller.load_group(group.id);
            sync_sort_dropdown();
            rebuild_sections();
            refresh();
        }

        public void show_empty()
        {
            group_selected = false;
            current_group = null;
            reset_search();
            controller.clear();
            subgroup_controller.clear();
            rebuild_sections();
            title = _("Tasks");
            refresh();
        }

        // Reloads the group contents after a structural change such as
        // creating or deleting a subgroup.
        public void reload()
        {
            if (!group_selected || current_group == null) {
                return;
            }
            subgroup_controller.load_group(current_group.id);
            controller.load_group(current_group.id);
            rebuild_sections();
            refresh();
        }

        public Group? selected_group()
        {
            return current_group;
        }

        public int current_group_id()
        {
            return controller.group_id;
        }

        public bool has_group()
        {
            return group_selected;
        }

        public int sort_mode()
        {
            return current_group == null ? Group.SORT_CUSTOM : current_group.sort_mode;
        }

        public bool completed_to_end()
        {
            return current_group != null && current_group.completed_to_end;
        }

        public void apply_group_settings()
        {
            sync_sort_dropdown();
            foreach (var section in sections) {
                section.refresh_sort();
            }
            update_reorder_enabled();
        }

        // Opens the search bar and gives focus to its entry.
        public void focus_search()
        {
            search_button.active = true;
            search_entry.grab_focus();
        }

        public void show_all_tasks()
        {
            state_filter.selected = STATE_ALL;
        }

        public void show_pending_tasks()
        {
            state_filter.selected = STATE_PENDING;
        }

        public void show_completed_tasks()
        {
            state_filter.selected = STATE_COMPLETED;
        }

        // Resets the search and status filters when the panel content changes.
        private void reset_search()
        {
            search_entry.text = "";
            search_button.active = false;
            state_filter.selected = STATE_ALL;
        }

        private void refresh()
        {
            update_view();
            update_metrics();
        }

        // Chooses the visible page and updates the enabled controls.
        private void update_view()
        {
            if (!group_selected) {
                stack.visible_child_name = "empty";
            } else if (controller.tasks.get_n_items() == 0 && subgroup_controller.count() == 0) {
                stack.visible_child_name = "no-tasks";
            } else {
                stack.visible_child_name = "tasks";
            }
            status_bar.visible = group_selected;
            search_button.sensitive = group_selected;
            state_filter.sensitive = group_selected;
            sort_dropdown.sensitive = group_selected;
            subgroup_button.sensitive = group_selected;
            add_button.sensitive = group_selected;
        }

        // Filters rows by subgroup, completion status and the search query.
        public bool task_matches(Task task, int subgroup_id)
        {
            if (task.subgroup_id != subgroup_id) {
                return false;
            }

            if (state_filter.selected == STATE_PENDING && task.done) {
                return false;
            }
            if (state_filter.selected == STATE_COMPLETED && !task.done) {
                return false;
            }

            var query = search_entry.text.strip();
            if (query != "" && !task.title.casefold().contains(query.casefold())) {
                return false;
            }
            return true;
        }

        public bool can_reorder_tasks()
        {
            return group_selected && sort_mode() == Group.SORT_CUSTOM
                   && search_entry.text.strip() == "" && state_filter.selected == STATE_ALL;
        }

        // Recomputes the task metrics shown in the status bar.
        private void update_metrics()
        {
            uint total = controller.tasks.get_n_items();
            uint completed = 0;
            uint important = 0;
            for (uint index = 0; index < total; index++) {
                var task = (Task) controller.tasks.get_item(index);
                if (task.done) {
                    completed++;
                }
                if (task.important) {
                    important++;
                }
            }
            uint pending = total - completed;

            total_label.label = _("Total: %u").printf(total);
            pending_label.label = _("Pending: %u").printf(pending);
            completed_label.label = _("Completed: %u").printf(completed);
            important_label.label = _("Important: %u").printf(important);
        }

        public Gtk.Widget build_task_row(Task task, SubgroupSection section)
        {
            var row = new TaskRow(task);
            row.task_changed.connect(() => {
                // Filtering or sorting can remove this row, so update the
                // sections after the current row signal has finished.
                Idle.add(() => {
                    ensure_sections();
                    update_metrics();
                    refresh_filters();
                    refresh_sorts();
                    return Source.REMOVE;
                });
            });

            row.toggle_requested.connect((target) => controller.toggle(target));
            row.edit_requested.connect((target) => edit_requested(target));
            row.delete_requested.connect((target) => delete_requested(target));
            row.set_reorder_enabled(can_reorder_tasks());
            enable_drag_and_drop(row, task, section);
            return row;
        }

        // Lets the user reorder tasks by dragging a row onto another one.
        private void enable_drag_and_drop(TaskRow row, Task task, SubgroupSection section)
        {
            var source = new Gtk.DragSource() {
                actions = Gdk.DragAction.MOVE
            };

            source.prepare.connect((x, y) => {
                if (!can_reorder_tasks()) {
                    return null;
                }
                var value = Value(typeof (Task));
                value.set_object(task);
                return new Gdk.ContentProvider.for_value(value);
            });

            source.drag_begin.connect((drag) => {
                source.set_icon(new Gtk.WidgetPaintable(row), 0, 0);
                row.add_css_class("drag-source");
            });

            source.drag_cancel.connect((drag, reason) => {
                row.remove_css_class("drag-source");
                return false;
            });

            source.drag_end.connect((drag, delete_data) => {
                row.remove_css_class("drag-source");
            });

            row.add_controller(source);

            var target = new Gtk.DropTarget(typeof (Task), Gdk.DragAction.MOVE);

            target.drop.connect((value, x, y) => {
                if (!can_reorder_tasks()) {
                    return false;
                }
                var dragged = value.get_object() as Task;
                if (dragged == null) {
                    return false;
                }
                handle_task_drop(dragged, section,
                section.index_for(task, y > row.get_height() / 2));
                return true;
            });

            target.enter.connect((drop, x, y) => {
                set_drop_css_classes(row, y);
                return Gdk.DragAction.MOVE;
            });

            target.motion.connect((drop, x, y) => {
                set_drop_css_classes(row, y);
                return Gdk.DragAction.MOVE;
            });

            target.leave.connect(() => {
                row.remove_css_class("upper-drop");
                row.remove_css_class("lower-drop");
            });

            row.add_controller(target);
        }

        private void handle_task_drop(Task dragged, SubgroupSection target_section, int index)
        {
            if (!can_reorder_tasks()) {
                return;
            }

            var insert_index = index;
            var source_section = section_for_subgroup(dragged.subgroup_id);
            if (source_section != null && source_section == target_section) {
                var source_index = index_of(source_section.ordered_task_ids(), dragged.id);
                if (source_index >= 0 && source_index < insert_index) {
                    insert_index--;
                }
            }
            if (insert_index < 0) {
                insert_index = 0;
            }

            int[] ordered_ids = {};
            var inserted = false;
            foreach (var section in sections) {
                var section_ids = section.ordered_task_ids();
                if (section == target_section) {
                    var visible_position = 0;
                    foreach (var id in section_ids) {
                        if (id == dragged.id) {
                            continue;
                        }
                        if (!inserted && visible_position == insert_index) {
                            ordered_ids += dragged.id;
                            inserted = true;
                        }
                        ordered_ids += id;
                        visible_position++;
                    }
                    if (!inserted) {
                        ordered_ids += dragged.id;
                        inserted = true;
                    }
                } else {
                    foreach (var id in section_ids) {
                        if (id != dragged.id) {
                            ordered_ids += id;
                        }
                    }
                }
            }

            if (!inserted) {
                ordered_ids += dragged.id;
            }

            if (dragged.subgroup_id != target_section.subgroup_id) {
                controller.move_to_subgroup(dragged, target_section.subgroup_id);
            }
            controller.apply_order(ordered_ids);
            refresh_filters();
            refresh_sorts();
        }

        private SubgroupSection? section_for_subgroup(int subgroup_id)
        {
            foreach (var section in sections) {
                if (section.subgroup_id == subgroup_id) {
                    return section;
                }
            }
            return null;
        }

        private static int index_of(int[] ids, int id)
        {
            for (var index = 0; index < ids.length; index++) {
                if (ids[index] == id) {
                    return index;
                }
            }
            return -1;
        }

        private static void set_drop_css_classes(TaskRow row, double y)
        {
            if (y < row.get_height() / 2) {
                row.add_css_class("upper-drop");
                row.remove_css_class("lower-drop");
            } else {
                row.add_css_class("lower-drop");
                row.remove_css_class("upper-drop");
            }
        }

        private void refresh_filters()
        {
            foreach (var section in sections) {
                section.refresh_filter();
            }
        }

        private void refresh_sorts()
        {
            foreach (var section in sections) {
                section.refresh_sort();
            }
        }

        private void update_reorder_enabled()
        {
            var enabled = can_reorder_tasks();
            foreach (var section in sections) {
                section.set_reorder_enabled(enabled);
            }
        }

        // Rebuilds the sections if a task moved in or out of the group itself.
        // That section only exists while the group has tasks without subgroup.
        private void schedule_section_check()
        {
            Idle.add(() => {
                ensure_sections();
                return Source.REMOVE;
            });
        }

        private void ensure_sections()
        {
            if (!group_selected) {
                return;
            }

            var expected = 1;
            if (subgroup_controller.count() > 0) {
                expected = (int) subgroup_controller.count();
                if (controller.count_tasks_in_subgroup(Subgroup.NO_SUBGROUP) > 0) {
                    expected++;
                }
            }

            if (sections.length != expected) {
                rebuild_sections();
            }
        }

        private void rebuild_sections()
        {
            while (sections_box.get_first_child() != null) {
                sections_box.remove(sections_box.get_first_child());
            }
            sections = {};

            if (!group_selected) {
                return;
            }

            if (subgroup_controller.count() == 0) {
                add_section(null, false);
            } else {
                for (uint index = 0; index < subgroup_controller.subgroups.get_n_items(); index++) {
                    add_section((Subgroup) subgroup_controller.subgroups.get_item(index), true);
                }
                // Defensive section for tasks without a subgroup in a group
                // that already has subgroups.
                if (controller.count_tasks_in_subgroup(Subgroup.NO_SUBGROUP) > 0) {
                    add_section(null, true);
                }
            }

            update_reorder_enabled();
        }

        private void add_section(Subgroup? subgroup, bool show_header)
        {
            var section = new SubgroupSection(this, controller.tasks, subgroup, show_header);
            section.create_task_requested.connect((subgroup_id) => {
                create_subgroup_task_requested(subgroup_id);
            });
            section.edit_requested.connect((target) => edit_subgroup_requested(target));
            section.delete_requested.connect((target) => delete_subgroup_requested(target));
            section.move_requested.connect((dragged, target, after) => {
                // Reordering rebuilds the sections, so wait until the drop
                // gesture has finished before destroying its widgets.
                Idle.add(() => {
                    subgroup_controller.move(dragged, target, after);
                    return Source.REMOVE;
                });
            });
            section.task_dropped.connect((dragged, subgroup_id, index) => {
                Idle.add(() => {
                    handle_task_drop(dragged, section, index);
                    return Source.REMOVE;
                });
            });

            sections += section;
            sections_box.append(section);
        }

        private void sync_sort_dropdown()
        {
            syncing_sort_dropdown = true;
            var mode = sort_mode();
            if (mode == Group.SORT_PRIORITY) {
                sort_dropdown.selected = SORT_UI_PRIORITY;
            } else if (mode == Group.SORT_CREATED) {
                sort_dropdown.selected = SORT_UI_CREATED;
            } else {
                sort_dropdown.selected = SORT_UI_CUSTOM;
            }
            syncing_sort_dropdown = false;
        }

        private void on_sort_changed()
        {
            if (syncing_sort_dropdown || !group_selected || current_group == null) {
                return;
            }

            int mode;
            var selected = sort_dropdown.selected;
            if (selected == SORT_UI_PRIORITY) {
                mode = Group.SORT_PRIORITY;
            } else if (selected == SORT_UI_CREATED) {
                mode = Group.SORT_CREATED;
            } else {
                mode = Group.SORT_CUSTOM;
            }

            if (current_group.sort_mode == mode) {
                return;
            }
            current_group.sort_mode = mode;
            refresh_sorts();
            update_reorder_enabled();
            sort_mode_changed(mode);
        }

        private void section_provider_setup()
        {
            var display = Gdk.Display.get_default();
            if (display == null) {
                return;
            }

            subgroup_provider.load_from_string(
                """
                .subgroup-header {
                  border-radius: 6px;
                }

                .subgroup-header:focus-visible {
                  outline: 2px solid @accent_bg_color;
                  outline-offset: -2px;
                }

                .subgroup-color-dot {
                  border-radius: 9999px;
                }

                .low-priority { 
                    color: #b164ff; 
                }

                .very-low-priority { 
                    color: #5e94ff; 
                }

                .upper-drop, .lower-drop {
                    box-shadow: none;
                }

                .upper-drop:not(.drag-source) {
                    border-top: solid 2px var(--accent-bg-color);
                }
  
                .lower-drop:not(.drag-source) {
                    border-bottom: solid 2px var(--accent-bg-color);
                }
            """);
            Gtk.StyleContext.add_provider_for_display(
                display, subgroup_provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION);
        }
    }
}
