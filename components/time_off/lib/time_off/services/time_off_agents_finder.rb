# frozen_string_literal: true
module TimeOff
  module Services
    class TimeOffAgentsFinder < ::ApplicationService
      attr_reader :time, :fetch_time_off_from_redis_class

      def initialize(time: Time.zone.now, fetch_time_off_from_redis_class: TimeOff::Services::FetchTimeOffFromRedis)
        @time = time
        @fetch_time_off_from_redis_class = fetch_time_off_from_redis_class
      end

      def call
        users_in_time_offs(query_redis)
      end

      # returns time_offs_started_before and time_offs_end_after as an array
      def query_redis
        fetch_time_off_from_redis_class.call(time: time)
      end

      # Finds unique user IDs that are currently on time off by intersecting the "started before" and "ended after" time_off Redis keys.
      # Example:
      # Input:
      #   values = [
      #     ["101:1", "102:2", "103:3"], # time_offs_started_before
      #     ["102:2", "103:3", "104:4"]  # time_offs_ended_after
      #   ]
      # Process:
      #   Intersection: ["102:2", "103:3"]
      #   Extract user IDs: [102, 103]
      #   Remove duplicates: [102, 103]
      # Output: [102, 103]
      def users_in_time_offs(values)
        Set.new.tap { |set| (values[0] & values[1]).each { |value| set << value.split(":").first.to_i } }.to_a
      end
    end
  end
end
