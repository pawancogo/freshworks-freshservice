# frozen_string_literal: true

module Csat
  class TicketSrCleanupWorker < BaseWorker
    include Csat::SurveyServHelper

    sidekiq_options queue: :survey_sync, retry: 1
    BATCH_SIZE = 100

    def perform(args)
      args.symbolize_keys!
      set_current_user(args)

      surveyable_type = args[:is_archived] ? 'Helpdesk::ArchivedDB::Ticket' : 'Helpdesk::Ticket'

      Account.current.survey_results.where(
        surveyable_type: surveyable_type,
        surveyable_id: args[:ticket_id],
        workspace_id: args[:workspace_id]
      ).in_batches(of: BATCH_SIZE).each { |survey_result_batch| process_batch(args[:ticket_id], survey_result_batch, args[:workspace_id]) }
    end

    private

    def process_batch(ticket_id, survey_result_batch, workspace_id)
      survey_responses = survey_result_batch.each_with_object([]) do |survey_result, result|
        result << { id: survey_result.id, survey_id: survey_result.ss_survey_id, response_id: survey_result.ss_response_id } if survey_result.ss_response_id
        survey_result.destroy
      end

      # Handle response deletion for SS responses
      success_results, failure_results = remove_from_ss(survey_responses, workspace_id)
      Rails.logger.error("Success results : #{success_results}") # TODO: remove logger before deploying to prod
      Rails.logger.error("Failed to delete survey response(s) from survey serv for ticket: #{ticket_id}, survey_result_ids: #{failure_results.join(', ')}") if failure_results.present?
    end

    def remove_from_ss(survey_responses, workspace_id)
      # TODO: use bulk delete API once it is supported by platform
      Rails.logger.error("Deleting survey responses: #{survey_responses}") # TODO: remove logger before deploying to prod
      system_user_set = set_system_user
      results = survey_responses.each_with_object({ success: [], failure: [] }) do |response, results|
        result = SurveyService.call(action: :delete_response, params: { survey_id: response[:survey_id], response_id: response[:response_id], workspace_id: workspace_id})
        key = result[:success] ? :success : :failure
        results[key] << response[:id]
      end
      [results[:success], results[:failure]]
    ensure
      reset_system_user(system_user_set)
    end
  end
end
