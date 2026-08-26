class Subscriber < BaseWorker

  sidekiq_options queue: :subscriber

  def perform args
    newrelic_block_with_ensure(args, -> { Thread.current[:observer_doer_id] = nil }) do
      account = Account.current
      evaluate_on = account.send(args[:association].pluralize.to_sym).find args[:event_id]
      current_events = args[:current_events].symbolize_keys
      account.api_webhooks_rules_from_cache.each do |vr|
        is_a_match = vr.event_matches? current_events, evaluate_on
        vr.pass_through evaluate_on, nil, nil if is_a_match
      end
    end
  end
end
