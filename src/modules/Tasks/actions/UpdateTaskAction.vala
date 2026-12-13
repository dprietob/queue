namespace Queue.Tasks {

    public class UpdateTaskAction : Object
    {

        private Database database;

        public UpdateTaskAction (Database database)
        {
            this.database = database;
        }

        public void execute(int id, string title, string description, bool important,
            string color = "", int priority = Task.PRIORITY_NORMAL)
        {
            Task.update(database, id, title, description, important, color, priority);
        }
    }
}
