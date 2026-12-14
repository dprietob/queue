namespace Queue.Backup {

    // Persists a single backed-up group together with its subgroups and tasks.
    public class ImportGroupAction : Object
    {

        private Database database;

        public ImportGroupAction (Database database)
        {
            this.database = database;
        }

        public void execute(BackupGroup group)
        {
            var created = Queue.Groups.Group.create(database,
                    group.name,
                    group.color,
                    group.completed_to_end,
                    group.sort_mode);

            foreach (var task in group.tasks) {
                import_task(task, created.id, Queue.Tasks.Task.NO_SUBGROUP);
            }

            foreach (var subgroup in group.subgroups) {
                var stored_subgroup = Queue.Subgroups.Subgroup.create(database, created.id,
                        subgroup.name, subgroup.color);
                foreach (var task in subgroup.tasks) {
                    import_task(task, created.id, stored_subgroup.id);
                }
            }
        }

        private void import_task(BackupTask task, int group_id, int subgroup_id)
        {
            var stored = Queue.Tasks.Task.create(database, group_id, task.title, task.description,
                    task.important, task.color, task.priority, subgroup_id);
            if (task.done) {
                Queue.Tasks.Task.restore_completion(database, stored.id, true, task.completed_at);
            }
            Queue.Tasks.Task.restore_created_at(database, stored.id, task.created_at);
        }
    }
}
