namespace Queue.Subgroups {

    public class ReorderSubgroupsAction : Object
    {

        private Database database;

        public ReorderSubgroupsAction (Database database)
        {
            this.database = database;
        }

        public void execute(int[] ordered_ids)
        {
            Subgroup.reorder(database, ordered_ids);
        }
    }
}
