# frozen_string_literal: true

module TimeTracking
  class TimeEntriesConsumer < ApplicationConsumer
    def consume_message
      return unless Account.current.advanced_time_tracking?
      set_current_user if payload['actor']
      Karafka::TimeTracking::SyncService.call(event: @event, payload: @payload)
    end

    private

    # current account and shard is already set in # lib/middleware/karafka/multitenancy.rb
    def set_current_user
      user = User.find_by(id: payload.dig('actor', 'id'))
      user.make_current if user.present? && !user.system_user?
    end
  end
end
