namespace Queue.Subgroups {

    public class ListSubgroupsAction : Object
    {

        private Database database;

        public ListSubgroupsAction (Database database)
        {
            this.database = database;
        }

        public GLib.List<Subgroup> execute(int group_id)
        {
            return Subgroup.all_for_group(database, group_id);
        }
    }
}
