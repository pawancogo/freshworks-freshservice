# frozen_string_literal: true

module Cache
  module InstanceManagement
    module ConfigurationCacheStore
      def fetch_configuration(module_type, entity_api_name)
        BaseRedis.get_value_from_hash_key(im_configs_cache_key, field_name(module_type, entity_api_name)).presence
      end

      def cache_configuration(module_type, entity_api_name, entity_id)
        BaseRedis.add_to_hash(im_configs_cache_key, field_name(module_type, entity_api_name), entity_id)
      end

      def bulk_cache_configurations(api_name_id_pairs)
        fields_and_values = api_name_id_pairs.map { |module_type, entity_api_name, entity_id| [field_name(module_type, entity_api_name), entity_id] }
        BaseRedis.bulk_add_fields_to_hash(im_configs_cache_key, fields_and_values)
      end

      def fetch_skip_resolve_list(acc_id = Account.current.id, module_type)
        hk = skip_resolve_list_key(acc_id)
        ke = BaseRedis.key_exists?(hk)
        values = BaseRedis.get_value_from_hash_key(hk, module_type)
        ::Utils::TaggedLogger.info("key_exists = #{ke.inspect} | key = #{hk.inspect} | values = #{values.inspect} | account_id (param) = #{acc_id.inspect} | module_type = #{module_type.inspect}", 'SkipResolveList', 'Resolve')
        return nil if values.blank?
        JSON.parse(values)
      end

      def skip_resolve_api_name(module_type, entity_api_name)
        values = fetch_skip_resolve_list(module_type)
        values ||= []
        hk = skip_resolve_list_key
        BaseRedis.hdel(hk, module_type) if values.present?
        values << entity_api_name
        vj = values.flatten.uniq.to_json
        ::Utils::TaggedLogger.info("key = #{hk.inspect} | values = #{vj.inspect} | module_type = #{module_type.inspect}", 'SkipResolveList', 'Transform')
        BaseRedis.add_to_hash(hk, module_type, vj)
      end

      def cleanup_configuration_cache
        BaseRedis.del(im_configs_cache_key)
      end

      def cleanup_skip_resolve_list(account_id = Account.current.id)
        k = skip_resolve_list_key(account_id)
        ::Utils::TaggedLogger.info("key = #{k.inspect}", 'SkipResolveList', 'Cleanup')
        BaseRedis.del(k)
      end

      def init_configuration_cache
        cleanup_configuration_cache
        batch_import_existing_configurations
      end

      private

      def batch_import_existing_configurations
        ::InstanceManagement::InstanceConfiguration.where(workspace_api_name: api_name).in_batches(of: 250) do |batch|
          field_value_pairs = []
          batch.each do |config|
            # TODO: bulk import to redis in batch
            field_value_pairs << [config.module_type, config.entity_api_name, config.entity_id]
          end
          bulk_cache_configurations(field_value_pairs)
        end
      end

      def im_configs_cache_key
        "IM_CONFIGURATION_CACHE::#{Account.current.id}::#{api_name}"
      end

      def field_name(module_type, entity_api_name)
        "#{module_type.to_s}::#{entity_api_name}"
      end

      def workspaces_cached
        "IM_CONFIGURATION_CACHED_WORKSPACES::#{Account.current.id}"
      end

      def skip_resolve_list_key(acc_id = Account.current.id)
        "IM_SKIP_CACHE::#{acc_id}::#{api_name}"
      end

      def store
        Redis.current
      end
    end
  end
end
