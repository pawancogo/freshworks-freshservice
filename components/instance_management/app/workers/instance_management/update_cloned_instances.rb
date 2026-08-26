# frozen_string_literal: true
module InstanceManagement
  class UpdateClonedInstances < BaseWorker
    sidekiq_options queue: :im_sandbox, retry: 3, dead: true, failures: :exhausted

    def perform(args)
      Rails.logger.info("UpdateClonedInstances args - #{args.inspect} | Account.current ID - #{Account.current.id}")
      case args[:action]
      when 'soft_delete'
        handle_soft_delete(args)
      when 'restore_deleted'
        handle_restore_deleted(args)
      end
    rescue => e
      Rails.logger.error("UpdateClonedInstances perform failed: #{e.message}")
      raise e
    end

    private

    def handle_soft_delete(args)
      active_sandboxes = Account.current.cloned_instances.other_active_instances
      return if active_sandboxes.blank?

      active_sandboxes.each do |sandbox|
        begin
          # Pass deleted_via to soft_delete method
          soft_delete_options = {}
          soft_delete_options[:deleted_via] = args[:deleted_via] if args[:deleted_via].present?

          sandbox.soft_delete(soft_delete_options)

          Rails.logger.info("Soft deleted sandbox #{sandbox.id} (deleted_via: #{args[:deleted_via]})")
        rescue => e
          Rails.logger.error("Failed to soft delete sandbox #{sandbox.id}: #{e.message}")
        end
      end
    end

    # Restore the last created sandbox for the account if it is system deleted
    def handle_restore_deleted(args)
      recent_sandbox = find_recent_system_deleted_sandbox
      if recent_sandbox
        restore_sandbox(recent_sandbox)
        Rails.logger.info("Restored default sandbox ID: #{recent_sandbox.id} for account #{Account.current.id}")
      else
        Rails.logger.info("No default system-deleted sandbox found to restore for account #{Account.current.id}")
      end
    end

    def find_recent_system_deleted_sandbox
      Account.current.cloned_instances
             .where(status: InstanceManagement::ClonedInstance.statuses[:soft_deleted])
             .where("JSON_EXTRACT(additional_data, '$.deleted_via') IS NOT NULL")
             .order(created_at: :desc)
             .first
    end

    def restore_sandbox(sandbox)
      begin
        if sandbox.additional_data['original_domain'].blank?
          Rails.logger.error("Cannot restore sandbox #{sandbox.id}: original_domain missing in additional_data")
          return
        end

        restore_worker = InstanceManagement::RestoreSandboxWorker.new
        restore_worker.perform(sandbox.cloned_account_id, sandbox.source_account_id)

        Rails.logger.info("Restore for sandbox #{sandbox.id}")
      rescue => e
        sandbox.mark_deleted_via!('restore_failed') rescue nil
        Rails.logger.error("Failed to restore sandbox ID: #{sandbox.id}, Error: #{e.message} , Backtrace: #{e.backtrace.join("\n")}")
        raise e
      end
    end
  end
end
