# frozen_string_literal: true

module Karafka
  module TaskManagement
    class TaskService
      def initialize(event:, payload:)
        @event = event
        @payload = payload
      end

      def call
        handler = SyncServiceFactory.build(
          checklistable_type: checklistable_type,
          event: @event,
          payload: @payload
        )
        handler&.call
      end

      private

      def checklistable_type
        @payload.dig('model_properties', 'checklistable_type')
      end
    end
  end
end
