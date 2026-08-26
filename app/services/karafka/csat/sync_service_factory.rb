# frozen_string_literal: true

module Karafka
  module Csat
    # Factory class to build the appropriate service class based on the event type
    class SyncServiceFactory
      EVENT_SERVICE_MAP = {
        'survey_deleted' => 'SurveyDeleteService',
        'survey_created' => 'SurveyCreateService',
        'survey_updated' => 'SurveyUpdateService',
        'survey_language_enable' => 'SurveyLanguageService',
        'survey_language_disable' => 'SurveyLanguageService',
        'survey_language_add' => 'SurveyLanguageService',
        'survey_language_remove' => 'SurveyLanguageService',
        'survey_state_change' => 'SurveyStateChangeService',
        'response_updated' => 'ResponseUpdateService',
        'teams_trigger' => 'TeamsTriggerService',
        'slack_trigger' => 'SlackTriggerService',
        'gchat_trigger' => 'GchatTriggerService'
      }.freeze

      # Builds the appropriate service class based on the event type
      #
      # @param event [String] the type of event (e.g., 'survey_created', 'survey_deleted')
      # @return [Karafka::Survey::SurveyService] an instance of the appropriate service class
      def self.build(event:, model:)
        class_name = EVENT_SERVICE_MAP[event]
        service_class = "Karafka::Csat::#{class_name}".safe_constantize
        service_class.new(event: event, model: model)
      end
    end
  end
end
