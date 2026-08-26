# frozen_string_literal: true

module Karafka
  module Approval
    # Factory class to build the appropriate service class based on the event type
    class SyncServiceFactory
      EVENT_SERVICE_MAP = {
        'approval_create' => 'ApprovalCreateService',
        'approval_update' => 'ApprovalUpdateService',
        'approval_destroy' => 'ApprovalDestroyService',
        'approval_set_update' => 'ApprovalSetCreateAndUpdateService',
        'approval_set_create' => 'ApprovalSetCreateAndUpdateService',
      }.freeze

      # Builds the appropriate service class based on the event type
      #
      # @param event [String] the type of event (e.g., 'approval_create', 'approval_update')
      # @param model [Hash] the model data for the event
      # @return [Karafka::Approval::ApprovalService] an instance of the appropriate service class
      # @raise [ArgumentError] if the event type is unknown
      def self.build(event:, model:, model_changes:, associations:, action_epoch:)
        class_name = EVENT_SERVICE_MAP[event]
        unless class_name
          raise ArgumentError,
                "Unknown event type: #{event}. Expected one of: #{EVENT_SERVICE_MAP.keys.join(', ')}"
        end

        service_class = "Karafka::Approval::#{class_name}".safe_constantize
        service_class.new(event: event, model: model, model_changes: model_changes, associations: associations, action_epoch: action_epoch)
      end
    end
  end
end
