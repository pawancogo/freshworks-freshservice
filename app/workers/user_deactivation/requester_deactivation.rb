# frozen_string_literal: true

class UserDeactivation::RequesterDeactivation < BaseWorker
  sidekiq_options queue: :scripts, retry: 1
  def perform(args)
    set_current_user args
    service_obj = ServiceObjects::User::RequesterDeactivation.new(args)
    service_obj.execute_requester_deactivation_process
  end
end
