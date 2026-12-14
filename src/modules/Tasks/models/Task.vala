namespace Queue.Tasks {

    // Data layer for tasks. The only place that runs SQL for tasks.
    public class Task : Object
    {

        public const int PRIORITY_VERY_LOW = 0;
        public const int PRIORITY_LOW = 1;
        public const int PRIORITY_NORMAL = 2;
        public const int PRIORITY_HIGH = 3;
        public const int PRIORITY_VERY_HIGH = 4;

        // A task with no subgroup stores NULL in the database.
        public const int NO_SUBGROUP = 0;

        public int id { get; set; }
        public int group_id { get; set; }
        public int subgroup_id { get; set; default = NO_SUBGROUP; }
        public string title { get; set; }
        public string description { get; set; default = ""; }
        public bool done { get; set; }
        public bool important { get; set; default = false; }
        public string completed_at { get; set; default = ""; }
        public string color { get; set; default = ""; }
        public int priority { get; set; default = PRIORITY_NORMAL; }
        public int position { get; set; default = 0; }
        public string created_at { get; set; default = ""; }

        public static GLib.List<Task> for_group(Database database, int group_id)
        {
            var tasks = new GLib.List<Task> ();

            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "SELECT id, group_id, subgroup_id, title, description, done, important, completed_at, "
                + "color, priority, position, created_at FROM tasks WHERE group_id = ? ORDER BY position, id;",
                -1,
                out statement);
            statement.bind_int(1, group_id);

            while (statement.step() == Sqlite.ROW) {
                var task = new Task();
                task.id = statement.column_int(0);
                task.group_id = statement.column_int(1);
                task.subgroup_id = statement.column_type(2) == Sqlite.NULL
                    ? NO_SUBGROUP : statement.column_int(2);
                task.title = statement.column_text(3);
                task.description = statement.column_text(4);
                task.done = statement.column_int(5) != 0;
                task.important = statement.column_int(6) != 0;
                task.completed_at = statement.column_text(7);
                task.color = statement.column_text(8);
                task.priority = statement.column_int(9);
                task.position = statement.column_int(10);
                task.created_at = statement.column_text(11);
                tasks.append(task);
            }

            return tasks;
        }

        public static Task create(Database database, int group_id, string title, string description,
            bool important, string color = "", int priority = PRIORITY_NORMAL,
            int subgroup_id = NO_SUBGROUP)
        {
            var position = next_position(database, group_id);

            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "INSERT INTO tasks (group_id, subgroup_id, title, description, important, color, priority, position) "
                + "VALUES (?, ?, ?, ?, ?, ?, ?, ?);",
                -1, out statement);
            statement.bind_int(1, group_id);
            bind_subgroup(statement, 2, subgroup_id);
            statement.bind_text(3, title);
            statement.bind_text(4, description);
            statement.bind_int(5, important ? 1 : 0);
            statement.bind_text(6, color);
            statement.bind_int(7, priority);
            statement.bind_int(8, position);
            statement.step();

            var task = new Task();
            task.id = (int) database.connection.last_insert_rowid();
            task.group_id = group_id;
            task.subgroup_id = subgroup_id;
            task.title = title;
            task.description = description;
            task.done = false;
            task.important = important;
            task.color = color;
            task.priority = priority;
            task.position = position;
            return task;
        }

        public static void update(Database database, int id, string title, string description,
            bool important, string color = "", int priority = PRIORITY_NORMAL)
        {
            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "UPDATE tasks SET title = ?, description = ?, important = ?, color = ?, priority = ? WHERE id = ?;",
                -1, out statement);
            statement.bind_text(1, title);
            statement.bind_text(2, description);
            statement.bind_int(3, important ? 1 : 0);
            statement.bind_text(4, color);
            statement.bind_int(5, priority);
            statement.bind_int(6, id);
            statement.step();
        }

        // Moves a task to another subgroup (or to the group itself) and appends
        // it after the existing tasks. Returns the new position.
        public static int move_to_subgroup(Database database, int id, int group_id, int subgroup_id)
        {
            var position = next_position(database, group_id, id);

            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "UPDATE tasks SET subgroup_id = ?, position = ? WHERE id = ?;",
                -1, out statement);
            bind_subgroup(statement, 1, subgroup_id);
            statement.bind_int(2, position);
            statement.bind_int(3, id);
            statement.step();

            return position;
        }

        public static string mark_done(Database database, int id, bool done)
        {
            var completed_at = done ? new DateTime.now_utc().format("%Y-%m-%d %H:%M:%S") : "";

            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "UPDATE tasks SET done = ?, completed_at = ? WHERE id = ?;", -1, out statement);
            statement.bind_int(1, done ? 1 : 0);
            statement.bind_text(2, completed_at);
            statement.bind_int(3, id);
            statement.step();

            return completed_at;
        }

        public static void restore_completion(Database database, int id, bool done, string completed_at)
        {
            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "UPDATE tasks SET done = ?, completed_at = ? WHERE id = ?;", -1, out statement);
            statement.bind_int(1, done ? 1 : 0);
            statement.bind_text(2, completed_at);
            statement.bind_int(3, id);
            statement.step();
        }

        public static void restore_created_at(Database database, int id, string created_at)
        {
            if (created_at == "") {
                return;
            }

            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "UPDATE tasks SET created_at = ? WHERE id = ?;", -1, out statement);
            statement.bind_text(1, created_at);
            statement.bind_int(2, id);
            statement.step();
        }

        public static void destroy(Database database, int id)
        {
            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "DELETE FROM tasks WHERE id = ?;", -1, out statement);
            statement.bind_int(1, id);
            statement.step();
        }

        public static void reorder(Database database, int[] ordered_ids)
        {
            database.connection.exec("BEGIN TRANSACTION;");

            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "UPDATE tasks SET position = ? WHERE id = ?;", -1, out statement);
            for (int position = 0; position < ordered_ids.length; position++) {
                statement.reset();
                statement.bind_int(1, position);
                statement.bind_int(2, ordered_ids[position]);
                statement.step();
            }

            database.connection.exec("COMMIT;");
        }

        private static int next_position(Database database, int group_id, int excluded_id = -1)
        {
            Sqlite.Statement statement;
            database.connection.prepare_v2(
                "SELECT COALESCE(MAX(position), -1) + 1 FROM tasks WHERE group_id = ? AND id <> ?;",
                -1, out statement);
            statement.bind_int(1, group_id);
            statement.bind_int(2, excluded_id);
            statement.step();
            return statement.column_int(0);
        }

        private static void bind_subgroup(Sqlite.Statement statement, int index, int subgroup_id)
        {
            if (subgroup_id == NO_SUBGROUP) {
                statement.bind_null(index);
            } else {
                statement.bind_int(index, subgroup_id);
            }
        }
    }
}
