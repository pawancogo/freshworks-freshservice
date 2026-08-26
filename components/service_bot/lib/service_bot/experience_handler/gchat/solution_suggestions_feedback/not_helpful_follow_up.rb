# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Gchat
      module SolutionSuggestionsFeedback
        module NotHelpfulFollowUp
          TEMPLATE = :gchat_static_raise_a_ticket

          private

          def post_not_helpful_follow_up(group_scope:)
            ServiceBot::Actions::PostMessage.new(
              payload: not_helpful_payload(group_scope: group_scope)
            ).call
          end

          def not_helpful_payload(group_scope:)
            factory = ServiceBot::Actions::MessagePayloadFactory.new(
              context: not_helpful_context(group_scope: group_scope),
              template: TEMPLATE,
              template_params: not_helpful_template_params
            )
            group_scope ? factory.channel_payload : factory.dm_payload
          end

          def not_helpful_context(group_scope:)
            base_context = channel_context
            return base_context if group_scope

            base_context.merge(dm_thread_id: base_context[:channel_thread_id])
          end

          def not_helpful_template_params
            {
              message: I18n.t('answer_bot.templates.not_helpful_feedback'),
              raise_ticket_portal_url: ServiceBot::Gchat::RaiseTicketPortalUrl.build(
                user: User.current,
                query_text: preserved_context['query_text'],
                trace_id: preserved_context['trace_id'],
                conversation_id: preserved_context['conversation_id'],
                is_helpful: false
              )
            }
          end
        end
      end
    end
  end
end
