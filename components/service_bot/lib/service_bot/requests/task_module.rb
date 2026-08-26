# frozen_string_literal: true

module ServiceBot
  module Requests
    class TaskModule < ServiceBot::Request
      include ServiceBot::Helpers::SrActionsHelper
      include ServiceBot::Helpers::IncidentActionsHelper

      def process_req
        @action = params.dig(:teamsPayload, :action) || params['task_action']
        @response = ServiceBot::Responses::TaskModuleResponse.new({task_action: @action})
        if SR_TASK_ACTIONS.include?(@action)
          perform_sr_action
        elsif INCIDENT_TASK_ACTIONS.include?(@action)
          return perform_incident_action
        else
          Rails.logger.error("Invalid task module action: #{@action} for account_id #{Account.current.id}")
          show_err_message(I18n.t('answer_bot.internal_server_error'))
        end
        ServiceBot::TaskModuleBlueprint.render_as_json(@response, view: @response.blueprint_view)
      end

      private

      def show_err_message(message)
        @response.message = message
        @response.task_action = :error_message
        @response.template = :default_card
      end
    end
  end
end
