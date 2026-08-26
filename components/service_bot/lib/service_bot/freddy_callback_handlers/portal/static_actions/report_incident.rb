# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Portal
      module StaticActions
        class ReportIncident < BaseIntent
          private

          def template_name
            :simple_message
          end

          def template_params
            {
              message: I18n.t('answer_bot.report_incident_default'),
              raise_a_ticket: true
            }
          end
        end
      end
    end
  end
end
