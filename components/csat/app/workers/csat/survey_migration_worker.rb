# frozen_string_literal: true

module Csat
  class SurveyMigrationWorker < BaseWorker
    include SurveyServHelper
    include SurveyMigrationHelper
    include SurveyTriggerMigrationHelper
    sidekiq_options queue: :survey_sync, retry: 1

    def perform(args)
      current_action = args[:action]
      survey = load_survey(args[:survey_id])
      migrated_info = current_action.eql?('destroy') ? args[:migrated_info]&.symbolize_keys : survey&.config&.dig(:survey_migrated_info)
      delete_migrated_survey(survey, migrated_info.dig(:survey_id), migrated_info.dig(:survey_trigger_id), args[:workspace_id]) if migrated_info.present?
      return if current_action.eql?('destroy')
      return unless survey
      current_workspace = set_current_workspace(args[:workspace_id])
      migrate_csat_survey(survey, current_action) if current_workspace
    end

    private

    def load_survey(survey_id)
      Account.current.surveys.find_by(id: survey_id)
    end

    def set_current_workspace(workspace_id)
      current_workspace = Account.current.workspaces_from_cache_by_display_ids[workspace_id]
      current_workspace.make_current if current_workspace
    end

    def delete_migrated_survey(survey, survey_id, survey_trigger_id, workspace_id)
      if survey_trigger_id.present?
        survey_trigger = Account.current.survey_triggers.find_by(id: survey_trigger_id, workspace_id: workspace_id)
        if survey_trigger
          survey_trigger.migrated_trigger = true
          survey_trigger.destroy
        end
        Rails.logger.info "Sucessfully deleted survey trigger survey id : #{survey_id} survey_trigger_id : #{survey_trigger_id}"
      end
      if survey_id.present?
        update_survey_migration_sync(survey_id, workspace_id)
        response = ::Csat::SurveyService.call(action: :delete, params: { survey_id: survey_id, workspace_id: workspace_id })
        Rails.logger.info "Failed to delete migrated survey in survey serv:: #{survey_id}" unless response&.dig(:success)
      end
      return unless survey
      survey.config.delete(:survey_migrated_info)
      survey.update_columns(config: survey.config)
    end
  end
end
