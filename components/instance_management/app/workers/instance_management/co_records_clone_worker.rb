# frozen_string_literal: true
module InstanceManagement
  class CoRecordsCloneWorker < BaseWorker
    sidekiq_options queue: :im_co_record_clone, retry: 3

    attr_accessor :source_account_id, :target_account_id, :api_name_lego_entiy_hsh

    def perform(args)
      @source_account_id = args[:source_account_id]
      @target_account_id = args[:target_account_id]
      @api_name_lego_entiy_hsh = {}

      co_api_names = extract_successful_co_api_names

      export_co_records_from_src_acc(co_api_names)
      import_co_records_to_target_acc(co_api_names)
    end

    def extract_successful_co_api_names
      co_api_names = []
      Sharding.select_shard_of(target_account_id) do
        Account.fetch_by_id(target_account_id).make_current
        ActsAsTenant.current_tenant = Account.current

        config_set = Account.current.config_sets.find_by(
          source_account_id: source_account_id,
          target_account_id: target_account_id,
          operation_context: :clone_account,
          operation_type: :import_set
        )
        co_api_names = config_set.config_set_items.where(module_type: 'BusinessObjectConfiguration', status: :completed).collect(&:entity_api_name)

        Account.reset_current
        ActsAsTenant.current_tenant = nil
      end
      co_api_names
    end

    def export_co_records_from_src_acc(co_api_names)
      Sharding.select_shard_of(source_account_id) do
        Account.fetch_by_id(source_account_id).make_current
        ActsAsTenant.current_tenant = Account.current

        InstanceManagement::Modules::Utils::CoRecordExporter.new({
          source_account_id: source_account_id,
          target_account_id: target_account_id
        }).execute(co_api_names)
        @api_name_lego_entiy_hsh = Account.current.business_objects.where(api_name: co_api_names).pluck(:api_name, :lego_entity_id).to_h

        Account.reset_current
        ActsAsTenant.current_tenant = nil
      end
    end

    def import_co_records_to_target_acc(co_api_names)
      Sharding.select_shard_of(target_account_id) do
        Account.fetch_by_id(target_account_id).make_current
        ActsAsTenant.current_tenant = Account.current

        InstanceManagement::Modules::Utils::CoRecordImporter.new({
          source_account_id: source_account_id,
          target_account_id: target_account_id,
          api_name_lego_entiy_hsh: api_name_lego_entiy_hsh
        }).execute(co_api_names)

        BaseRedis.remove_key(Itil::RedisKeys::IM_CO_RECORD_IMPORT % {
          source_account_id: source_account_id,
          target_account_id: target_account_id
        })

        Account.reset_current
        ActsAsTenant.current_tenant = nil
      end
    end
  end
end
