# frozen_string_literal: true

module Freddy
  module CopilotMetricHelper
    include Freddy::CopilotConstants

    def self.low_metrics?(account:, metrics:)
      ((metrics[:total_assisted_tickets] || 0).to_i < METRICS_ASSISTED_TICKETS_THRESHOLD) || (account.used_co_pilot_count < MIN_USED_LICENSE_THRESHOLD)
    end

    # Format ticket count for display
    # Examples: 450 -> "450", 500 -> "500+", 750 -> "500+", 1200 -> "1000+"
    def self.format_ticket_count(count)
      return '0' if count.nil? || count.zero?

      # Find the highest threshold that count is >=
      threshold = TICKET_COUNT_THRESHOLDS.reverse.find { |t| count >= t }
      threshold ? "#{threshold}+" : count.to_s
    end

    # Format hours for display
    # Examples: 43 -> "40+", 25 -> "20+", 19 -> "19", 8 -> "8"
    def self.format_hours(hours)
      return '0' if hours.nil? || hours.zero?

      # Find the highest threshold that hours is >=
      threshold = HOURS_ROUNDING_THRESHOLDS.reverse.find { |t| hours >= t }
      if threshold
        "#{threshold}+"
      else
        # If less than smallest threshold, show exact number
        hours.to_s
      end
    end
  end
end
