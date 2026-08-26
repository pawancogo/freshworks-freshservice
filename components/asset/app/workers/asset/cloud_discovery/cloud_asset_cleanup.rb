# frozen_string_literal: true
module Asset
  module CloudDiscovery
    class CloudAssetCleanup < BaseWorker
      sidekiq_options queue: :cloud_discovery_asset_data_processor, retry: 3
      include Asset::CloudDiscovery::CloudDiscoveryUtilities
      include Redis::OthersRedis

      def perform(args)
        message = args[:msg].deep_symbolize_keys!
        Rails.logger.info('initiate_cloud_asset_cleanup | Cloud asset cleanup')
        Account.current.system_user_from_cache.make_current if User.current.nil?
        # Sample config : { "config_id": "ca8d3420fb324612b77578c509ec5", "account_id": 1, "transaction_id": "e9e026fc46424aa494a179acdcc9bb84", "transaction_start_time": "2024-01-09T12:52:21.844753" }
        load_data(message)
        cleanup_cloud_assets
      end

      private

      def cleanup_cloud_assets
        begin
          @log_string = "account_id=#{@account_id}, config_id=#{@config_id}, trace_id=#{fetch_trace_id}, action=cleanup_cloud_assets"
          Rails.logger.info("Cleaning assets for #{@log_string}")
          @redis_key = FAILED_ASSET_REDIS_KEY % { account_id: @account_id, trace_id: fetch_trace_id }
          # Snippet for Asset activity
          RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL[@source]
          delete_assets
          remove_redis_key
          Rails.logger.info("Cleaned assets for #{@log_string}")
        rescue => e
          Rails.logger.error("#{@log_string}, initiate_cloud_asset_cleanup | Error: #{e.message} at #{e.backtrace}")
          raise e
        end
      end

      def delete_assets
        # Deleting assets which are belongs to config_id , older than transaction_start_time , not in Failed Assets, Cloud is the Root CI, Not deleted
        query = Cmdb::ConfigItem.visible.joins(:source_mappings).where('cmdb_source_mappings.source_account_id = ? AND cmdb_config_items.updated_at < ?', @config_id, @transaction_start_time)
        # Ignoring the assets which failed to process
        failed_assets = get_failed_assets
        query = query.where('cmdb_config_items.id NOT IN (?)', failed_assets) if failed_assets.present?
        Rails.logger.info("initiate_cloud_asset_cleanup | No of assets to be deleted: #{query.size} for #{@log_string}")
        query.find_in_batches(batch_size:300) do |config_items|
          config_items.each do |config_item|
            is_deleted = delete_asset(config_item, @log_string)
            Rails.logger.info("Asset not deleted #{config_item.id} for #{@log_string}") if !is_deleted
          end
        end
      end

      def get_failed_assets
        get_others_smembers(@redis_key)
      end

      def remove_redis_key
        remove_others_redis_key(@redis_key)
      end

      def load_data(message)
        data = message[:payload][:data]
        metadata = message[:metadata]
        @account_id = Account.current.id
        @config_id = data[:config_id]
        @transaction_start_time = data[:transaction_start_time]
        @source = get_source(metadata[:sub_category])
        @relation_type_ids = fetch_relation_type_ids({}) if @relation_type_ids.nil?
        put_trace_id(metadata[:trace_id])
      end
    end
  end
end
