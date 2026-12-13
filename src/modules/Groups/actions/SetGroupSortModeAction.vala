namespace Queue.Groups {

    public class SetGroupSortModeAction : Object
    {

        private Database database;

        public SetGroupSortModeAction (Database database)
        {
            this.database = database;
        }

        public void execute(int id, int sort_mode)
        {
            Group.update_sort_mode(database, id, sort_mode);
        }
    }
}
