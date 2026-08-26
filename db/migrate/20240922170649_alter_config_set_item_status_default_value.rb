class AlterConfigSetItemStatusDefaultValue < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    sql1 = 'UPDATE config_set_items SET status = 0 WHERE status is NULL'
    sql2 = 'ALTER TABLE config_set_items MODIFY COLUMN status int(4) NOT NULL DEFAULT 0;'

    Sharding.run_on_all_shards do
      ActiveRecord::Base.connection.execute(sql1)
    end
    MigrationTemplates.execute!('alter_table', sql: sql2)
  end

  def self.down
    sql = 'ALTER TABLE config_set_items MODIFY COLUMN status int(4) DEFAULT NULL;'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
