# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Slack
      module RaiseTicket
        module TemplateParamsHelper
          def default_template_params
            context.merge(
              scope: slack_scope,
              email_id: user_email,
              query_text: query_text,
              state: state,
              hash: hash,
              is_conversation: conversation?,
              external_group_id: slack_channel_id || private_metadata['external_group_id'],
              channel_id: channel_id,
              ts: parent_message_ts || private_metadata['ts'],
              ask_feedback: ask_feedback?,
              ext_channel_id: preserved_context['ext_channel_id']
            )
          end

          private

          def context
            return {} if payload_type.in?(%w(shortcut message_action))
            {
              parent_thread_id: preserved_context['parent_thread_id'],
              group_id: preserved_context['group_id'],
              trace_id: preserved_context['trace_id'],
              is_helpful: preserved_context['is_helpful'],
              response_url: response_url,
              conversation_id: preserved_context['conversation_id'],
              channel_unique_id: preserved_context['channel_unique_id']
            }
          end

          def slack_scope
            @params[:action_block][:scope]
          end

          def user_email
            actionee_email || app_user_email
          end

          def response_url
            response_url_from_button || private_metadata['response_url']
          end

          def response_url_from_button
            @params.dig('action_block', 'payload', 'responseUrl')
          end

          def query_text
            return if payload_type.in?(%w(shortcut))
            stripped_query_text || ticket_conversation || message_text
          end

          def ticket_conversation
            @ticket_conversation ||= ServiceBot::ExperienceHandler::Slack::Conversation.new(params: @params).call
          end

          def ask_feedback?
            preserved_context['ask_feedback']
          end

          def stripped_query_text
            add_user_mentions(preserved_context['query_text'].gsub(ServiceBot::MESSAGE_LINK_SEARCH_REGEX, ServiceBot::MESSAGE_LINK_TAG_MODIFIER).gsub(ServiceBot::MESSAGE_SLACK_CHANNEL_NAME_SEARCH_REGEX) { |_match| ($1) ? '#' + $1 : '' }.squish) if preserved_context['query_text'].present?
          end
        end
      end
    end
  end
end
