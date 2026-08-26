class AlterIndexesInCmdbLocations < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    remove_index :cmdb_locations, name: "index_cmdb_locations_on_account_id_ancestry_and_name"
    remove_index :cmdb_locations, name: "index_cmdb_locations_on_accid_apiname"

    # Step 2: Add new non-unique indexes
    add_index :cmdb_locations, [:account_id, :ancestry, :name], name: "index_cmdb_locations_on_account_id_ancestry_and_name"
    add_index :cmdb_locations, [:account_id, :api_name], name: "index_cmdb_locations_on_accid_apiname"

    # Step 3: Add the new unique index
    add_index :cmdb_locations, [:account_id,:workspace_id, :ancestry, :name], unique: true, name: "index_cmdb_locations_on_accid_wkspId_ancestry_name"
    add_index :cmdb_locations, [:account_id,:workspace_id, :api_name], unique: true, name: "index_cmdb_locations_on_accid_wkspId_apiname"

  end

  def self.down
    remove_index :cmdb_locations, name: "index_cmdb_locations_on_accid_wkspId_ancestry_name"
    remove_index :cmdb_locations, name: "index_cmdb_locations_on_accid_wkspId_apiname"
    remove_index :cmdb_locations, name: "index_cmdb_locations_on_account_id_ancestry_and_name"
    remove_index :cmdb_locations, name: "index_cmdb_locations_on_accid_apiname"

    add_index :cmdb_locations, [:account_id, :ancestry, :name], unique: true, name: "index_cmdb_locations_on_account_id_ancestry_and_name"
    add_index :cmdb_locations, [:account_id, :api_name], unique: true, name: "index_cmdb_locations_on_accid_apiname"


  end
end
