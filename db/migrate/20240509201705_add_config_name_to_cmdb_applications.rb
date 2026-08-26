class AddConfigNameToCmdbApplications < ActiveRecord::Migration[5.2]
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
        Lhm.change_table :cmdb_applications, atomic_switch: true do |m|
          m.ddl("ALTER TABLE #{m.name} ADD COLUMN config_name VARCHAR(255) NOT NULL DEFAULT '';")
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
        Lhm.change_table :cmdb_applications, atomic_switch: true do |m|
          m.ddl("ALTER TABLE #{m.name} DROP COLUMN config_name;")
        end
        Lhm.cleanup(true)
      rescue => exception
        puts "Exception occurred #{exception} for #{shard_name} \n #{exception.backtrace}"
      end
    end
  end
end
