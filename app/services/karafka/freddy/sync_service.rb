# frozen_string_literal: true

module Karafka
  module Freddy
    class SyncService < ApplicationService
      def initialize(event:, payload:)
        @event = event
        @payload = payload
      end

      def call
        Karafka::Freddy::ConsumerFactory.build(event: @event, payload: @payload).call
      end
    end
  end
end
