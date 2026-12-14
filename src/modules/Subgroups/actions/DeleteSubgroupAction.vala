namespace Queue.Subgroups {

    public class DeleteSubgroupAction : Object
    {

        private Database database;

        public DeleteSubgroupAction (Database database)
        {
            this.database = database;
        }

        public void execute(int id, int group_id, int destination_id)
        {
            if (destination_id != Subgroup.NO_SUBGROUP
                && !Subgroup.belongs_to_group(database, destination_id, group_id)) {
                return;
            }

            database.connection.exec("BEGIN TRANSACTION;");
            Subgroup.destroy_with_destination(database, id, group_id, destination_id);
            database.connection.exec("COMMIT;");
        }
    }
}
