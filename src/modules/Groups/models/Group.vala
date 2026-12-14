namespace Queue.Groups {

    // Data layer for task groups. The only place that runs SQL for groups.
    public class Group : Object
    {

        public const int SORT_CUSTOM = 0;
        public const int SORT_PRIORITY = 1;
        public const int SORT_CREATED = 2;

        public int id { get; set; }
        public string name { get; set; }
        // CSS color string used as the row background. Empty means transparent.
        public string color { get; set; default = ""; }
        public bool completed_to_end { get; set; default = false; }
        public int sort_mode { get; set; default = SORT_CUSTOM; }

        public static GLib.List<Group> all(Database database)
        {
            var groups = new GLib.List<Group> ();

            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "SELECT id, name, color, completed_to_end, sort_mode FROM groups ORDER BY position, name COLLATE NOCASE;",
                -1,
                out statement);

            while (statement.step() == Sqlite.ROW) {
                var group = new Group();
                group.id = statement.column_int(0);
                group.name = statement.column_text(1);
                group.color = statement.column_text(2);
                group.completed_to_end = statement.column_int(3) != 0;
                group.sort_mode = statement.column_int(4);
                groups.append(group);
            }

            return groups;
        }

        public static Group create(Database database, string name, string color,
            bool completed_to_end = false, int sort_mode = SORT_CUSTOM)
        {
            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "INSERT INTO groups (name, color, completed_to_end, sort_mode, position) VALUES (?, ?, ?, ?, "
                + "(SELECT COALESCE(MAX(position), -1) + 1 FROM groups));", -1, out statement);
            statement.bind_text(1, name);
            statement.bind_text(2, color);
            statement.bind_int(3, completed_to_end ? 1 : 0);
            statement.bind_int(4, sort_mode);
            statement.step();

            var group = new Group();
            group.id = (int) database.connection.last_insert_rowid();
            group.name = name;
            group.color = color;
            group.completed_to_end = completed_to_end;
            group.sort_mode = sort_mode;
            return group;
        }

        public static void update(Database database, int id, string name, string color,
            bool completed_to_end)
        {
            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "UPDATE groups SET name = ?, color = ?, completed_to_end = ? WHERE id = ?;",
                -1, out statement);
            statement.bind_text(1, name);
            statement.bind_text(2, color);
            statement.bind_int(3, completed_to_end ? 1 : 0);
            statement.bind_int(4, id);
            statement.step();
        }

        public static void update_sort_mode(Database database, int id, int sort_mode)
        {
            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "UPDATE groups SET sort_mode = ? WHERE id = ?;", -1, out statement);
            statement.bind_int(1, sort_mode);
            statement.bind_int(2, id);
            statement.step();
        }

        public static void destroy(Database database, int id)
        {
            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "DELETE FROM groups WHERE id = ?;", -1, out statement);
            statement.bind_int(1, id);
            statement.step();
        }

        // Removes every group; their tasks and subgroups are deleted by the
        // ON DELETE CASCADE constraints.
        public static void destroy_all(Database database)
        {
            database.connection.exec("DELETE FROM groups;");
        }

        // Stores the given identifiers as the new ordering (index = position).
        public static void reorder(Database database, int[] ordered_ids)
        {
            database.connection.exec("BEGIN TRANSACTION;");

            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "UPDATE groups SET position = ? WHERE id = ?;", -1, out statement);
            for (int position = 0; position < ordered_ids.length; position++) {
                statement.reset();
                statement.bind_int(1, position);
                statement.bind_int(2, ordered_ids[position]);
                statement.step();
            }

            database.connection.exec("COMMIT;");
        }

        public static string sort_mode_to_string(int sort_mode)
        {
            switch (sort_mode) {
            case SORT_PRIORITY:
                return "priority";

            case SORT_CREATED:
                return "created";

            default:
                return "custom";
            }
        }

        public static int sort_mode_from_string(string value)
        {
            switch (value) {
            case "priority":
                return SORT_PRIORITY;

            case "created":
                return SORT_CREATED;

            default:
                return SORT_CUSTOM;
            }
        }
    }
}
