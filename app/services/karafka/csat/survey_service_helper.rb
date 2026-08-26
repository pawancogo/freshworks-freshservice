# frozen_string_literal: true
module Karafka
  module Csat
    module SurveyServiceHelper
      def fetch_survey_triggers(model)
        workspace_id = model['survey']['workspace_id']
        sql_query = { survey_id: model['survey_id'] }
        sql_query[:workspace_id] = workspace_id unless workspace_id.to_i.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        current_account.survey_triggers.where(sql_query)
      end

      def update_survey_info(model, key)
        fetch_survey_triggers(model).find_each(batch_size: 30) do |survey_trigger|
          survey_trigger.survey_info[key] = model['survey'][key]
          survey_trigger.update_columns(survey_info: survey_trigger.survey_info)
        end
      end

      def compute_survey_host(transaction_id)
        return current_account.host if transaction_id.blank?

        ticket = current_account.tickets.find_by(display_id: transaction_id.to_s.split('__').last)
        ticket&.portal_host
      end

      def full_survey_link(survey_link, survey_host)
        "#{::Csat::Constants::HTTPS}://#{survey_host}#{survey_link}"
      end
    end
  end
end
