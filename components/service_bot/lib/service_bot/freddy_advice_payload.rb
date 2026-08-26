# frozen_string_literal: true

class ServiceBot::FreddyAdvicePayload
  include ServiceBot::Helpers::NotificationHelper
  FREDDY_UI_ACTIONS = %w(search_service_item search_solution_article).freeze
  HYBRID_RESPONSE_SIZE = 10
  FEEDBACK_HANDLER =
    {
      search_service_item: 'search_item_to_freddy',
      search_solution_article: 'search_article_to_freddy'
    }.with_indifferent_access
  INTENT_PREFERENCES =
    {
      search_service_item:
        {
          solution_articles_enabled: false,
          service_items_enabled: true,
          static_actions_enabled: false,
          smalltalk_enabled: false
        },
      search_solution_article:
        {
          solution_articles_enabled: true,
          service_items_enabled: false,
          static_actions_enabled: false,
          smalltalk_enabled: false
        }
    }.with_indifferent_access

  INTENT_PREFERENCES.default =
    {
      solution_articles_enabled: true,
      service_items_enabled: true,
      hybrid_response_enabled: true,
      hybrid_response_size: HYBRID_RESPONSE_SIZE
    }

  UI_ACTIONS = {
    search_service_item: 'more_service_items',
    search_solution_article: 'more_solution_articles'
  }.with_indifferent_access

  def initialize(params: , channel_context:)
    @params = params
    @params = @params.to_h.with_indifferent_access if @params.respond_to?(:to_h)
    @channel_context = channel_context
  end

  def freddy_ui_action?
    freddy_ui_action.in?(FREDDY_UI_ACTIONS)
  end

  def call
    send_feedback_to_freddy if freddy_ui_action?
    ask_advice_payload.tap do |output|
      output[:ui_action] = feedback_control_button_value
      output[:excluded_ids] = excluded_ids
      output[:message_id] = trace_id
    end
  end

  private

  def freddy_ui_action
    @_action_type ||= @params.dig('message', 'content', 'payLoad', 'freddy_ui_action')
  end

  def trace_id
    @_trace_id ||= @params.dig('message', 'content', 'payLoad', 'trace_id')
  end

  def conversation_id
    @params.dig('message', 'content', 'payLoad', 'conversation_id')
  end

  def feedback_property
    FEEDBACK_HANDLER[freddy_ui_action]
  end

  def send_feedback_to_freddy
    ServiceBot::Freddy::Feedback.new(trace_id: trace_id, property: feedback_property, params: feedback_params ).call
  end

  def ask_advice_payload
    @_payload ||= {
        intent_preferences: {
          static_action_classes: ['fservice_requester_actions']
        }.deep_merge(advice_intent_preferences),
        conversation_id: conversation_id,
        channel_type: :chat,
        channel_product: @params[:channel_type] || @params[:channelType],
        channel_context: @channel_context.deep_merge('intent_preferences': (advice_intent_preferences.slice(:solution_articles_enabled, :service_items_enabled)))
    }
  end

  def excluded_ids
    @_excluded_ids ||= @params.dig('message', 'content', 'payLoad', 'excluded_ids')
  end

  def feedback_control_button_value
    excluded_ids ? UI_ACTIONS[freddy_ui_action] : freddy_ui_action
  end

  def feedback_params
    @params.merge(conversation_id: conversation_id)
  end

  def advice_intent_preferences
    freddy_ui_action.present? ? INTENT_PREFERENCES[freddy_ui_action] : level_one_intent_preferences
  end

  def suggestions_enabled?
    msteams_flag_configured?(Integrations::Constants::MSTEAMS_ML_SUGGESTIONS.to_sym)
  end

  def level_one_intent_preferences
    Account.current.virtual_agent_with_esm? ? va_intent_preferences : lower_plan_intent_preferences
  end

  def lower_plan_intent_preferences
    {
      static_actions_enabled: true,
      hybrid_response_enabled: false,
      smalltalk_enabled: false,
      solution_articles_enabled: false,
      service_items_enabled: false
    }.with_indifferent_access
  end

  def va_intent_preferences
    {
      static_actions_enabled: true,
      hybrid_response_enabled: suggestions_enabled?,
      smalltalk_enabled: true,
      solution_articles_enabled: suggestions_enabled?,
      service_items_enabled: suggestions_enabled?
    }.with_indifferent_access
  end
end
