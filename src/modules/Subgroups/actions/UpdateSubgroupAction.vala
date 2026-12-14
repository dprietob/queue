namespace Queue.Subgroups {

    public class UpdateSubgroupAction : Object
    {

        private Database database;

        public UpdateSubgroupAction (Database database)
        {
            this.database = database;
        }

        public void execute(int id, string name, string color)
        {
            Subgroup.update(database, id, name, color);
        }
    }
}
