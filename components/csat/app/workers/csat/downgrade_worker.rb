# frozen_string_literal: true

module Csat
  class DowngradeWorker < BaseWorker
    include SurveyServHelper

    sidekiq_options queue: :survey_sync, retry: 1

    def perform(_)
      return if pro_enterprise_account?

      system_user_set = set_system_user
      Account.current.workspaces_from_cache.each do |workspace|
        workspace.make_current
        paginate_and_fetch_surveys.each { |survey| pause_survey(survey) }
        workspace.survey_triggers.where(trigger_type: SurveyTrigger.trigger_types[:scheduled]).in_batches(of: Constants::DOWNGRADE_BATCH_SIZE) { | batch_records | batch_records.update(active: false) }
        Workspace.reset_current
      end
    ensure
      Workspace.reset_current
      reset_system_user(system_user_set)
    end

    private

    def pause_survey(survey)
      Csat::SurveySandboxService.call(action: :pause, params: { survey_id: survey['id'] })
    end

    def paginate_and_fetch_surveys
      results = []

      next_token = nil
      params = { state: Constants::STATUS_ACTIVE_SURVEYS, theme_type: Constants::THEME_TYPE_NPS, per_page: Constants::DOWNGRADE_BATCH_SIZE, workspace_id: Workspace.current.display_id }
      loop do
        list_response = Csat::SurveySandboxService.call(action: :list, params: params.merge({ next_token: next_token }))
        break Rails.logger.error("Could not fetch NPS surveys for account: #{Account.current.id}; workspace: #{Workspace.current.display_id}") if list_response[:success] == false

        results += list_response['surveys']

        next_link = list_response.dig(:meta, 'next', 'href')
        break if next_link.nil?

        next_token = CGI.parse(URI.parse(next_link).query)['next_token'][0]
      end

      results
    end
  end
end
