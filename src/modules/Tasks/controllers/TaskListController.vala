namespace Queue.Tasks {

    // Coordinates the task panel: it runs validators and actions for the
    // currently selected group, and keeps the bound list model up to date.
    public class TaskListController : Object
    {

        private ListTasksByGroupAction list_tasks_action;
        private CreateTaskAction create_task_action;
        private UpdateTaskAction update_task_action;
        private ToggleTaskAction toggle_task_action;
        private DeleteTaskAction delete_task_action;
        private ReorderTasksAction reorder_tasks_action;
        private MoveTaskToSubgroupAction move_task_to_subgroup_action;

        public GLib.ListStore tasks { get; private set; }
        public int group_id { get; private set; default = 0; }

        public TaskListController (Database database)
        {
            list_tasks_action = new ListTasksByGroupAction(database);
            create_task_action = new CreateTaskAction(database);
            update_task_action = new UpdateTaskAction(database);
            toggle_task_action = new ToggleTaskAction(database);
            delete_task_action = new DeleteTaskAction(database);
            reorder_tasks_action = new ReorderTasksAction(database);
            move_task_to_subgroup_action = new MoveTaskToSubgroupAction(database);

            tasks = new GLib.ListStore(typeof (Task));
        }

        public void load_group(int group_id)
        {
            this.group_id = group_id;
            tasks.remove_all();
            foreach (var task in list_tasks_action.execute(group_id)) {
                tasks.append(task);
            }
        }

        public void clear()
        {
            group_id = 0;
            tasks.remove_all();
        }

        public string? create(string title, string description, bool important, string color,
            int priority, int subgroup_id)
        {
            if (group_id == 0) {
                return null;
            }
            var error = new TaskStoreValidator(title, description).validate();
            if (error != null) {
                return error;
            }
            tasks.append(create_task_action.execute(group_id, title.strip(), description.strip(),
                important, color, priority, subgroup_id));
            return null;
        }

        public string? update(Task task, string title, string description, bool important,
            string color, int priority, int subgroup_id)
        {
            var error = new TaskStoreValidator(title, description).validate();
            if (error != null) {
                return error;
            }

            var subgroup_changed = task.subgroup_id != subgroup_id;
            update_task_action.execute(task.id, title.strip(), description.strip(), important,
                color, priority);

            task.title = title.strip();
            task.description = description.strip();
            task.important = important;
            task.color = color;
            task.priority = priority;

            if (subgroup_changed) {
                task.position = move_task_to_subgroup_action.execute(task, subgroup_id);
                task.subgroup_id = subgroup_id;
            }
            return null;
        }

        public void toggle(Task task)
        {
            var done = !task.done;
            task.completed_at = toggle_task_action.execute(task.id, done);
            task.done = done;
        }

        public void remove(Task task)
        {
            delete_task_action.execute(task.id);

            uint position;
            if (tasks.find(task, out position)) {
                tasks.remove(position);
            }
        }

        public void move_to_subgroup(Task task, int subgroup_id)
        {
            if (task.subgroup_id == subgroup_id) {
                return;
            }
            task.position = move_task_to_subgroup_action.execute(task, subgroup_id);
            task.subgroup_id = subgroup_id;
        }

        // Assigns consecutive positions following the given global order.
        public void apply_order(int[] ordered_ids)
        {
            reorder_tasks_action.execute(ordered_ids);

            for (var position = 0; position < ordered_ids.length; position++) {
                var task = find_task(ordered_ids[position]);
                if (task != null) {
                    task.position = position;
                }
            }
        }

        public int count_tasks_in_subgroup(int subgroup_id)
        {
            var count = 0;
            for (uint index = 0; index < tasks.get_n_items(); index++) {
                var task = (Task) tasks.get_item(index);
                if (task.subgroup_id == subgroup_id) {
                    count++;
                }
            }
            return count;
        }

        public Task? find_task(int id)
        {
            for (uint index = 0; index < tasks.get_n_items(); index++) {
                var task = (Task) tasks.get_item(index);
                if (task.id == id) {
                    return task;
                }
            }
            return null;
        }
    }
}
