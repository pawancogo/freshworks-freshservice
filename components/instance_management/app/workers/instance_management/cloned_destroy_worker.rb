# frozen_string_literal: true
module InstanceManagement
  class ClonedDestroyWorker < BaseWorker
    sidekiq_options queue: :im_clear_data

    def perform(args)
      cloned_instance = nil
      begin
        Rails.logger.info "IM_DESTROY args: #{args.inspect}"
        cloned_instance = InstanceManagement::ClonedInstance.find_by(id: args[:target_instance_id], cloned_account_id: args[:account_id])
        # Hard destroy skipped if it is not an IM sandbox or if the IM sandbox is not soft deleted
        return if cloned_instance.blank? || cloned_instance.production? || !cloned_instance.soft_deleted?
        InstanceManagement::Helper::DestroyClonedInstance.new(args).perform
        cloned_instance.update(status: InstanceManagement::ClonedInstance.statuses[:trashed])
      rescue => ex
        cloned_instance.update(status: InstanceManagement::ClonedInstance.statuses[:destroy_error], last_error_msg: "#{ex.message} - #{ex.backtrace}")
        Rails.logger.info "Deletion of instance failed with exception #{ex.message} backtrace #{ex.backtrace.join("\n")}"
      end
    end
  end
end
