  # frozen_string_literal: true
  class AddDevice42IdToCmdbConfigItems < ActiveRecord::Migration[5.2]
    shard :none

    def self.up
      Sharding.all_shards.each do |shard_name|
        db_connec = MigrationTemplates::Template.ar_config(shard_name)
        cred = AwsWrapper::ConfigManager.migration_user_credentials(shard_name)
        ActiveRecord::Base.establish_connection({
                                                  adapter: db_connec['adapter'],
                                                  database: db_connec['database'],
                                                  host: cred[:host],
                                                  username: cred[:username],
                                                  password: cred[:password]
                                                })
        Lhm.change_table :cmdb_config_items, atomic_switch: true, bulk: true do |t|
          t.ddl("ALTER TABLE %s ADD COLUMN device42_id VARCHAR(255) DEFAULT NULL,
               ADD UNIQUE index_cmdb_config_items_on_account_id_and_device42_id(`account_id`, `device42_id`)" % t.name)
        end
        Lhm.cleanup(true)
        execute(Itil::TriggerSql.sql_for_populating_ci_display_id)
      end
    end

    def self.down
      Sharding.all_shards.each do |shard_name|
        db_connec = MigrationTemplates::Template.ar_config(shard_name)
        cred = AwsWrapper::ConfigManager.migration_user_credentials(shard_name)
        ActiveRecord::Base.establish_connection({
                                                  adapter: db_connec['adapter'],
                                                  database: db_connec['database'],
                                                  host: cred[:host],
                                                  username: cred[:username],
                                                  password: cred[:password]
                                                })
        Lhm.change_table :cmdb_config_items, atomic_switch: true, bulk: true do |t|
          t.ddl("ALTER TABLE %s DROP INDEX index_cmdb_config_items_on_account_id_and_device42_id,
               DROP COLUMN device42_id" % t.name)
        end
        Lhm.cleanup(true)
        execute(Itil::TriggerSql.sql_for_populating_ci_display_id)
      end
    end
  end
