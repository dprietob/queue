namespace Queue.Backup {

    // In-memory representation of a backed-up task.
    public class BackupTask : Object
    {
        public string title { get; set; default = ""; }
        public string description { get; set; default = ""; }
        public bool done { get; set; default = false; }
        public bool important { get; set; default = false; }
        public string completed_at { get; set; default = ""; }
        public string color { get; set; default = ""; }
        public int priority { get; set; default = Queue.Tasks.Task.PRIORITY_NORMAL; }
        public string created_at { get; set; default = ""; }
    }

    // In-memory representation of a backed-up subgroup with its tasks.
    public class BackupSubgroup : Object
    {
        public string name { get; set; default = ""; }
        public string color { get; set; default = ""; }
        public BackupTask[] tasks = {};
    }

    // In-memory representation of a backed-up group with its tasks and
    // subgroups. Tasks without a subgroup are stored in the group itself.
    public class BackupGroup : Object
    {
        public string name { get; set; default = ""; }
        public string color { get; set; default = ""; }
        public bool completed_to_end { get; set; default = false; }
        public int sort_mode { get; set; default = Queue.Groups.Group.SORT_CUSTOM; }
        public BackupTask[] tasks = {};
        public BackupSubgroup[] subgroups = {};
    }

    // Converts the backup data to and from its JSON representation. Version 2
    // adds task options and subgroups; version 1 files are still readable.
    public class BackupSerializer : Object
    {

        private const int FORMAT_VERSION = 2;

        public string to_json(BackupGroup[] groups)
        {
            var builder = new Json.Builder();
            builder.begin_object();

            builder.set_member_name("version");
            builder.add_int_value(FORMAT_VERSION);

            builder.set_member_name("groups");
            builder.begin_array();
            foreach (var group in groups) {
                write_group(builder, group);
            }
            builder.end_array();

            builder.end_object();

            var generator = new Json.Generator();
            generator.set_root(builder.get_root());
            generator.pretty = true;
            return generator.to_data(null);
        }

        public BackupGroup[] from_json(string contents) throws Error
        {
            var parser = new Json.Parser();
            parser.load_from_data(contents);

            var root = parser.get_root();
            if (root == null || root.get_node_type() != Json.NodeType.OBJECT) {
                throw new IOError.INVALID_DATA(_("The backup file is not valid."));
            }

            var root_object = root.get_object();
            if (!root_object.has_member("groups")) {
                return {};
            }

            BackupGroup[] groups = {};
            foreach (var group_node in root_object.get_array_member("groups").get_elements()) {
                groups += read_group(group_node.get_object());
            }
            return groups;
        }

        private void write_group(Json.Builder builder, BackupGroup group)
        {
            builder.begin_object();

            builder.set_member_name("name");
            builder.add_string_value(group.name);
            builder.set_member_name("color");
            builder.add_string_value(group.color);
            builder.set_member_name("completed_to_end");
            builder.add_boolean_value(group.completed_to_end);
            builder.set_member_name("sort_mode");
            builder.add_string_value(Queue.Groups.Group.sort_mode_to_string(group.sort_mode));

            builder.set_member_name("tasks");
            write_tasks(builder, group.tasks);

            builder.set_member_name("subgroups");
            builder.begin_array();
            foreach (var subgroup in group.subgroups) {
                builder.begin_object();
                builder.set_member_name("name");
                builder.add_string_value(subgroup.name);
                builder.set_member_name("color");
                builder.add_string_value(subgroup.color);
                builder.set_member_name("tasks");
                write_tasks(builder, subgroup.tasks);
                builder.end_object();
            }
            builder.end_array();

            builder.end_object();
        }

        private void write_tasks(Json.Builder builder, BackupTask[] tasks)
        {
            builder.begin_array();
            foreach (var task in tasks) {
                builder.begin_object();
                builder.set_member_name("title");
                builder.add_string_value(task.title);
                builder.set_member_name("description");
                builder.add_string_value(task.description);
                builder.set_member_name("done");
                builder.add_boolean_value(task.done);
                builder.set_member_name("important");
                builder.add_boolean_value(task.important);
                builder.set_member_name("completed_at");
                builder.add_string_value(task.completed_at);
                builder.set_member_name("color");
                builder.add_string_value(task.color);
                builder.set_member_name("priority");
                builder.add_int_value(task.priority);
                builder.set_member_name("created_at");
                builder.add_string_value(task.created_at);
                builder.end_object();
            }
            builder.end_array();
        }

        private BackupGroup read_group(Json.Object group_object)
        {
            var group = new BackupGroup();
            if (group_object.has_member("name")) {
                group.name = group_object.get_string_member("name");
            }
            if (group_object.has_member("color")) {
                group.color = group_object.get_string_member("color");
            }
            if (group_object.has_member("completed_to_end")) {
                group.completed_to_end = group_object.get_boolean_member("completed_to_end");
            }
            if (group_object.has_member("sort_mode")) {
                group.sort_mode = Queue.Groups.Group.sort_mode_from_string(
                    group_object.get_string_member("sort_mode"));
            }

            BackupTask[] tasks = {};
            if (group_object.has_member("tasks")) {
                foreach (var task_node in group_object.get_array_member("tasks").get_elements()) {
                    tasks += read_task(task_node.get_object());
                }
            }
            group.tasks = tasks;

            BackupSubgroup[] subgroups = {};
            if (group_object.has_member("subgroups")) {
                foreach (var subgroup_node in group_object.get_array_member("subgroups")
                    .get_elements()) {
                    subgroups += read_subgroup(subgroup_node.get_object());
                }
            }
            group.subgroups = subgroups;
            return group;
        }

        private BackupSubgroup read_subgroup(Json.Object subgroup_object)
        {
            var subgroup = new BackupSubgroup();
            if (subgroup_object.has_member("name")) {
                subgroup.name = subgroup_object.get_string_member("name");
            }
            if (subgroup_object.has_member("color")) {
                subgroup.color = subgroup_object.get_string_member("color");
            }

            BackupTask[] tasks = {};
            if (subgroup_object.has_member("tasks")) {
                foreach (var task_node in subgroup_object.get_array_member("tasks")
                    .get_elements()) {
                    tasks += read_task(task_node.get_object());
                }
            }
            subgroup.tasks = tasks;
            return subgroup;
        }

        private BackupTask read_task(Json.Object task_object)
        {
            var task = new BackupTask();
            if (task_object.has_member("title")) {
                task.title = task_object.get_string_member("title");
            }
            if (task_object.has_member("description")) {
                task.description = task_object.get_string_member("description");
            }
            if (task_object.has_member("done")) {
                task.done = task_object.get_boolean_member("done");
            }
            if (task_object.has_member("important")) {
                task.important = task_object.get_boolean_member("important");
            }
            if (task_object.has_member("completed_at")) {
                task.completed_at = task_object.get_string_member("completed_at");
            }
            if (task_object.has_member("color")) {
                task.color = task_object.get_string_member("color");
            }
            if (task_object.has_member("priority")) {
                var priority = (int) task_object.get_int_member("priority");
                if (priority < Queue.Tasks.Task.PRIORITY_VERY_LOW) {
                    priority = Queue.Tasks.Task.PRIORITY_VERY_LOW;
                } else if (priority > Queue.Tasks.Task.PRIORITY_VERY_HIGH) {
                    priority = Queue.Tasks.Task.PRIORITY_VERY_HIGH;
                }
                task.priority = priority;
            }
            if (task_object.has_member("created_at")) {
                task.created_at = task_object.get_string_member("created_at");
            }
            return task;
        }
    }
}
