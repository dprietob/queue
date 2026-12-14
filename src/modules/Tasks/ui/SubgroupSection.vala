using Queue.Subgroups;

namespace Queue.Tasks {

    // A subsection of the task panel. With subgroups it shows a header and the
    // tasks assigned to that subgroup; without subgroups it behaves as the
    // original flat task list.
    public class SubgroupSection : Gtk.Box
    {

        private TaskListPanel panel;
        private Gtk.ListBox list_box;
        private Gtk.CustomFilter filter;
        private Gtk.FilterListModel filtered_model;
        private Gtk.SortListModel sorted_model;
        private TaskSorter sorter;
        private Gtk.Label? count_label;
        private Gtk.Label empty_label;
        private Gtk.Box? header;
        private Gtk.Box? color_dot;
        private Gtk.CssProvider color_provider = new Gtk.CssProvider();

        public Subgroup? subgroup { get; private set; }
        public int subgroup_id { get; private set; }
        public bool has_header { get; private set; }

        public signal void create_task_requested(int subgroup_id);
        public signal void edit_requested(Subgroup subgroup);
        public signal void delete_requested(Subgroup subgroup);
        public signal void move_requested(Subgroup dragged, Subgroup target, bool after);
        public signal void task_dropped(Task dragged, int target_subgroup_id, int index);

        public SubgroupSection (TaskListPanel panel, GLib.ListModel tasks, Subgroup? subgroup,
            bool show_header)
        {
            Object(orientation: Gtk.Orientation.VERTICAL, spacing: 6);

            this.panel = panel;
            this.subgroup = subgroup;
            this.subgroup_id = subgroup == null ? Subgroup.NO_SUBGROUP : subgroup.id;
            this.has_header = show_header;

            if (show_header) {
                header = build_header();
                append(header);
            }

            list_box = new Gtk.ListBox() {
                selection_mode = Gtk.SelectionMode.NONE,
                valign = Gtk.Align.START
            };
            list_box.add_css_class("boxed-list");
            append(list_box);

            empty_label = new Gtk.Label(_("No tasks")) {
                xalign = 0,
                margin_start = 18,
                margin_top = 6,
                margin_bottom = 6,
                visible = false
            };
            empty_label.add_css_class("dim-label");
            empty_label.add_css_class("caption");
            append(empty_label);

            filter = new Gtk.CustomFilter((item) => {
                var task = item as Task;
                return task != null && panel.task_matches(task, subgroup_id);
            });
            filtered_model = new Gtk.FilterListModel(tasks, filter);

            sorter = new TaskSorter();
            sorter.mode = panel.sort_mode();
            sorter.completed_to_end = panel.completed_to_end();
            sorted_model = new Gtk.SortListModel(filtered_model, sorter);

            list_box.bind_model(sorted_model, (item) => panel.build_task_row((Task) item, this));
            filtered_model.items_changed.connect(update_empty_state);
            update_empty_state();

            if (show_header && subgroup != null) {
                enable_subgroup_drag_and_drop();
            }
        }

        public int[] ordered_task_ids()
        {
            int[] ids = {};
            for (uint index = 0; index < sorted_model.get_n_items(); index++) {
                ids += ((Task) sorted_model.get_item(index)).id;
            }
            return ids;
        }

        public int index_for(Task task, bool after)
        {
            for (uint index = 0; index < sorted_model.get_n_items(); index++) {
                if ((Task) sorted_model.get_item(index) == task) {
                    return (int) index + (after ? 1 : 0);
                }
            }
            return (int) sorted_model.get_n_items();
        }

        public void refresh_filter()
        {
            filter.changed(Gtk.FilterChange.DIFFERENT);
        }

        public void refresh_sort()
        {
            sorter.mode = panel.sort_mode();
            sorter.completed_to_end = panel.completed_to_end();
            sorter.changed(Gtk.SorterChange.DIFFERENT);
        }

        public void set_reorder_enabled(bool enabled)
        {
            var child = list_box.get_first_child();
            while (child != null) {
                if (child is TaskRow) {
                    ((TaskRow) child).set_reorder_enabled(enabled);
                }
                child = child.get_next_sibling();
            }
        }

        private Gtk.Box build_header()
        {
            var container = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 8) {
                focusable = true,
                margin_top = 6,
                margin_bottom = 6,
                margin_start = 12,
                margin_end = 6
            };
            container.add_css_class("subgroup-header");

            var drag_handle = new Gtk.Image.from_icon_name("list-drag-handle-symbolic");
            drag_handle.add_css_class("dim-label");
            drag_handle.tooltip_text = _("Drag to reorder subgroups");
            drag_handle.visible = subgroup != null;
            container.append(drag_handle);

            color_dot = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 0);
            color_dot.set_size_request(12, 12);
            color_dot.valign = Gtk.Align.CENTER;
            color_dot.add_css_class("subgroup-color-dot");
            color_dot.visible = subgroup != null && subgroup.color != "";
            color_dot.get_style_context().add_provider(
                color_provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION);
            if (subgroup != null && subgroup.color != "") {
                color_provider.load_from_string(
                    ".subgroup-color-dot { background-color: %s; border-radius: 9999px; }"
                    .printf(subgroup.color));
            }
            container.append(color_dot);

            var name_label = new Gtk.Label(subgroup == null ? _("No subgroup") : subgroup.name) {
                hexpand = true,
                xalign = 0,
                ellipsize = Pango.EllipsizeMode.END
            };
            name_label.add_css_class("title-4");
            container.append(name_label);

            var click = new Gtk.GestureClick();
            click.pressed.connect(() => container.grab_focus());
            name_label.add_controller(click);

            count_label = new Gtk.Label("0") {
                valign = Gtk.Align.CENTER
            };
            count_label.add_css_class("dim-label");
            count_label.add_css_class("caption");
            container.append(count_label);

            if (subgroup != null) {
                var add_button = new Gtk.Button.from_icon_name("list-add-symbolic") {
                    tooltip_text = _("New task in this subgroup"),
                    valign = Gtk.Align.CENTER
                };
                add_button.add_css_class("flat");
                add_button.clicked.connect(() => create_task_requested(subgroup_id));
                container.append(add_button);

                var menu_button = new Gtk.MenuButton() {
                    icon_name = "view-more-symbolic",
                    tooltip_text = _("Subgroup options"),
                    valign = Gtk.Align.CENTER
                };
                menu_button.add_css_class("flat");
                menu_button.popover = build_menu();
                container.append(menu_button);

                var actions = new SimpleActionGroup();
                var edit_action = new SimpleAction("edit", null);
                edit_action.activate.connect(() => edit_requested(subgroup));
                actions.add_action(edit_action);
                var delete_action = new SimpleAction("delete", null);
                delete_action.activate.connect(() => delete_requested(subgroup));
                actions.add_action(delete_action);
                container.insert_action_group("row", actions);
            }

            return container;
        }

        private Gtk.Popover build_menu()
        {
            var popover = new Gtk.Popover();

            var box = new Gtk.Box(Gtk.Orientation.VERTICAL, 6) {
                margin_top = 6,
                margin_bottom = 6,
                margin_start = 6,
                margin_end = 6
            };

            var edit_button = new Gtk.Button.with_label(_("Edit"));
            edit_button.add_css_class("flat");
            edit_button.clicked.connect(() => {
                popover.popdown();
                edit_requested(subgroup);
            });
            box.append(edit_button);

            var delete_button = new Gtk.Button.with_label(_("Delete"));
            delete_button.add_css_class("destructive-action");
            delete_button.clicked.connect(() => {
                popover.popdown();
                delete_requested(subgroup);
            });
            box.append(delete_button);

            popover.child = box;
            return popover;
        }

        private void enable_subgroup_drag_and_drop()
        {
            if (subgroup == null || header == null) {
                return;
            }

            var source = new Gtk.DragSource() {
                actions = Gdk.DragAction.MOVE
            };
            source.prepare.connect((x, y) => {
                var value = Value(typeof (Subgroup));
                value.set_object(subgroup);
                return new Gdk.ContentProvider.for_value(value);
            });
            source.drag_begin.connect((drag) => {
                source.set_icon(new Gtk.WidgetPaintable(header), 0, 0);
            });
            header.add_controller(source);

            var target = new Gtk.DropTarget(typeof (Subgroup), Gdk.DragAction.MOVE);
            target.drop.connect((value, x, y) => {
                var dragged = value.get_object() as Subgroup;
                if (dragged == null || dragged == subgroup) {
                    return false;
                }
                move_requested(dragged, subgroup, y > header.get_height() / 2);
                return true;
            });
            target.enter.connect((drop, x, y) => {
                set_drop_classes(y);
                return Gdk.DragAction.MOVE;
            });
            target.motion.connect((drop, x, y) => {
                set_drop_classes(y);
                return Gdk.DragAction.MOVE;
            });
            target.leave.connect(() => {
                header.remove_css_class("upper-drop");
                header.remove_css_class("lower-drop");
            });
            header.add_controller(target);

            var task_target = new Gtk.DropTarget(typeof (Task), Gdk.DragAction.MOVE);
            task_target.drop.connect((value, x, y) => {
                if (!panel.can_reorder_tasks()) {
                    return false;
                }
                var dragged = value.get_object() as Task;
                if (dragged == null) {
                    return false;
                }
                task_dropped(dragged, subgroup_id, (int) sorted_model.get_n_items());
                return true;
            });
            header.add_controller(task_target);
        }

        private void set_drop_classes(double y)
        {
            if (header == null) {
                return;
            }
            if (y < header.get_height() / 2) {
                header.add_css_class("upper-drop");
                header.remove_css_class("lower-drop");
            } else {
                header.add_css_class("lower-drop");
                header.remove_css_class("upper-drop");
            }
        }

        private void update_empty_state()
        {
            var count = (int) filtered_model.get_n_items();
            if (count_label != null) {
                count_label.label = "%d".printf(count);
            }
            empty_label.visible = count == 0;
        }
    }
}
