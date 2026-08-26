# frozen_string_literal: true

module ServiceBot
  module Portal
    module Handlers
      class BaseIntentHandler
        include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern
        METADATA_BUILDER_REGISTRY = {
          feedback: ServiceBot::Portal::Builders::FeedbackBuilder,
          raise_a_ticket: ServiceBot::Portal::Builders::ActionBuilder
        }.with_indifferent_access

        def initialize(params, template_params, options = {})
          @params = params
          @template_params = template_params
          @mime_type_override = options[:mime_type]
        end

        def response
          @params[:responses].first
        end

        def build_payload
          {
            mime_type: mime_type,
            message_id: response[:message_id],
            content: content.to_json,
            metadata: metadata
          }
        end

        def mime_type
          @mime_type_override || 'text/md'
        end

        private

        def content
          {
            summary_text: summary_text,
            type: content_type,
            items: items
          }.freeze
        end

        def summary_text
          @template_params[:message]
        end

        def content_type
          'message'
        end

        def items
          []
        end

        def action_array
          @action_array ||= build_actions
        end

        def metadata
          @metadata ||= build_metadata
        end

        def build_metadata
          base_metadata = build_base_metadata_fields.dup
          base_metadata[:sources] = extract_sources
          base_metadata[:search_keywords] = response[:search_keywords] if response[:search_keywords].present?
          base_metadata[:fallback_search] = @params[:fallback_search_required] || false
          base_metadata.merge!(build_metadata_feedback)
          add_actions_to_metadata(base_metadata)
          base_metadata
        end

        def build_base_metadata_fields
          {
            trace_id: @params[:message_id],
            conversation_id: response[:conversation_id]
          }.freeze
        end

        def build_metadata_feedback
          @feedback ||= build_with_builder(METADATA_BUILDER_REGISTRY[:feedback])
        end

        def build_metadata_actions
          return @metadata_actions if defined?(@metadata_actions)
          @metadata_actions = []
          @metadata_actions << build_raise_ticket_action if [:feedback_and_raise_ticket, :raise_ticket_only].include?(@template_params[:feedback])
          @metadata_actions
        end

        def build_raise_ticket_action
          unless chat_ai_agent_deployed_in_account_level?
            ServiceBot::Freddy::ConvSummary.new(
              params: @params.merge(conversation_id: @params.dig(:metadata, :conversation_id) || @params[:conversation_id])
            ).call
          end
          ServiceBot::Portal::Builders::RaiseTicketAction.new(params: @params, action_type: 'link').build
        end

        def build_actions
          build_with_builder(METADATA_BUILDER_REGISTRY[:raise_a_ticket])
        end

        def extract_sources
          []
        end

        def add_actions_to_metadata(base_metadata)
          metadata_actions = build_metadata_actions
          actions_to_add = determine_actions(metadata_actions, base_metadata)
          base_metadata[:actions] = actions_to_add if actions_to_add.present?
        end

        def determine_actions(metadata_actions, base_metadata)
          feedback_data = base_metadata[:feedback]
          if feedback_data.is_a?(Hash) && feedback_data[:enabled] == false
            merge_additional_actions(metadata_actions)
          else
            metadata_actions
          end
        end

        def merge_additional_actions(metadata_actions)
          metadata_actions.concat(action_array) unless action_array.empty?
          metadata_actions
        end

        private

        def build_with_builder(builder_class)
          builder_class.new(params: @params, template_params: @template_params).build
        end
      end
    end
  end
end
