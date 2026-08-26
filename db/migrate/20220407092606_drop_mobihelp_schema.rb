class DropMobihelpSchema < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
      MigrationTemplates.execute!("alter_table", sql: "DROP TABLE IF EXISTS mobihelp_ticket_infos, mobihelp_devices, mobihelp_apps, mobihelp_app_solutions;")
  end
end
