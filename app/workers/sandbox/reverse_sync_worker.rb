# frozen_string_literal: true
module Sandbox
  class ReverseSyncWorker < BaseWorker
    sidekiq_options queue: :im_sandbox, retry: 0
    include Sandbox::ReverseSync::Helper

    def perform(args)
      begin
        return unless valid_reverse_sync?
        @args = args
        Thread.current[:reverse_sync] = true
        Rails.logger.info "Sandbox::ReverseSyncWorker-#{Account.current.id} #{@args[:module_name]}-#{@args[:id]} @args: #{@args.inspect}"

        ActsAsTenant.current_tenant = Account.current
        if @args[:synchronizer_name].in?(FORMSERV_MODULES_SYNCHRONIZERS)
          initiate_reverse_sync
          return
        end

        @args[:data] = preload_associations

        if @args[:data]
          @args.merge!(prepare_copyable_data(@args[:data]))

          return if @args[:module_name] == 'User' && non_referenced_requester
          return if @args[:module_name] == 'Itil::RequesterGroup' && non_referenced_requester_group

          initiate_reverse_sync
        end
      rescue => exception
        Rails.logger.tagged('Sandbox::ReverseSyncWorker', 'Exception', @args[:module_name], (Account.current.try(:id) || 'no_id')) do
          Rails.logger.info("message: #{exception.message}")
          Rails.logger.info("backtrace: #{exception.backtrace}")
          newrelic_begin_rescue { raise exception }
        end
      ensure
        Thread.current[:reverse_sync] = nil
      end
    end

    def preload_associations
      module_name = @args[:module_name]
      preloader = TABLE_ASSOCIATIONS.dig(@args[:table_name], :preloader) || []
      associator_name = MODULE_ASSOCIATORS[module_name]
      modified_ids = fetch_modified_ids(module_name, true)
      query_hsh = {}
      query_hsh[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID unless module_name == 'WorkspacePrivilege' || global_only_module?(module_name)

      if @args.key?(:deleted_record_ids)
        @args[:deleted_record_ids] = @args[:deleted_record_ids] - modified_ids
        @args[:deleted_record_ids] = bulk_tranform_value(module_name, @args[:deleted_record_ids])
      end

      if @args[:single_object]
        return false if record_modified?(@args[:id], module_name)
        return [] if @args[:deleted_record_ids].present?
        query_hsh[:id] = [@args[:id]]
        data = Account.current.safe_send(associator_name).where(query_hsh)
      else
        query_hsh.merge!(@args[:reorder_scope]) if @args.key?(:reorder_scope)
        data = Account.current.safe_send(associator_name).where(query_hsh).where.not(id: modified_ids)
        data = Account.current.safe_send(associator_name).where(field_type: 'default_workspace') + data if RS_MODEL_CONFIG.dig(module_name, :default_workspace)
      end
      load_ar_data(data, preloader)
    end

    def non_referenced_requester
      requesters = @args[:data].select { |user| !user.agent? }
      requesters_ids = requesters.collect(&:id)
      sandbox_user_ids = sb_matching_prod_record_ids('User', requesters_ids)
      non_intersecting_req = requesters_ids - sandbox_user_ids
      @args[:data].reject! { |user| user.id.in?(non_intersecting_req) }
      @args[:data].blank?
    end

    def non_referenced_requester_group
      requester_group_ids = @args[:data].collect(&:id)
      mapper_args = {
        module_name: 'Itil::RequesterGroup',
        mapper_key: 'import_mapper_info',
        prod_record_id: requester_group_ids
      }
      mapper_req_grp_ids = execute_on_sandbox_mapper(:find_arr_list, mapper_args).collect(&:prod_record_id)
      non_intersecting_req_grp = requester_group_ids - mapper_req_grp_ids
      @args[:data].reject! { |req_grp| req_grp.id.in?(non_intersecting_req_grp) }
      @args[:data].blank?
    end

    def initiate_reverse_sync
      prod_account = Account.current
      sandbox_account_id = Account.current.sandbox_account_id
      user_id = @args[:user_id]
      options = @args.delete(:options) || {}
      user_id = transformed_value(user_id, 'User', 'import_mapper_info') if user_id.present?
      synchronizer_name = @args[:synchronizer_name] || 'Synchronizer'
      begin
        Sharding.select_sandbox_shard do
          Account.fetch_by_id(sandbox_account_id).make_current
          ActsAsTenant.current_tenant = Account.current
          Account.current.global_workspace_from_cache.make_current
          Account.current.users.find_by(id: user_id).make_current if user_id.present?
          Sandbox::ReverseSync.const_get(synchronizer_name).new(options).perform(@args)
        end
      ensure
        prod_account.make_current
        ActsAsTenant.current_tenant = Account.current
      end
    end

    def valid_reverse_sync?
      Account.current.multi_workspace_mode? && Account.current.has_sandbox?
    end
  end
end
