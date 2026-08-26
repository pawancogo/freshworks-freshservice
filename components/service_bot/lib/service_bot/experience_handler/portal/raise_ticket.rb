# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Portal
      class RaiseTicket
        include ServiceBot::ExperienceHandler::Helper::IncidentSummaryStore
        include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern
        def initialize(params:)
          @params = params
          @account = Account.current
          @user = User.current
        end

        def call
          conv_summary_from_freddy
          send_freddy_feedback
          success_response
        end

        private

        def send_freddy_feedback
          ServiceBot::Freddy::Feedback.new(trace_id: @params['metadata']['trace_id'], property: :click_raise_ticket, params: freddy_feedback_payload).call
        end

        def freddy_feedback_payload
          { is_helpful: "true", event_source: event_source, conversation_id:  conversation_id }
        end

        def event_source
          ServiceBot::EVENT_SOURCE[@params['channel_type'].downcase.to_sym] || 'support_portal'
        end

        def success_response
          ServiceBot::ExperienceHandler::Portal::Response.new(@params, data: data).call
        end

        def data
          {
            redirect_url: ServiceBot::SUPPORT_PORTAL_ACTION_IDS_URLS[@params['action_id'].to_sym],
            payload: prefilled_form_params
          }
        end

        def conversation_id
          @params.dig(:metadata, :conversation_id)
        end

        def conv_summary_from_freddy
          return if chat_ai_agent_deployed_in_account_level?
          ServiceBot::Freddy::ConvSummary.new(params: conv_summary_params).call
        end

        def conv_summary_params
          @params.merge(conversation_id: conversation_id)
        end

        def prefilled_form_params
          wait_for_incident_form_fields do |success|
           if success
             { description: messages['conversation_summary'], subject: messages['subject'] }
           else
             nil
           end
         end
       end
      end
    end
  end
end
