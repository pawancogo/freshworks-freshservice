# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Portal
      class BaseIntent
        KNOWLEDGE_SOURCE_ANNOTATION_TYPES = %w[solution_article reference_link file].freeze

        def initialize(params:)
          @params = params.respond_to?(:to_unsafe_h) ? params.to_unsafe_h : params.to_h
          @params = @params.with_indifferent_access
          @current_account = Account.current
          @current_user = User.current
        end

        def call
          post_message_to_handler
        end

        private

        def post_message_to_handler
          ServiceBot::Rts::PushToRts.new(params: rts_params).call
        end

        def rts_params
          {
            channel_name: channel_context[:rts_channel],
            ti: channel_context[:request_id],
            message: message_payload
          }
        end

        def channel_context
          @params.dig(:metadata, :channel_context)
        end

        def message_payload
          ServiceBot::Portal::MessagePayloadFactory.new(
            params: params_for_payload_factory,
            template_name: template_name,
            template_params: template_params,
            mime_type: mime_type
          ).payload
        end

        # Params shape expected by Portal handlers (responses with message_id, conversation_id).
        def params_for_payload_factory
          {
            responses: [
              {
                message_id: message_id,
                conversation_id: conversation_id,
                annotations: annotations
              }
            ],
            message_id: message_id,
            conversation_id: conversation_id,
            channel_type: channel_context[:channel_type],
            reply_contents: reply_contents,
            preview: preview?,
            rts_channel: channel_context[:rts_channel]
          }.with_indifferent_access
        end

        def reply_contents
          @params.dig(:intent_params, :messages, 0, :reply_contents)
        end

        def message_id
          channel_context[:request_id].presence
        end

        def preview?
          ActiveModel::Type::Boolean.new.cast(channel_context[:preview])
        end

        def conversation_id
          @params[:product_ticket_id]
        end

        def annotations
          @params.dig(:intent_params, :messages)&.first&.dig(:annotations) || []
        end

        def knowledge_source_annotations
          annotations.any? { |annotation| KNOWLEDGE_SOURCE_ANNOTATION_TYPES.include?(annotation[:type].to_s) }
        end

        def template_name
          raise NotImplementedError, "#{self.class} must implement #template_name"
        end

        def template_params
          raise NotImplementedError, "#{self.class} must implement #template_params"
        end

        def mime_type
          'text/md'
        end

        # First text message content from A3 intent_params.messages (for simple_message template).
        def message_text
          message.dig(:message_content, :content).presence || ''
        end

        def message
          @_message ||= @params.dig(:intent_params, :messages)&.first&.with_indifferent_access || {}
        end

        def action_annotations
          @_action_annotations ||= message[:action_annotations] || []
        end

        def system_action_annotation
          return @_system_action_annotation if defined?(@_system_action_annotation)

          @_system_action_annotation = action_annotations.find { |a| a.dig(:meta, :system_action_info).present? }
        end

        def system_action_id
          system_action_annotation&.dig(:meta, :system_action_info, :id)
        end

        def parse_json_body(body)
          return body.with_indifferent_access if body.is_a?(Hash)
          return body unless body.is_a?(String)

          parsed = JSON.parse(body)
          parsed.is_a?(Hash) ? parsed.with_indifferent_access : parsed
        rescue JSON::ParserError
          nil
        end
      end
    end
  end
end
