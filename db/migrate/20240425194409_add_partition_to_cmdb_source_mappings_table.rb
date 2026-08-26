class AddPartitionToCmdbSourceMappingsTable < ActiveRecord::Migration[5.2]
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
        Lhm.change_table :cmdb_source_mappings, atomic_switch: true do |m|
          m.ddl("ALTER TABLE #{m.name} DROP PRIMARY KEY, ADD PRIMARY KEY (id, account_id, item_type)")
          m.ddl("ALTER TABLE #{m.name} PARTITION BY KEY(account_id,item_type) PARTITIONS 128")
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
        Lhm.change_table :cmdb_source_mappings, atomic_switch: true do |m|
          m.ddl("ALTER TABLE #{m.name} REMOVE PARTITIONING")
          m.ddl("ALTER TABLE #{m.name} DROP PRIMARY KEY, ADD PRIMARY KEY (id)")
        end
        Lhm.cleanup(true)
      rescue => exception
        puts "Exception occurred #{exception} for #{shard_name} \n #{exception.backtrace}"
      end
    end
  end
end
