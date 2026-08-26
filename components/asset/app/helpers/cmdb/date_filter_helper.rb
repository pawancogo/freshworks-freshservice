# frozen_string_literal: true

module Cmdb
  class DateFilterHelper
    include Asset::ServiceConstants
    attr_reader :constraint_key, :condition

    def initialize(key, value)
      @constraint_key = key
      @condition = value
    end

    def filter
      condition.is_a?(Hash) ? custom_date_filter : named_date_filter
    end

    private

    def custom_date_filter
      raise(ActionController::BadRequest, "Invalid Date Filter: #{condition}") if condition['from'].blank? || condition['to'].blank?
      constraint(Time.zone.parse(condition['from']).utc.iso8601, Time.zone.parse(condition['to']).utc.iso8601)
    end

    def named_date_filter
      raise(ActionController::BadRequest, "Invalid Date Filter: #{condition}") unless Asset::ServiceConstants.allowed_date_filters.include?(condition.to_sym)
      send(condition)
    end

    def today
      constraint(Time.zone.now.beginning_of_day.utc.iso8601, Time.zone.now.end_of_day.utc.iso8601)
    end

    def yesterday
      constraint(Time.zone.now.yesterday.beginning_of_day.utc.iso8601, Time.zone.now.beginning_of_day.utc.iso8601)
    end

    def this_week
      constraint(Time.zone.now.beginning_of_week.utc.iso8601, Time.zone.now.end_of_week.utc.iso8601)
    end

    def this_month
      constraint(Time.zone.now.beginning_of_month.utc.iso8601, Time.zone.now.end_of_month.utc.iso8601)
    end

    def two_months
      constraint(Time.zone.now.beginning_of_day.ago(2.months).utc.iso8601, Time.zone.now.end_of_day.utc.iso8601)
    end

    def six_months
      constraint(Time.zone.now.beginning_of_day.ago(6.months).utc.iso8601, Time.zone.now.end_of_day.utc.iso8601)
    end

    def constraint(start_day, end_day)
      "#{constraint_key} :> '#{start_day}' AND #{constraint_key} :< '#{end_day}'"
    end
  end
end
