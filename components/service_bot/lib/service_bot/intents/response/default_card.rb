# frozen_string_literal: true

module ServiceBot::Intents::Response::DefaultCard
  def default_card(show_button: true, message: I18n.t('answer_bot.default_text'), is_helpful: false)
    @message = message
    @response_hash = {
      template: :default_card,
      values:
        {
          show_button: show_button,
          feedback_meta: feedback_meta(is_helpful: is_helpful),
          raise_a_ticket: I18n.t('answer_bot.templates.raise_a_ticket')
         }
     }
  end

  def feedback_meta(is_helpful: false)
    {
      account_id: Account.current.id,
      trace_id: @trace_id,
      is_helpful: is_helpful,
      query_text: @query_text,
      keyword_query: @keyword_query
    }
  end
end
