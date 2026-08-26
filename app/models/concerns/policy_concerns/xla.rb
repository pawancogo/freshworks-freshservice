# frozen_string_literal: true

module PolicyConcerns
  # Entity-side contract for XLA policy matching + scoring. An entity
  # (Ticket today; Change / Problem in the future) adopts the full XLA
  # lifecycle with just:
  #
  #   include PolicyConcerns::Xla
  #   handle_xla_operations(policy_config: MyEntity::XlaPolicyConfig)
  #   # Optional: gate matching + score persistence (e.g. feature flag):
  #   handle_xla_operations(policy_config: MyEntity::XlaPolicyConfig, if: -> { account&.itsm_ticket_xla_policy? })
  #
  # Public surface (the LIVE API / service layer relies on this contract):
  #   * xla_detail                    -- the persisted scoring row
  #   * cached_xla_policy_details     -- memoized rendered policy hash
  #   * xla_policy_config             -- defined by PolicyConcerns::Base
  #   * compute_xla_score             -- pure business method: computes
  #                                      the score hash, never persists.
  #                                      Safe to call from controllers,
  #                                      services, jobs, specs.
  #
  # Internal surface:
  #   * update_xla_score (private)    -- thin after_commit wrapper around
  #                                      compute_xla_score that persists
  #                                      the result. ONLY fires from the
  #                                      lifecycle callback; never call
  #                                      directly from a controller /
  #                                      service (it's a Rails
  #                                      anti-pattern to invoke a
  #                                      callback-registered method
  #                                      outside its lifecycle event).
  module Xla
    extend ActiveSupport::Concern
    include PolicyConcerns::Base
    include ::XlaConstants

    included do
      has_one :xla_detail, as: :xla_entity, dependent: :destroy
      accepts_nested_attributes_for :xla_detail

      delegate :xla_score, :xla_recal_due_by, :xla_policy_id,
               :reliability_score, :effort_score, :quality_score,
               :xla_score_level, :reliability_score_level, :quality_score_level, :effort_score_level,
               to: :xla_detail, allow_nil: true

      before_validation :reset_xla_policy_cache
    end

    module ClassMethods
      # Optional +callback_options+ (e.g. +if:+, +unless:+) are applied to both
      # the before_create/before_update policy-matching callbacks and the
      # after_commit score persistence callback.
      def handle_xla_operations(policy_config:, **callback_options)
        register_policy_callbacks(policy_config, **callback_options)
        after_commit :update_xla_score, { on: %i[create update] }.merge(callback_options)
      end
    end

    # Memoized per-entity cache of the rendered policy-details hash for
    # whatever xla_policy_id is currently bound to this entity's xla_detail.
    def cached_xla_policy_details
      policy_id = xla_detail&.xla_policy_id
      return {} if policy_id.blank?

      @cached_xla_policy_details ||= {}
      @cached_xla_policy_details[policy_id] ||= fetch_xla_policy_details(policy_id)
    end

    # Public business method. Pure read-only compute: returns the score
    # hash produced by XlaScoreComputationService, or nil when eligibility
    # gates reject compute (no bound policy, inactive/deleted policy,
    # entity in a non-scorable state).
    #
    # NEVER writes to the DB. Persistence is done exclusively by the
    # after_commit wrapper (`save_xla_score`).
    #
    # Called by:
    #   * save_xla_score (internal)                          -- after_commit
    #   * Policy::Xla::LiveScoreService (live GET API)       -- in-transit
    #   * Future: background jobs / bulk recompute tools     -- opt-in
    def compute_xla_score
      return nil unless xla_policy_config.should_compute_score?(self)

      policy_details = cached_xla_policy_details
      return nil if invalid_policy?(policy_details)

      builder        = xla_policy_config.entity_metrics_builder.new(self)
      entity_metrics = builder.call
      # Optional builder-side hook: maps `field_type` -> {value:, unit:,
      # threshold_basis:} so the live score API can render SLA-derived
      # metrics in seconds instead of the percentage used for scoring.
      # Builders that don't implement it (Change/Problem in the future)
      # simply opt out, and the protips path falls back to the raw scoring
      # value.
      protips_display_overrides = builder.respond_to?(:protips_display_overrides) ? builder.protips_display_overrides : {}

      Rails.logger.info "Entity: #{self.class.name}, id: #{id}, a: #{account_id} - xla score computation metrics #{entity_metrics}"

      ::XlaScore::XlaScoreComputationService.new(
        entity_metrics_hash: entity_metrics,
        action_data:         policy_details[:action_data],
        protips_display_overrides:   protips_display_overrides
      ).call
    rescue StandardError => e
      Rails.logger.error("[XLA] compute_xla_score failed for #{self.class.name}##{id}: #{e.message}")
      nil
    end

    private

    # Hook called by PolicyConcerns::Base after matching.
    # Base dynamically calls on_<policy_type>_matched -- for XLA that is
    # on_xla_policy_matched.
    def on_xla_policy_matched(matched_policy)
      return if invalid_matched_policy?(matched_policy)

      ensure_xla_detail
      xla_detail.xla_policy_id = matched_policy&.id
    end

    # after_commit wrapper. Private + lifecycle-only by intent -- do NOT
    # invoke from controllers / services; use `compute_xla_score` for
    # the pure business method and let the callback own persistence.
    def update_xla_score
      score_result = compute_xla_score
      persist_xla_scores(score_result) if score_result.present?
      trigger_xla_escalation
    end

    def fetch_xla_policy_details(policy_id)
      ::Policy::Public::PolicyFetcherService.new(
        policy_id: policy_id,
        module_type: xla_policy_config.module_type,
        policy_type: xla_policy_config.policy_type
      ).call
    end

    def reset_xla_policy_cache
      @cached_xla_policy_details = nil
    end

    def ensure_xla_detail
      self.xla_detail ||= build_xla_detail
    end

    def persist_xla_scores(score_result)
      xla_detail.update_columns(score_result.slice(*XLA_SCORE_UPDATE_ALLOWED_KEYS))
    end

    # A policy is valid for compute only when it exists, carries
    # action_data, and is currently active. Inactive or deleted policies
    # cause both paths to fall through:
    #   * save path  -> keeps the last persisted snapshot untouched.
    #   * live path  -> renders the persisted snapshot (stale-read).
    def invalid_policy?(policy_details)
      return true if policy_details.blank?
      return true if policy_details[:action_data].blank?

      !policy_details[:active]
    end

    # During ticket create, if no policy matched - not create xla_detail
    # During ticket update, if matched_policy is blank && previously no xla_details mapped in the ticket.
    def invalid_matched_policy?(matched_policy)
      return true if (new_record? && matched_policy.blank?) || (matched_policy.blank? && xla_detail.blank?)
    end

    def trigger_xla_escalation
      ::Escalation::Trigger.send_to_sidekiq!({
        entity_id: id,
        module_type: xla_policy_config.module_type,
        policy_type: xla_policy_config.policy_type
      })
    end
  end
end
