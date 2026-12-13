namespace Queue.Tasks {

    public class MoveTaskToSubgroupAction : Object
    {

        private Database database;

        public MoveTaskToSubgroupAction (Database database)
        {
            this.database = database;
        }

        public int execute(Task task, int subgroup_id)
        {
            return Task.move_to_subgroup(database, task.id, task.group_id, subgroup_id);
        }
    }
}
