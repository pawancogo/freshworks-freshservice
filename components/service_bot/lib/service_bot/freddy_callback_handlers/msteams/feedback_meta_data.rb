# frozen_string_literal: true
module ServiceBot::FreddyCallbackHandlers::Msteams::FeedbackMetaData
  include ServiceBot::Helpers::AccountDomainHelper
  def feedback(scope, feedback_property: nil)
    {
      account_id: Account.current.id,
      trace_id: trace_id,
      is_helpful: false,
      query_text: parent_query_text || query_text,
      keyword_query: freddy_response[:keyword_query] || query_text,
      search_on_portal_url: search_on_portal_url(feedback_property),
      scope: scope,
      conversation_id: @params[:conversation_id],
      raise_ticket: "FS_SERVICE_BOT_MSTEAMS_RAISE_A_TICKET_IN_#{scope}",
      place_request_action_id: "FS_SERVICE_BOT_MSTEAMS_PLACE_SERVICE_REQUEST_IN_#{scope}",
      account_domain: account_domain,
      event_type: @params[:channel_context][:event_type]
    }
  end

  private

  def freddy_response
    @params[:responses].first
  end

  def query_text
    @params[:query_text]
  end

  def search_on_portal_url(feedback_property)
    Rails.application.routes.url_helpers.support_search_url(host: Account.current.host, protocol: 'https', trace_id: trace_id, term: query_text, feedback_property: feedback_property, conversation_id: @params[:conversation_id])
  end

  def trace_id
    @params[:message_id]
  end

  def parent_query_text
    return unless @params[:parent_query_text]
    @params[:parent_query_text][0..500]
  end

  def conv_summary_from_freddy
    ServiceBot::Freddy::ConvSummary.new( params: @params ).call
  end
end
