# frozen_string_literal: true
class MobilLoginDetailsWorker < BaseWorker
  sidekiq_options queue: :async_api_jobs, retry: 5, backtrace: true, failures: :exhausted

  def perform(args)
    begin
      preferences_to_update = {user_preferences: {last_app_login_time: Time.now.utc.to_s}}
      update_params = { preferences: preferences_to_update }
      UserUpdateService.new({ user_params: update_params.deep_symbolize_keys, user_id: args[:user_id] }).call
    rescue Exception
      Rails.logger.error("Error in updating user preference for accountId - #{Account.current.id}")
    end
  end
end
