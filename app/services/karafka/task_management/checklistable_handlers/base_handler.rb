# frozen_string_literal: true

module Karafka
  module TaskManagement
    module ChecklistableHandlers
      class BaseHandler
        def initialize(event:, payload:)
          @event = event
          @payload = payload
        end

        def call
          method_name = "handle_#{@event}"
          send(method_name) if respond_to?(method_name, true)
        end

        private

        def checklistable_id
          @payload.dig('model_properties', 'checklistable_id')
        end

        def checklistable_type
          @payload.dig('model_properties', 'checklistable_type')
        end

        def workspace_id
          @payload.dig('model_properties', 'workspace_id')
        end

        def actor_id
          @payload.dig('actor', 'id')
        end

        def model_changes
          @payload.dig('changes', 'model_changes') || {}
        end
      end
    end
  end
end
