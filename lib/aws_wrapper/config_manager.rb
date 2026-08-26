module AwsWrapper

  class ConfigManager

    class << self

      def migration_user_credentials(shard_name)
        if Rails.env.development? || Rails.env.test?
          { host: MigrationTemplates::Template.ar_config(shard_name)[:migration_user]["host"], username: MigrationTemplates::Template.ar_config(shard_name)[:migration_user]["username"], password: MigrationTemplates::Template.ar_config(shard_name)[:migration_user]["password"] }
        else
          fetch_credentials[shard_name]
        end
      end

      private

        def fetch_credentials
          @@migration_user_data ||= begin
            key = "freshservice/app_config/#{AppConfig['cluster_name']}/current/#{AppConfig['cluster_name']}.json"
            db_config = JSON.parse(CloudAdapter::Storage.read(key, AppConfig["config_bucket"], {region: PodConfig["GLOBAL_REGION"]}))["db"]
            db_config["shards"][Rails.env] = db_config["global_shard"] # moving global shard config also into "shards" so we can use fetch_credentials[shard_name]
            shard_config = {}
            db_config["shards"].each do |shard_name, config|
              config['migration_user']['host'] = Rails.env.staging? ? MigrationTemplates::Template.ar_config('staging')[:migration_host] : config['host']
              shard_config[shard_name] = config["migration_user"].symbolize_keys!
            end
            shard_config
          end
        end

    end

  end

end