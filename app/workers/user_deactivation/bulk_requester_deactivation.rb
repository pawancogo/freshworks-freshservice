# frozen_string_literal: true

class UserDeactivation::BulkRequesterDeactivation < BaseWorker
  sidekiq_options queue: :scripts, retry: 1

  def perform(args)
    return if args[:ids].blank?
    set_current_user args
    Thread.current[:client_ip] = args[:client_ip]
    Account.current.all_contacts.where(id: args[:ids]).each(&:deactivate_contact!)
  end
end
