class AlterIndexesInItilDepartments < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    remove_index :itil_departments, name: "index_itil_departments_on_account_id_name"
    remove_index :itil_departments, name: "index_itil_dep_on_accid_apiname"

    # Step 2: Add new non-unique indexes
    add_index :itil_departments, [:account_id, :name], name: "index_itil_departments_on_account_id_name"
    add_index :itil_departments, [:account_id, :api_name], name: "index_itil_dep_on_accid_apiname"

    # Step 3: Add the new unique index
    add_index :itil_departments, [:account_id, :workspace_id, :name], unique: true, name: "index_itil_departments_on_accid_wkspId_name"
    add_index :itil_departments, [:account_id, :workspace_id, :api_name], unique: true, name: "index_itil_departments_on_accid_wkspId_apiname"

  end

  def self.down
    remove_index :itil_departments, name: "index_itil_departments_on_accid_wkspId_name"
    remove_index :itil_departments, name: "index_itil_departments_on_accid_wkspId_apiname"
    remove_index :itil_departments, name: "index_itil_departments_on_account_id_name"
    remove_index :itil_departments, name: "index_itil_dep_on_accid_apiname"

    add_index :itil_departments, [:account_id, :name], unique: true, name: "index_itil_departments_on_account_id_name"
    add_index :itil_departments, [:account_id, :api_name], unique: true, name: "index_itil_dep_on_accid_apiname"

  end
end
