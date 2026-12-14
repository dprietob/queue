namespace Queue.Groups {

    public class UpdateGroupAction : Object
    {

        private Database database;

        public UpdateGroupAction (Database database)
        {
            this.database = database;
        }

        public void execute(int id, string name, string color, bool completed_to_end)
        {
            Group.update(database, id, name, color, completed_to_end);
        }
    }
}
