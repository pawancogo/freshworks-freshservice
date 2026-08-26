# frozen_string_literal: true
class ServiceBot::IntentFactory
  def self.build(intent_type, intent_params, user_query = '')
    intent = (
    case intent_type
    when :static_actions
      ServiceBot::Intents::StaticActionsIntent
    when :interaction
      ServiceBot::Intents::InteractiveActionIntent
    when :notification
      ServiceBot::Intents::NotificationsIntent
    end
    )
    intent.new(intent_params.merge!({query: user_query}))
  end
end
