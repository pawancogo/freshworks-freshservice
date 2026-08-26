# frozen_string_literal: true

class Export::CustomReports::Helpers::TimeZoneHelper
  class << self
    def analytics_time_zone(user)
      time_zone = user ? user.time_zone : Account.current.time_zone
      ActiveSupport::TimeZone::MAPPING[time_zone]
    end
  end
end
