namespace Queue.Subgroups {

    // Coordinates subgroup CRUD and keeps the list model used by the task
    // panel in sync with the database.
    public class SubgroupController : Object
    {

        private ListSubgroupsAction list_subgroups_action;
        private CreateSubgroupAction create_subgroup_action;
        private UpdateSubgroupAction update_subgroup_action;
        private DeleteSubgroupAction delete_subgroup_action;
        private ReorderSubgroupsAction reorder_subgroups_action;

        public GLib.ListStore subgroups { get; private set; }
        public int group_id { get; private set; default = 0; }

        public SubgroupController (Database database)
        {
            list_subgroups_action = new ListSubgroupsAction(database);
            create_subgroup_action = new CreateSubgroupAction(database);
            update_subgroup_action = new UpdateSubgroupAction(database);
            delete_subgroup_action = new DeleteSubgroupAction(database);
            reorder_subgroups_action = new ReorderSubgroupsAction(database);

            subgroups = new GLib.ListStore(typeof (Subgroup));
        }

        public void load_group(int group_id)
        {
            this.group_id = group_id;
            subgroups.remove_all();
            foreach (var subgroup in list_subgroups_action.execute(group_id)) {
                subgroups.append(subgroup);
            }
        }

        public void clear()
        {
            group_id = 0;
            subgroups.remove_all();
        }

        public string? create(string name, string color, out Subgroup? created)
        {
            created = null;
            if (group_id == 0) {
                return null;
            }
            var error = new SubgroupStoreValidator(name, names_except(null)).validate();
            if (error != null) {
                return error;
            }
            created = create_subgroup_action.execute(group_id, name.strip(), color);
            subgroups.append(created);
            return null;
        }

        public string? update(Subgroup subgroup, string name, string color)
        {
            var error = new SubgroupStoreValidator(name, names_except(subgroup)).validate();
            if (error != null) {
                return error;
            }
            update_subgroup_action.execute(subgroup.id, name.strip(), color);
            subgroup.name = name.strip();
            subgroup.color = color;
            return null;
        }

        public void remove(Subgroup subgroup, int destination_id)
        {
            delete_subgroup_action.execute(subgroup.id, subgroup.group_id, destination_id);

            uint position;
            if (subgroups.find(subgroup, out position)) {
                subgroups.remove(position);
            }
        }

        // Moves a subgroup before or after a target subgroup and persists the order.
        public void move(Subgroup dragged, Subgroup target, bool after)
        {
            if (dragged == target) {
                return;
            }

            uint from;
            if (!subgroups.find(dragged, out from)) {
                return;
            }
            subgroups.remove(from);

            uint target_index;
            if (subgroups.find(target, out target_index)) {
                subgroups.insert(after ? target_index + 1 : target_index, dragged);
            } else {
                subgroups.append(dragged);
            }

            persist_order();
        }

        public Subgroup? find(int id)
        {
            for (uint index = 0; index < subgroups.get_n_items(); index++) {
                var subgroup = (Subgroup) subgroups.get_item(index);
                if (subgroup.id == id) {
                    return subgroup;
                }
            }
            return null;
        }

        public Subgroup? first_other(Subgroup excluded)
        {
            for (uint index = 0; index < subgroups.get_n_items(); index++) {
                var subgroup = (Subgroup) subgroups.get_item(index);
                if (subgroup.id != excluded.id) {
                    return subgroup;
                }
            }
            return null;
        }

        public uint count()
        {
            return subgroups.get_n_items();
        }

        private string[] names_except(Subgroup? excluded)
        {
            string[] names = {};
            for (uint index = 0; index < subgroups.get_n_items(); index++) {
                var subgroup = (Subgroup) subgroups.get_item(index);
                if (excluded != null && subgroup.id == excluded.id) {
                    continue;
                }
                names += subgroup.name;
            }
            return names;
        }

        private void persist_order()
        {
            int[] ordered_ids = {};
            for (uint index = 0; index < subgroups.get_n_items(); index++) {
                ordered_ids += ((Subgroup) subgroups.get_item(index)).id;
            }
            reorder_subgroups_action.execute(ordered_ids);
        }
    }
}
