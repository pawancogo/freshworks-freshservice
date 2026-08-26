# frozen_string_literal: true
module InstanceManagement
  class ClonedInstanceWorker < BaseWorker
    sidekiq_options queue: :im_instance_creation, retry: 3
    attr_accessor :cloned_account, :cloned_instance

    include InstanceManagement::ClonedInstanceConstant

    def perform(args)
      begin
        args.deep_symbolize_keys!
        Sharding.select_shard_of(args[:account_id]) do
          set_source_context(args)

          klass = MigrationService::Steps::OrganizeWs::ApiNamePopulator
          raise 'cannot create instance as api_name population in progress' if klass.instance_creation_blocked?(Account.current)

          delete_existing_instance
          create_instance unless @cloned_instance.additional_data&.dig('cross_pod')
          perform_data_copy(args)
        end
      rescue => e
        error_msg = "#{e.message} backtrace:: #{e.backtrace.join("\n")}"
        cloned_instance.update(status: InstanceManagement::ClonedInstance.statuses[:creation_error], last_error_msg: error_msg)
        Rails.logger.info "Creation of instance failed with exception #{e.message} backtrace #{e.backtrace.join("\n")}"
      end
    end

    private

    def set_source_context(args)
      @cloned_instance = InstanceManagement::ClonedInstance.find_by(id: args[:instance_mapping_id])
      Account.fetch_by_id(args[:account_id]).make_current
      Account.current.users.find_by(email: args[:current_user_email]).make_current
      ActsAsTenant.current_tenant = Account.current
    end

    def create_instance
      @cloned_account = InstanceManagement::InstanceCreator.new.create_clone_account(Account.current, User.current, cloned_instance)
    end

    def delete_existing_instance
      return if cloned_instance.cloned_account_id.blank?
      InstanceManagement::Helper::DestroyClonedInstance.new({account_id: cloned_instance.cloned_account_id}).perform
    end

    def perform_data_copy(args)
      SidekiqWorker.enqueue(InstanceManagement::ClonedDataWorker, {
        account_id: Account.current.id,
        cloned_instance_id: cloned_instance.id,
        current_user_email: args[:current_user_email]
      })
    end
  end
end
