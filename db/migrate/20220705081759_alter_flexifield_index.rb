class AlterFlexifieldIndex < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "alter table flexifield_def_entries add unique index index_ffde_name_ws_id(flexifield_def_id, flexifield_name, workspace_id), drop index idx_ffde_onceperdef;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "alter table flexifield_def_entries add unique index idx_ffde_onceperdef(flexifield_def_id, flexifield_name), drop index index_ffde_name_ws_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
