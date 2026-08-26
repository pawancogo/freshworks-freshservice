# frozen_string_literal: true
module ServiceBot
  module Collaboration
    class ConversationSummaryNoteView
      def initialize(params)
        @body = params[:body]
        @thread_url = params[:thread_url]
        @channel_name = params[:channel_name]
        @tool = params[:tool]
      end

      def call
        locals = {
          summary_body: @body,
          thread_url: @thread_url,
          channel_name: @channel_name,
          tool_icon: AssetHelper.cdn_url("collaboration/#{@tool}.png", { host: Account.current.host, protocol: Account.current.url_protocol })
        }
        conv_summary_html = VIEW.render('conversation_summary', locals: locals)
        conv_summary_html.gsub("\n", '')
      end

      VIEW = ActionView::Base.with_empty_template_cache.new(ActionView::LookupContext.new(ServiceBot::Collaboration::Constants::COLLABORATION_TEMPLATES_PATH), {}, nil)
      private_constant :VIEW
    end
  end
end
