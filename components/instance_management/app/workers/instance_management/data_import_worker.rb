# frozen_string_literal: true
module InstanceManagement
  class DataImportWorker < BaseWorker
    sidekiq_options queue: :im_data_importer

    def perform(args)
      cloned_instance = InstanceManagement::ClonedInstance.find_by(id: args[:cloned_instance_id])
      detached_clone_request = cloned_instance.additional_data&.dig('detached_clone')
      target_account = Account.fetch_by_id(args[:target_account_id]).make_current
      ActsAsTenant.current_tenant = Account.current
      Account.current.cloned_account = true
      target_account.users.find_by(email: args[:current_user_email]).make_current
      InstanceManagement::Core::DataImporter.new(
        args.slice(:source_account_id, :export_config_set_id, :config_set_path, :config_set_name, :config_set_description, :workspace_api_name)
      ).perform_with_retry
      target_account.safe_send(:handle_im_cloned_account, detached_clone_request)

      if detached_clone_request
        addl_data = cloned_instance.additional_data
        addl_data.delete('detached_clone')
        cloned_instance.additional_data = addl_data
        cloned_instance.save!
      end
    rescue => ex
      handle_exception(ex, cloned_instance)
    end

    private

    def handle_exception(exception, cloned_instance)
      error_msg = "#{exception.message} backtrace:: #{exception.backtrace.join("\n")}"
      cloned_instance.update(status: InstanceManagement::ClonedInstance.statuses[:creation_error], last_error_msg: error_msg)
      Rails.logger.error "Failed to perform Account Data clone - #{Account.current.id} with #{[exception.message, *exception.backtrace].join($/)}"
    end
  end
end
