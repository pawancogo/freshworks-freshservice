# frozen_string_literal: true
class Software::DiscoveredApplicationsToReview < BaseWorker
  sidekiq_options queue: :async_api_jobs

  def perform(args)
    args.symbolize_keys!

    updated_apps = 0
    applications = Account.current.cmdb_applications

    user = User.find_by(id: args[:user_id])
    raise StandardError.new('User not found while updating discovered applications') if user.blank?
    applications = applications.where(workspace_id: user.user_workspace_ids(:manage_ci))

    applications.where(status_id: [Cmdb::Application::STATUS_KEYS_BY_LABELS[:discovered], nil]).where.not(manufacturer_id: nil).find_each do |application|
      begin
        application.update_attribute(:status_id, Cmdb::Application::STATUS_KEYS_BY_LABELS[:in_review])
        updated_apps += 1
        break if updated_apps == args[:total_apps_to_update]
      rescue => e
        Rails.logger.error "Error while updating discovered applications status to in review, Account: #{Account.current.id}, application: #{application.id} Error message: #{e.message}, trace: #{e.backtrace.first}"
      end
    end
  end
end
