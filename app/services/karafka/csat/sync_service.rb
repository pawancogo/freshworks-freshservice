# frozen_string_literal: true

module Karafka
  module Csat
    class SyncService < ApplicationService
      attr_reader :event, :model

      def initialize(event:, model:)
        @event = event
        @model = model
      end

      def call
        Karafka::Csat::SyncServiceFactory.build(event: @event, model: @model).call
      end
    end
  end
end
