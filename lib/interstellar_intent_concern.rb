# frozen_string_literal: true

module InterstellarIntentConcern
  extend ActiveSupport::Concern

  def send_high_intent_activity_data
    SidekiqWorker.enqueue(Interstellar::SubscriptionEventsWorker, { event: :high_intent_activity })
    BaseRedis.set_key_and_expiry(redis_intent_key, true, Subscription.no_of_trial_days * 86400)
  end

  def intent_assignment_required?
    Rails.env.production? && Account.current.subscription_from_cache.trial? && !intent_sent_to_interstellar?
  end

  def intent_sent_to_interstellar?
    BaseRedis.get_key(redis_intent_key)
  end

  def redis_intent_key
    Redis::RedisKeys::INTENT_SENT_TO_INTERSTELLAR % { account_id: Account.current.id }
  end
end
