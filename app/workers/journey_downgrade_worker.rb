# frozen_string_literal: true
class JourneyDowngradeWorker < BaseWorker
  sidekiq_options queue: :signup, retry: 3
  def perform(_args)
    begin
      ::Journeys::ApiHelper.fetch_data(:downgrade_journey, {})
    rescue => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error("Error in Journey downgrade worker : Exception: #{e.class} Exception Message: #{e.message}")
      raise e
    end
  end
end
