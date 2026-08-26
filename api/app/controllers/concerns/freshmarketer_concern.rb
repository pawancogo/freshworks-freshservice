# frozen_string_literal: true
module FreshmarketerConcern
  extend ActiveSupport::Concern

  FM_EVENT_MAPPINGS = { ticket: 1, solution_article: 2, asset: 3, change: 4, workflow: 5, analytics: 6 }.with_indifferent_access.freeze
  CONTROLLER_EVENT_MAPPING = {'itil/analytic_reports': 'analytics', 'cmdb/items': 'asset', "change/changes": 'change', "solution/articles_v2": 'solution_article', "ticket/tickets": 'ticket'}.with_indifferent_access.freeze

  included do
    after_action :push_custom_event, only: [:create], if: -> { validate_custom_event }
  end

  def push_custom_event
    SidekiqWorker.enqueue(Interstellar::CustomEventsWorker, {pql_event_name => true})
    set_fm_redis_key(mask_custom_event)
  end

  private

  def validate_custom_event
    Rails.env.production? && pql_event_name.present? && current_account.subscription_from_cache.trial? && (get_fm_redis_value & custom_event_evaluation).zero?
  end

  def custom_event_evaluation
    2**FM_EVENT_MAPPINGS[pql_event_name]
  end

  def mask_custom_event
    get_fm_redis_value | custom_event_evaluation
  end

  def set_fm_redis_key(redis_key_value)
    BaseRedis.set_key_and_expiry(fm_redis_key, redis_key_value, Subscription.no_of_trial_days * 86400)
  end

  def get_fm_redis_value
    @fm_event_data ||= BaseRedis.get_key(fm_redis_key).to_i
  end

  def fm_redis_key
    Redis::RedisKeys::COMPLETED_FM_EVENTS % { account_id: current_account.id }
  end

  def pql_event_name
    CONTROLLER_EVENT_MAPPING[params['controller']]
  end
end
