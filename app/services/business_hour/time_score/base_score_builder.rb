# frozen_string_literal: true
module BusinessHour
  module TimeScore
    class BaseScoreBuilder
      attr_reader :business_calendar, :shard_name, :utc_offset, :action, :days

      def initialize(business_calendar:, days:, action:)
        @business_calendar = business_calendar
        @action = action
        @days = days
        @shard_name = ActiveRecord::Base.current_shard_selection.shard
        @utc_offset = ActiveSupport::TimeZone[business_calendar.time_zone].now.formatted_offset
      end

      def call
        {}.tap do |score_hash|
          score_hash[start_key] = build_member_scores(:start)
          score_hash[end_key] = build_member_scores(:stop)
        end
      end

      private

      # - For update action: Returns an array of [member_key, score] pairs.
      #   Example: [[230, "account_id:calendar1_id:day1"],[350, "account_id:calendar2_id:day2"]]
      # - For remove action: Returns an array of member keys (no scores).
      #   Example: ["account_id:calendar1_id:day1", "account_id:calendar2_id:day2"]
      def build_member_scores(type)
        days.map { |day| member_score_for_day(day, type) }
      end

      def member_score_for_day(day, type)
        return member(day) if action == :remove

        score = (type == :start) ? start_score(day) : end_score(day)
        [score, member(day)]
      end

      def start_key
        raise NotImplementedError
      end

      def end_key
        raise NotImplementedError
      end

      def start_score(day)
        raise NotImplementedError
      end

      def end_score(day)
        raise NotImplementedError
      end

      def member(day)
        raise NotImplementedError
      end
    end
  end
end
