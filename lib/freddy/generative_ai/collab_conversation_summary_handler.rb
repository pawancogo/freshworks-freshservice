# frozen_string_literal: true
module Freddy
  module GenerativeAi
    class CollabConversationSummaryHandler < BaseHandler
      def initialize(params:)
        super(params: params)
        @thread_id = params[:context][:thread_id]
        @tool = params[:context][:tool]
      end

      def rts_req_body
        req_body = {
          thread_id: @thread_id,
          tool: @tool,
          errors: errors
        }
        req_body.merge!(generated_text: MarkdownUtils.markdown_to_html(generated_text)) if generated_text.present?
        req_body
      end
    end
  end
end
