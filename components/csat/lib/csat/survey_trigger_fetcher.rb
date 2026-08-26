# frozen_string_literal: true

module Csat
  module SurveyTriggerFetcher
    private

    def fetch_matched_survey
      survey_triggers = fetch_survey_triggers_by_type
      survey_triggers.each do |survey_trigger|
        next unless send_while.present? ? true : process_event_matching(survey_trigger)
        condition_data = survey_trigger.condition_data.deep_symbolize_keys
        return survey_trigger if condition_data.blank? || process_condition_data(condition_data)
      end
      return # return if no trigger matches
    end

    def fetch_survey_triggers_by_type
      case send_while
      when SurveyTrigger::SPECIFIC_EMAIL_RESPONSE
        fetch_surveys_by_event(Constants::MANUALLY_SELECTED)
      when SurveyTrigger::ANY_EMAIL_RESPONSE
        fetch_surveys_by_event(Constants::ALL_REPLIES)
      when SurveyTrigger::PLACE_HOLDER
        fetch_surveys_by_event
      else
        fetch_surveys_excluding_events([Constants::MANUALLY_SELECTED, Constants::ALL_REPLIES])
      end
    end

    # Helper method to fetch surveys based on the event name
    def fetch_surveys_by_event(event_name = nil)
      query_params = { workspace_id: [Workspace.current.display_id, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }
      query_params[:event] = { 'name' => event_name } if event_name.present?
      Workspace.ws_execution_rules_order(Account.current.survey_triggers.transactional.active_triggers_with_active_surveys.where(query_params))
    end

    # Helper method to fetch surveys excluding certain event names
    def fetch_surveys_excluding_events(excluded_events)
      Workspace.ws_execution_rules_order(Account.current.survey_triggers.transactional.active_triggers_with_active_surveys.where(workspace_id: [Workspace.current.display_id, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]).where.not(event: { 'name' => excluded_events }))
    end
  end
end
