# frozen_string_literal: true
module ServiceBot::FreddyCallbackHandlers::Slack::Common
  def template_common_values(scope, feedback_property: nil)
    {
      trace_id: trace_id,
      search_on_portal_url: search_on_portal_url(feedback_property),
      parent_thread_id: parent_thread_id,
      group_id: @params[:channel_context][:group_id],
      query_text: query_text,
      parent_query_text: parent_query_text,
      scope: scope,
      conversation_id: @params[:conversation_id],
      raise_ticket: "FS_SERVICE_BOT_RAISE_A_TICKET_IN_#{scope}",
      action_id: "FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_#{scope}",
      event_type: @params[:channel_context][:event_type],
      markdown_text: markdown_text,
      channel_unique_id: @params[:channel_context][:channel_unique_id],
      video_call_link: get_common_video_call_link,
      auto_ticket: slack_auto_ticket
    }
  end

  def query_text
    @params[:query_text][0..500]
  end

  private

  def trace_id
    @params[:message_id]
  end

  def search_on_portal_url(feedback_property)
    Rails.application.routes.url_helpers.support_search_url(host: Account.current.host, protocol: 'https', trace_id: trace_id, term: query_text, feedback_property: feedback_property, conversation_id: @params[:conversation_id])
  end

  def parent_thread_id
    @params[:channel_context][:channel_thread_id] || @params[:channel_context][:channel_message_id]
  end

  def parent_query_text
    return unless @params[:parent_query_text]
    @params[:parent_query_text][0..500]
  end

  def markdown_text
    @params[:channel_context][:markdown_text]
  end

  def chatgpt_enabled?
    Account.current.va_summarize_enabled? && Account.current.conversational_support_in_slack_channel?
  end

  def feedback_message
    chatgpt_enabled? ? " " : I18n.t('answer_bot.templates.try_below_options')
  end

  def summary_response_status?
    @params[:responses].first.dig(:intent_meta, :status).eql?(ServiceBot::SUMMARIZATION_STATUS)
  end

  def conv_summary_from_freddy
    ServiceBot::Freddy::ConvSummary.new( params: @params ).call
  end

  def get_common_video_call_link
    return unless Account.current.mee_agent_live_handover?
    handover_config = Config.agent_handover_links&.config || {}
    channel = @params[:channel_context][:channel_type].to_sym
    handover_config.dig(channel, :agent_live_link)
  end

  def slack_auto_ticket
    return unless Account.current.mee_agent_live_handover? && Account.current.mee_slack_auto_ticket_creation?
    ServicebotThread.auto_ticket.find_by(thread_id: @params.dig(:channel_context, :channel_thread_id))&.threadable
  end
end
