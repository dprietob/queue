namespace Queue.Subgroups {

    public class CreateSubgroupAction : Object
    {

        private Database database;

        public CreateSubgroupAction (Database database)
        {
            this.database = database;
        }

        public Subgroup execute(int group_id, string name, string color)
        {
            var is_first = Subgroup.count_for_group(database, group_id) == 0;

            database.connection.exec("BEGIN TRANSACTION;");
            var subgroup = Subgroup.create(database, group_id, name, color);
            if (is_first) {
                Subgroup.assign_all_tasks(database, group_id, subgroup.id);
            }
            database.connection.exec("COMMIT;");

            return subgroup;
        }
    }
}
