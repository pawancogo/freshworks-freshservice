# frozen_string_literal: true

module Karafka
  module AiAgent
    class SyncServiceFactory
      EVENT_SERVICE_MAP = {
        'agent_create' => 'AiAgentUpsertService',
        'agent_update' => 'AiAgentUpsertService',
        'agent_delete' => 'AiAgentDestroyService'
      }.freeze

      # Builds the appropriate service class based on the event type
      #
      # @param event [String] the type of event (e.g., 'agent_create', 'agent_update')
      # @param payload [Hash] the payload data for the event
      # @param model_properties [Hash] the model properties for the event
      # @param model_changes [Hash] the model changes for the event
      # @param associations [Hash] the associations for the event
      # @param action_epoch [String] the action epoch for the event
      # @param account_id [Integer] the account id for the event
      # @return [Karafka::AiAgent::SyncService] an instance of the appropriate service class
      # @raise [ArgumentError] if the event type is unknown
      def self.build(event:, payload:, model_properties:, model_changes:, associations:, action_epoch:, account_id:)
        class_name = EVENT_SERVICE_MAP[event]
        unless class_name
          raise ArgumentError,
                "Unknown event type: #{event}. Expected one of: #{EVENT_SERVICE_MAP.keys.join(', ')}"
        end

        service_class = "Karafka::AiAgent::#{class_name}".safe_constantize
        raise NameError, "Service class Karafka::AiAgent::#{class_name} could not be loaded" unless service_class
        service_class.new(event: event, payload: payload, model_properties: model_properties, model_changes: model_changes, associations: associations, action_epoch: action_epoch, account_id: account_id)
      end
    end
  end
end
