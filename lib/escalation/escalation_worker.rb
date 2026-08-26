# frozen_string_literal: true

module Escalation
  class EscalationWorker < BaseWorker
    # Dedicated queue (see +config/sidekiq_classification.yml+ and +config/sidekiq_client.yml+).
    sidekiq_options queue: :escalation, retry: 1

    # Job args use symbol keys (+module_type+, +policy_type+, +entity_id+, …) from {Escalation::Trigger} / policy enqueue.
    def perform(args)
      module_type = args[:module_type]
      policy_type = args[:policy_type]
      klass = EscalationTriggerResolver.resolve(module_type, policy_type)
      if klass.blank?
        Rails.logger.warn("[Escalation] unknown or incomplete job args module_type=#{module_type.inspect} policy_type=#{policy_type.inspect}")
        return
      end

      processing_key = Trigger.acquire_processing_key!(args)
      return if processing_key.blank?

      begin
        klass.new(entity_id: args[:entity_id]).call
      rescue StandardError => e
        Rails.logger.error(
          "[Escalation] EscalationWorker#perform failed module_type=#{module_type.inspect} policy_type=#{policy_type.inspect} " \
          "entity_id=#{args[:entity_id].inspect} error_class=#{e.class} error_message=#{e.message}"
        )
      ensure
        BaseRedis.remove_key(processing_key)
      end
    end
  end
end
