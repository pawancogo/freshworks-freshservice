# frozen_string_literal: true
class FcmWorker < BaseWorker
  sidekiq_options queue: :random_jobs, retry: 2

  def perform(args)
    set_current_user(args)
    if args[:method] && (args[:method] == 'delete') # delete certificate operation
      fcm_response = Fcm::ApiWrapper.get_instance.delete_certificate(args[:portal_url])
      raise 'Delete Certificate Failed' unless fcm_response
    else # certificate status check operation
      @portal = Account.current.portals.find(args[:portal_id])
      check_and_update_status
    end
  ensure
    User.reset_current_user
  end

  private

  # rubocop:disable Metrics/AbcSize
  def check_and_update_status
    fcm_response = Fcm::ApiWrapper.get_instance.get_certificate(@portal.portal_url)
    status_hash = Fcm::ApiWrapper.get_certificate_request_status(fcm_response)
    if status_hash[:status_code] == :in_progress
      Fcm::ApiWrapper.enqueue_status_poller(@portal.id)
    else
      Fcm::ApiWrapper.update_status(status_hash[:status_code], @portal.id)
      UserNotifier.custom_ssl_status(Account.current, User.current, @portal.portal_url, status_hash[:status_code]).deliver_custom
    end
  end
  # rubocop:enable Metrics/AbcSize
end
