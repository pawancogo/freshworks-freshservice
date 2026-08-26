# frozen_string_literal: true

module PolicyConcerns
  # Dynamic base for policy-type concerns (XLA, OLA, SLA, etc.).
  #
  # Calling `register_policy_callbacks(config)` automatically:
  #   - Defines <policy_type>_config instance reader (e.g. xla_policy_config)
  #   - Defines assign_<policy_type> instance method with matching logic
  #   - Registers it via set_callback on the specified lifecycle events
  #
  # After matching, calls on_<policy_type>_matched(matched_policy) hook
  # if defined by the including concern. Optional.
  #
  # Config is captured in define_method closures -- no class instance
  # variables or class_attributes needed, so multiple policy concerns
  # coexist safely.
  #
  # Failure mode:
  #   Policy matching is an ENRICHMENT step, not a correctness-critical one.
  #   Any exception raised during evaluation (condition diffing, blueprint
  #   rendering, matcher service, post-match hook) is caught, logged, and
  #   swallowed so that entity persistence is never aborted by a policy bug.
  #   Callers that need strict behavior should validate their own inputs
  #   before triggering the save.
  #
  # Usage:
  #   register_policy_callbacks(config)
  #   register_policy_callbacks(config, callbacks: [[:commit, :after, on: %i[create update]]])
  module Base
    extend ActiveSupport::Concern

    module ClassMethods
      def register_policy_callbacks(policy_config, callbacks: [[:create, :before], [:update, :before]], **callback_options)
        policy_key    = policy_config.policy_type.to_s
        assign_method = :"assign_#{policy_key}"
        config_reader = :"#{policy_key}_config"
        hook_method   = :"on_#{policy_key}_matched"

        raise ArgumentError, "Policy type '#{policy_key}' already registered on #{name}" if method_defined?(assign_method) || private_method_defined?(assign_method)

        # Public reader so that public services (e.g. the live XLA score
        # service) can resolve the entity's policy config without reaching
        # into private internals.
        define_method(config_reader) { policy_config }

        define_method(assign_method) do
          run_policy_evaluation(policy_config, hook_method)
        end
        private assign_method

        callbacks.each do |event, timing, **opts|
          set_callback(event, timing, assign_method, **callback_options, **opts)
        end
      end
    end

    private

    # Orchestrates a single policy-matching pass for one lifecycle callback.
    #
    # Order of operations:
    #   1. config.should_evaluate?(self)         -- eligibility gate owned
    #      by the CONFIG, so per-policy-type logic (e.g. XLA's stale-binding
    #      re-match) stays scoped to that policy type and doesn't leak
    #      across other policy concerns on the same entity.
    #   2. find_matching_policy(config)          -- build entity hash +
    #      run the matcher.
    #   3. on_<policy_type>_matched(matched)     -- entity concern hook
    #      (e.g. persist xla_detail.xla_policy_id). Optional.
    #
    # Any StandardError raised anywhere in 1-3 is logged with a [Policy] tag
    # and swallowed.
    def run_policy_evaluation(config, hook_method)
      return unless config.should_evaluate?(self)

      matched_policy = find_matching_policy(config)
      send(hook_method, matched_policy) if respond_to?(hook_method, true)
    rescue StandardError => e
      Rails.logger.error(
        "[Policy] #{config.policy_type} evaluation failed for " \
        "#{self.class.name}##{try(:id) || 'new'} (a: #{try(:account_id)}): " \
        "#{e.class}: #{e.message}"
      )
      nil
    end

    def find_matching_policy(config)
      entity_hash = config.build_entity_hash(self)
      return nil if entity_hash.blank?

      ::Policy::Policies::PolicyMatcherService.new(
        entity_hash: entity_hash,
        workspace: workspace,
        module_type: config.module_type,
        policy_type: config.policy_type
      ).find_matching_policy
    end
  end
end
