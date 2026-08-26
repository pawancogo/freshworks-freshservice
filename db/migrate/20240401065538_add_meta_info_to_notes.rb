# frozen_string_literal: true
require 'lhm'

class AddMetaInfoToNotes < ActiveRecord::Migration[5.2]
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
        Lhm.change_table :helpdesk_notes, atomic_switch: true do |m|
          m.add_column :meta_info, 'JSON'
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
        Lhm.change_table :helpdesk_notes, atomic_switch: true do |m|
          m.remove_column :meta_info
        end
        Lhm.cleanup(true)
      rescue => exception
        puts "Exception occurred #{exception} for #{shard_name} \n #{exception.backtrace}"
      end
    end
  end
end