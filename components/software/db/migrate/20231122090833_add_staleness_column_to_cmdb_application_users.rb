# frozen_string_literal: true

require 'lhm'

class AddStalenessColumnToCmdbApplicationUsers < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    Sharding.run_on_all_shards do |shard_name|
      db_connec = MigrationTemplates::Template.ar_config(shard_name)
      cred = AwsWrapper::ConfigManager.migration_user_credentials(shard_name)
      ActiveRecord::Base.establish_connection({
        adapter: db_connec['adapter'],
        database: db_connec['database'],
        host: cred[:host],
        username: cred[:username],
        password: cred[:password]
      })

      Lhm.cleanup(true)
      Lhm.change_table :cmdb_application_users, atomic_switch: true, bulk: true do |t|
        t.add_column :staleness, 'boolean NOT NULL DEFAULT 0'
      end
      Lhm.cleanup(true)
    end
  end

  def self.down
    Sharding.run_on_all_shards do |shard_name|
      db_connec = MigrationTemplates::Template.ar_config(shard_name)
      cred = AwsWrapper::ConfigManager.migration_user_credentials(shard_name)
      ActiveRecord::Base.establish_connection({
        adapter: db_connec['adapter'],
        database: db_connec['database'],
        host: cred[:host],
        username: cred[:username],
        password: cred[:password]
      })

      Lhm.cleanup(true)
      Lhm.change_table :cmdb_application_users, atomic_switch: true, bulk: true do |t|
        t.remove_column :staleness
      end
      Lhm.cleanup(true)
    end
  end
end
