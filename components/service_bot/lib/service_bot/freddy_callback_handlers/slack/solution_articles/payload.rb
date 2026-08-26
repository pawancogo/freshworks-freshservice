# frozen_string_literal: true

module ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticles::Payload
  include ServiceBot::FreddyCallbackHandlers::Slack::Common
  include ServiceBot::Message::Slack::StreamingMessageHandler
  include ServiceBot::Message::Slack::AutoTicketCreationMethods
  SUGGESTION_COUNT = 3

  private

  def article_suggestions_summarized
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: Account.current.mee_slack_streaming? ? channel_context : @params[:channel_context],
      template: :kbase_articles_summary,
      template_params: {
        summarized_content: summarized_content,
        public: public?,
        citations: Account.current.virtual_agent_v3?,
        context_switch_message: context_switch_message,
        articles: suggested_articles,
        external_articles: external_articles,
        auto_ticket_creation: va_auto_incident_creation_enabled?
      }.merge(template_common_values(scope, feedback_property: 'solutions').merge(summarized_template_params))
    )
  end

  def article_suggestions_list
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: Account.current.mee_slack_streaming? ? channel_context : @params[:channel_context],
      template: :kbase_articles_list,
      template_params: {
        articles: suggested_articles,
        public: public?,
        auto_ticket_creation: va_auto_incident_creation_enabled?
      }.merge(template_common_values(scope, feedback_property: 'solutions')).merge(template_values)
    )
  end

  def article_suggestions
    summarized_content.present? ? article_suggestions_summarized : article_suggestions_list
  end

  def summarized_content
    @params[:responses].first.dig(:intent_meta, :summarized_content)
  end

  def feedback_control_suggestions
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: @params[:channel_context],
      template: feedback_controls_template,
      template_params: template_common_values(scope, feedback_property: 'solutions').merge(summarized_template_params)
    )
  end

  def suggested_articles
    @articles[0, SUGGESTION_COUNT]
  end

  def template_values
    ServiceBot::TemplateValues::SolutionArticles.new(params: params).call
  end

  def params
    {
      params: @params,
      result_articles: @articles
    }
  end

  def feedback_controls_template
    summarized_content.present? ? :channel_summary_feedback_controls : :channel_feedback_controls
  end

  def summarized_template_params
    conversational_support_enabled? ? { feedback_controls: { show_thumbs_up: !va_auto_incident_creation_enabled?, show_thumbs_down: !va_auto_incident_creation_enabled?, hide_raise_a_ticket: true, v3_raise_ticket: (Account.current.virtual_agent_v3? && !va_auto_incident_creation_enabled?), agent_live_handover: Account.current.mee_agent_live_handover? } } : template_values
  end

  def conversational_support_enabled?
    Account.current.conversational_support_in_slack_channel? && Account.current.va_summarize_enabled?
  end

  def context_switch?
    @params[:channel_context][:scope].eql?('GROUP') && !public?
  end

  def context_switch_message
    ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder.new(params: @params).call if context_switch?
  end

  def conversational_support?
    summary_response_status? && (multiturn_support_in_slack_channel? || (conversational_support_enabled? && summarized_content.present?)) && virtual_agent_v3?
  end

  def multiturn_support_in_slack_channel?
    Account.current.multiturn_support_in_slack_channel? && Account.current.va_summarize_enabled?
  end

  def virtual_agent_v3?
    Account.current.va_summarize_enabled? && Account.current.virtual_agent_v3?
  end

  def external_articles
    @params[:responses].first.dig(:intent_meta, :articles).select { |article| article[:source_type] == 'external' }
  end
end
