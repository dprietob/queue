namespace Queue.Tasks {

    public class CreateTaskAction : Object
    {

        private Database database;

        public CreateTaskAction (Database database)
        {
            this.database = database;
        }

        public Task execute(int group_id, string title, string description, bool important,
            string color = "", int priority = Task.PRIORITY_NORMAL,
            int subgroup_id = Task.NO_SUBGROUP)
        {
            return Task.create(database, group_id, title, description, important, color, priority,
                       subgroup_id);
        }
    }
}
