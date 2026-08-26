# frozen_string_literal: true
module ServiceBot
  module Collaboration
    class SendThreadMessage
      include ServiceBot::Collaboration::CreateCollaboration
      include ServiceBot::Collaboration::TemplateParamsFactory

      def initialize(params)
        super(params)
        @thread_id = params[:thread_id]
        @conv_summary_text = params[:summary_text]
        @adaptive_card_template = "#{params[:tool]}_conversation_summary".to_sym
      end

      def call
        http_call
      end

      private

      def payload
        ServiceBot::Actions::MessagePayloadFactory.new(
          context: thread_context,
          template: @adaptive_card_template,
          template_params: template_params
        ).collaboration_thread_message_payload
      end

      def template_params
        {
          initiator: User.current.first_name(strip: true),
          ticket: context_item,
          conv_summary_text: @conv_summary_text
        }
      end

      def thread_context
        {
          channel_type: @tool,
          thread_id: @thread_id
        }
      end
    end
  end
end
