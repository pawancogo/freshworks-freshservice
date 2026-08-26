# frozen_string_literal: true

module Policy
  # Template Method base for entity-specific policy config modules.
  #
  # Each entity (Ticket, Change, Problem, etc.) defines its own config module
  # that `extend`s this base and overrides entity-specific hooks via `class << self`.
  #
  # This base covers the **policy matching** contract — what's needed to decide
  # _when_ to evaluate and _how_ to build the entity hash for
  # Va::HashBasedNestedConditionEvaluator.
  #
  # Policy-type-specific hooks (e.g., entity_metrics_builder for XLA score
  # computation) are defined directly in the entity config, not here.
  #
  # Usage:
  #   module Ticket
  #     module XlaPolicyConfig
  #       extend Policy::BasePolicyConfig
  #
  #       class << self
  #         def module_type             = :ticket
  #         def policy_type             = :xla_policy
  #         def blueprint               = ::Ticket::TicketBlueprint
  #         def blueprint_view          = :xla_condition_match
  #         def custom_fields_hash(entity) = entity.custom_field_via_mapping || {}
  #       end
  #     end
  #   end
  module BasePolicyConfig
    # --- Shared logic with entity-specific hooks ---
    def should_evaluate?(entity)
      return true if entity.new_record? || condition_fields_changed?(entity)
    end

    # override in entity specific config if anything needs to check on field change.
    def condition_fields_changed?(_entity)
      true
    end

    # Builds a flat hash for Va::HashBasedNestedConditionEvaluator policy matching.
    # Merges blueprint-rendered standard fields with entity-specific custom fields.
    def build_entity_hash(entity)
      blueprint.render_as_hash(entity, view: blueprint_view)
               .merge(custom_fields_hash(entity))
    end

    # Override in entity config to return true only when the policy-type-specific
    # scoring/evaluation should be executed. Default is always true.
    def should_compute_score?(_entity)
      true
    end

    # Override in entity config to provide custom field values for policy matching.
    # Should return a flat hash (e.g., { "field_name_12345" => value }).
    def custom_fields_hash(_entity)
      {}
    end

    # -- Template methods: override in entity-specific configs --

    def module_type
      raise NotImplementedError, "#{name} must implement module_type"
    end

    def policy_type
      raise NotImplementedError, "#{name} must implement policy_type"
    end

    def blueprint
      raise NotImplementedError, "#{name} must implement blueprint"
    end

    def blueprint_view
      raise NotImplementedError, "#{name} must implement blueprint_view"
    end

    def entity_metrics_builder
      raise NotImplementedError, "#{name} must implement entity_metrics_builder"
    end
  end
end
