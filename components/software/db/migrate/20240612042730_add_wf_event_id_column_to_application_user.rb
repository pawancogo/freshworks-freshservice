# frozen_string_literal: true
class AddWfEventIdColumnToApplicationUser < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    Sharding.all_shards.each do |shard_name|
      begin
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
        Lhm.change_table :cmdb_application_users, atomic_switch: true do |m|
          m.add_column :wf_event_id, 'BIGINT'
        end
        Lhm.cleanup(true)
      rescue => exception
        puts "Exception occurred #{exception} for #{shard_name} \n #{exception.backtrace}"
      end
    end
  end

  def self.down
    Sharding.all_shards.each do |shard_name|
      begin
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
        Lhm.change_table :cmdb_application_users, atomic_switch: true do |m|
          m.remove_column :wf_event_id
        end
        Lhm.cleanup(true)
      rescue => exception
        puts "Exception occurred #{exception} for #{shard_name} \n #{exception.backtrace}"
      end
    end
  end
end
