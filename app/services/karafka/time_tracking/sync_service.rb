# frozen_string_literal: true

module Karafka
  module TimeTracking
    class SyncService < ApplicationService
      attr_reader :event, :payload

      def initialize(event:, payload:)
        @event = event
        @payload = payload
      end

      def call
        Karafka::TimeTracking::SyncServiceFactory.build(event: event, payload: payload).call
      end
    end
  end
end
