# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Msteams
      module SolutionSuggestionsFeedback
        # Shared TeamsHooks wiring for thumbs-up/thumbs-down MS Teams feedback flows.
        module TeamsFeedbackDelivery
          private

          def post_feedback_message
            return if chat_ai_agent_deployed_in_account_level?
            ServiceBot::Actions::TeamsHooks.new(payload: payload.merge(view_id: view_id)).call
          end

          def delete_feedback_buttons
            return unless chat_ai_agent_deployed_in_account_level?
            ServiceBot::Actions::TeamsHooks.new(payload: delete_feedback_buttons_payload.merge(view_id: view_id)).call
          end

          def delete_feedback_buttons_payload
            scope.eql?('DM') ? delete_buttons_payload.teams_dm_payload : delete_buttons_payload.teams_channel_payload
          end

          def delete_buttons_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: payload_value['context'],
              template: :text_message,
              template_params: { message: "" }
            )
          end

          def scope
            @params[:action_block][:group_id].present? ? 'GROUP' : 'DM'
          end

          def set_locale
            Helpdesk::Utils::LocaleMethods.set_locale if scope.eql?('DM')
          end
        end
      end
    end
  end
end
