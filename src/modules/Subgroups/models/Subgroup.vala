namespace Queue.Subgroups {

    // Data layer for subgroups. The only place that runs SQL for subgroups.
    public class Subgroup : Object
    {

        public const int NO_SUBGROUP = 0;

        public int id { get; set; }
        public int group_id { get; set; }
        public string name { get; set; }
        public string color { get; set; default = ""; }
        public int position { get; set; default = 0; }
        public string created_at { get; set; default = ""; }

        public static GLib.List<Subgroup> all_for_group(Database database, int group_id)
        {
            var subgroups = new GLib.List<Subgroup> ();

            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "SELECT id, group_id, name, color, position, created_at FROM subgroups "
                + "WHERE group_id = ? ORDER BY position, id;",
                -1, out statement);
            statement.bind_int(1, group_id);

            while (statement.step() == Sqlite.ROW) {
                var subgroup = new Subgroup();
                subgroup.id = statement.column_int(0);
                subgroup.group_id = statement.column_int(1);
                subgroup.name = statement.column_text(2);
                subgroup.color = statement.column_text(3);
                subgroup.position = statement.column_int(4);
                subgroup.created_at = statement.column_text(5);
                subgroups.append(subgroup);
            }

            return subgroups;
        }

        public static Subgroup create(Database database, int group_id, string name, string color)
        {
            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "INSERT INTO subgroups (group_id, name, color, position) VALUES (?, ?, ?, "
                + "(SELECT COALESCE(MAX(position), -1) + 1 FROM subgroups WHERE group_id = ?));",
                -1, out statement);
            statement.bind_int(1, group_id);
            statement.bind_text(2, name);
            statement.bind_text(3, color);
            statement.bind_int(4, group_id);
            statement.step();

            var subgroup = new Subgroup();
            subgroup.id = (int) database.connection.last_insert_rowid();
            subgroup.group_id = group_id;
            subgroup.name = name;
            subgroup.color = color;
            return subgroup;
        }

        public static void update(Database database, int id, string name, string color)
        {
            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "UPDATE subgroups SET name = ?, color = ? WHERE id = ?;", -1, out statement);
            statement.bind_text(1, name);
            statement.bind_text(2, color);
            statement.bind_int(3, id);
            statement.step();
        }

        public static int count_for_group(Database database, int group_id)
        {
            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "SELECT COUNT(*) FROM subgroups WHERE group_id = ?;", -1, out statement);
            statement.bind_int(1, group_id);
            statement.step();
            return statement.column_int(0);
        }

        public static bool belongs_to_group(Database database, int id, int group_id)
        {
            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "SELECT COUNT(*) FROM subgroups WHERE id = ? AND group_id = ?;", -1, out statement);
            statement.bind_int(1, id);
            statement.bind_int(2, group_id);
            statement.step();
            return statement.column_int(0) > 0;
        }

        // Moves every task of the group into the given subgroup. Used when the
        // first subgroup is created.
        public static void assign_all_tasks(Database database, int group_id, int subgroup_id)
        {
            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "UPDATE tasks SET subgroup_id = ? WHERE group_id = ?;", -1, out statement);
            statement.bind_int(1, subgroup_id);
            statement.bind_int(2, group_id);
            statement.step();
        }

        // Removes a subgroup after moving its tasks to another subgroup, or to
        // the group itself when destination_id is NO_SUBGROUP.
        public static void destroy_with_destination(Database database, int id, int group_id,
            int destination_id)
        {
            var offset = next_position(database, group_id, destination_id);

            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "UPDATE tasks SET subgroup_id = ?, position = position + ? WHERE subgroup_id = ?;",
                -1, out statement);
            if (destination_id == NO_SUBGROUP) {
                statement.bind_null(1);
            } else {
                statement.bind_int(1, destination_id);
            }
            statement.bind_int(2, offset);
            statement.bind_int(3, id);
            statement.step();

            database.connection.prepare_v2(
                "DELETE FROM subgroups WHERE id = ?;", -1, out statement);
            statement.bind_int(1, id);
            statement.step();
        }

        public static int task_count(Database database, int subgroup_id)
        {
            Sqlite.Statement statement;
            if (subgroup_id == NO_SUBGROUP) {
                database.connection.prepare_v2(
                    "SELECT COUNT(*) FROM tasks WHERE subgroup_id IS NULL;", -1, out statement);
            } else {
                database.connection.prepare_v2(
                    "SELECT COUNT(*) FROM tasks WHERE subgroup_id = ?;", -1, out statement);
                statement.bind_int(1, subgroup_id);
            }
            statement.step();
            return statement.column_int(0);
        }

        public static void reorder(Database database, int[] ordered_ids)
        {
            database.connection.exec("BEGIN TRANSACTION;");

            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "UPDATE subgroups SET position = ? WHERE id = ?;", -1, out statement);
            for (int position = 0; position < ordered_ids.length; position++) {
                statement.reset();
                statement.bind_int(1, position);
                statement.bind_int(2, ordered_ids[position]);
                statement.step();
            }

            database.connection.exec("COMMIT;");
        }

        private static int next_position(Database database, int group_id, int subgroup_id)
        {
            Sqlite.Statement statement;
            if (subgroup_id == NO_SUBGROUP) {
                database.connection.prepare_v2(
                    "SELECT COALESCE(MAX(position), -1) + 1 FROM tasks "
                    + "WHERE group_id = ? AND subgroup_id IS NULL;",
                    -1, out statement);
                statement.bind_int(1, group_id);
            } else {
                database.connection.prepare_v2(
                    "SELECT COALESCE(MAX(position), -1) + 1 FROM tasks WHERE subgroup_id = ?;",
                    -1, out statement);
                statement.bind_int(1, subgroup_id);
            }
            statement.step();
            return statement.column_int(0);
        }
    }
}
