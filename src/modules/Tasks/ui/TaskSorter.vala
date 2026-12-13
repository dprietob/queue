using Queue.Groups;

namespace Queue.Tasks {

    // Orders tasks inside a subgroup section according to the group's chosen
    // sort mode. Completed tasks can be pushed after pending ones.
    public class TaskSorter : Gtk.Sorter
    {

        public int mode { get; set; default = Group.SORT_CUSTOM; }
        public bool completed_to_end { get; set; default = false; }

        public override Gtk.Ordering compare(GLib.Object? item1, GLib.Object? item2)
        {
            var first = item1 as Task;
            var second = item2 as Task;
            if (first == null || second == null) {
                return Gtk.Ordering.EQUAL;
            }

            if (completed_to_end && first.done != second.done) {
                return first.done ? Gtk.Ordering.LARGER : Gtk.Ordering.SMALLER;
            }

            switch (mode) {
            case Group.SORT_PRIORITY:
                if (first.priority != second.priority) {
                    return first.priority > second.priority
                        ? Gtk.Ordering.SMALLER : Gtk.Ordering.LARGER;
                }
                break;

            case Group.SORT_CREATED:
                var date_order = strcmp(first.created_at, second.created_at);
                if (date_order != 0) {
                    return date_order > 0 ? Gtk.Ordering.SMALLER : Gtk.Ordering.LARGER;
                }
                if (first.id != second.id) {
                    return first.id > second.id
                        ? Gtk.Ordering.SMALLER : Gtk.Ordering.LARGER;
                }
                break;

            default:
                break;
            }

            if (first.position != second.position) {
                return first.position < second.position
                    ? Gtk.Ordering.SMALLER : Gtk.Ordering.LARGER;
            }
            if (first.id != second.id) {
                return first.id < second.id
                    ? Gtk.Ordering.SMALLER : Gtk.Ordering.LARGER;
            }
            return Gtk.Ordering.EQUAL;
        }

        public override Gtk.SorterOrder get_order()
        {
            return Gtk.SorterOrder.TOTAL;
        }
    }
}
