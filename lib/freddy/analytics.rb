# frozen_string_literal: true
module Freddy
  class Analytics
    include Itil::AnalyticReports::AuthHelper

    def self.ai_platform_analytics_token
      return if !User.current || User.current.customer?
      Freddy::Analytics.new.user_authorization_token(User.current)
    rescue StandardError => error
      Rails.logger.info(error)
      nil
    end

    private

    def current_portal
      @_current_portal ||= Portal.current || Account.current.main_portal
    end
  end
end
