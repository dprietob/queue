namespace Queue {

    public class AddTaskOptionsAndSubgroups : Object, Migration
    {

        public int version {
            get { return 4; }
        }

        public string up()
        {
            return
                """
                CREATE TABLE subgroups (
                    id         INTEGER PRIMARY KEY AUTOINCREMENT,
                    group_id   INTEGER NOT NULL,
                    name       TEXT    NOT NULL,
                    color      TEXT    NOT NULL DEFAULT '',
                    position   INTEGER NOT NULL DEFAULT 0,
                    created_at TEXT    NOT NULL DEFAULT (datetime('now')),
                    FOREIGN KEY (group_id) REFERENCES groups (id) ON DELETE CASCADE
                );

                ALTER TABLE tasks ADD COLUMN color TEXT NOT NULL DEFAULT '';
                ALTER TABLE tasks ADD COLUMN priority INTEGER NOT NULL DEFAULT 2;
                ALTER TABLE tasks ADD COLUMN subgroup_id INTEGER REFERENCES subgroups (id) ON DELETE SET NULL;

                ALTER TABLE groups ADD COLUMN completed_to_end INTEGER NOT NULL DEFAULT 0;
                ALTER TABLE groups ADD COLUMN sort_mode INTEGER NOT NULL DEFAULT 0;

                CREATE INDEX idx_subgroups_group_position ON subgroups (group_id, position);
                CREATE UNIQUE INDEX idx_subgroups_group_name ON subgroups (group_id, name COLLATE NOCASE);
                CREATE INDEX idx_tasks_subgroup_position ON tasks (subgroup_id, position);
            """;
        }
    }
}
