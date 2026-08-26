# frozen_string_literal: true
module Itil
  module Schedulers
    class ScheduleRuleHelper
      include Itil::ScheduleConstants

      attr_reader :rule, :hour, :minute, :schedule_data, :frequency, :period, :first_execution, :every, :timezone

      def initialize(schedule_params)
        @rule = schedule_params[:rule]
        @hour = schedule_params[:hour]
        @minute = schedule_params[:minute]
        @period = schedule_params[:period]
        @schedule_data = period.schedule_data
        @frequency = schedule_params[:frequency]
        @first_execution = schedule_params[:first_execution]
        @every = @first_execution ? 1 : @schedule_data[:every].to_i
        @timezone = schedule_params[:timezone]
      end

      def apply_schedule_rule
        case frequency
        when FREQUENCY_KEYS_BY_TOKEN[:weekly]
          apply_weekly_rule
        when FREQUENCY_KEYS_BY_TOKEN[:monthly]
          apply_monthly_rule
        when FREQUENCY_KEYS_BY_TOKEN[:daily]
          apply_daily_rule
        when FREQUENCY_KEYS_BY_TOKEN[:yearly]
          apply_yearly_rule
        end
      end

      private

      def apply_weekly_rule
        schedule_days = schedule_data[:days].map(&:to_sym)
        base_rule = new_schedule(every) ? IceCube::Rule.weekly(every) : IceCube::Rule.secondly(60)
        add_recurrence_rule(base_rule, schedule_days)
      end

      def apply_monthly_rule
        base_rule = build_base_rule
        add_recurrence_rule(base_rule)
      end

      def apply_daily_rule
        base_rule = IceCube::Rule.daily(every)
        add_recurrence_rule(base_rule)
      end

      def apply_yearly_rule
        schedule_months = schedule_data[:months].map(&:to_sym)
        day_of_month = schedule_data[:on_date].to_i
        base_rule = IceCube::Rule.yearly(every).month_of_year(schedule_months).day_of_month(day_of_month)
        add_recurrence_rule(base_rule)
      end

      %w(ends_on never_ends max_no_of_occurrences).each do |key|
        define_method("#{key}?") do
          schedule_data[:schedule_ends].to_i == SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[key.to_sym]
        end
      end

      def add_recurrence_rule(base_rule, schedule_days = nil)
        recurrence_rule = base_rule.hour_of_day(hour).minute_of_hour(minute)
        recurrence_rule = recurrence_rule.day(schedule_days) if schedule_days.present?
        case
        when ends_on?
          # This is being reverted to make the behaviour same as v1
          # end_date = date_calc(period[:schedule_ends_on], 23, 59)
          end_date = date_calc(period[:schedule_ends_on], hour, minute)
          rule.add_recurrence_rule(recurrence_rule.until(end_date))
        else
          rule.add_recurrence_rule(recurrence_rule)
        end
      end

      def new_schedule(every)
        every.present? && every.to_i > 0
      end

      def build_base_rule
        monthly_schedule_type = schedule_data[:monthly_schedule_type]
        return build_old_schedule_rule unless new_schedule(every)
        case monthly_schedule_type
        when MONTHLY_SCHEDULE_TYPE["itil.schedule.relative.specific_week"]
          build_relative_schedule_rule(every)
        when MONTHLY_SCHEDULE_TYPE["itil.schedule.relative.specific_day"]
          build_absolute_schedule_rule(every)
        else
          build_old_schedule_rule
        end
      end

      def build_relative_schedule_rule(every)
        x_week = schedule_data[:repeat_monthly_week].to_i
        y_day = schedule_data[:repeat_monthly_day].to_i
        IceCube::Rule.monthly(every).day_of_week(y_day => [x_week])
      end

      def build_absolute_schedule_rule(every)
        day_of_month = schedule_data[:on_date].to_i
        IceCube::Rule.monthly(every).day_of_month(day_of_month)
      end

      def build_old_schedule_rule
        schedule_months = schedule_data[:months].map(&:to_sym)
        day_of_month = schedule_data[:on_date].to_i
        IceCube::Rule.secondly(60).day_of_month(day_of_month).month_of_year(schedule_months)
      end

      def date_calc(date, hour, min)
        Time.zone.parse("#{date} #{hour}:#{min}").in_time_zone(timezone)
      end
    end
  end
end
