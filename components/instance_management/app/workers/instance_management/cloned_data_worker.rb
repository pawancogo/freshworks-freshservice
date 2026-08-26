# frozen_string_literal: true
module InstanceManagement
  class ClonedDataWorker < BaseWorker
    sidekiq_options queue: :im_clone_data, retry: 3

    def perform(args)
      cloned_instance = InstanceManagement::ClonedInstance.find_by(id: args[:cloned_instance_id])
      Rails.logger.tagged("IM_CLONE #{Account.current&.id} #{cloned_instance&.cloned_account_id}") do
        InstanceManagement::Core::AccountDataCloner.new.clone(cloned_instance: cloned_instance, current_user_email: args[:current_user_email])
      end
    end
  end
end
