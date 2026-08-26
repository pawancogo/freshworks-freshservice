# frozen_string_literal: true

module AuditLog
  module Transformers
    class AssignmentPolicy < AuditLog::Transformers::Base
      include AuditLog::Transformers::EnhancedLevelAgreement
      include AuditLog::Transformers::UserFieldConditionsTransformer
      include AuditLog::Transformers::TpcrDefaultFieldValueTransformer

      attr_accessor :humanized_changes

      # Maps module types to their corresponding transformers
      MODULE_TRANSFORMERS = {
        'ticket': Ticket::AuditLog::Transformers::AssignmentPolicyTransformer
      }.freeze

      def initialize(entry, options = {})
        super(entry, options)
        @humanized_changes = []
      end

      def transform_description
        humanize_state_changes(@entry[:content][:changes])
      end

      private

      def t(key, options = {})
        assignment_policy_object.t(key, options)
      end

      def object_type(_content)
        assignment_policy_object.object_type
      end

      def assignment_policy
        @assignment_policy ||= @entry[:content][:properties] || {}
      end

      def module_type
        assignment_policy[:module_type]&.to_sym || :ticket
      end

      def assignment_policy_object
        @assignment_policy_object ||= MODULE_TRANSFORMERS[module_type].new
      end

      def humanize_state_changes(changes)
        case @action.to_sym
        when :create
          name_desc_changes(changes)
          get_changes(changes)
        when :update
          name_desc_changes(changes)
          update_changes(changes)
        when :destroy
          @humanized_changes << t('delete.deleted_assignment_policy', assignment_policy_name: @entry.dig(:content, :properties, :name))
        end
        @humanized_changes.compact
      end

      def update_changes(changes)
        if changes[:active].present? || changes[:position].present?
          handle_active_changes(changes) if changes[:active].present?
          handle_position_changes(changes) if changes[:position].present?
        else
          handle_other_changes(changes)
        end
      end

      def handle_active_changes(changes)
        status = changes[:active][1] ? 'enabled_assignment_policy' : 'disabled_assignment_policy'
        @humanized_changes << t("update.#{status}", assignment_policy_name: assignment_policy[:name])
      end

      def handle_position_changes(changes)
        return unless changes.dig(:position, 0) && changes.dig(:position, 1)
        @humanized_changes << get_value(:position, changes.dig(:position, 0), changes.dig(:position, 1))
      end

      def handle_other_changes(changes)
        relevant_keys = [:requester_field_conditions, :conditions, :assignment_config]
        @humanized_changes << t('update.title', name: assignment_policy[:name]) if relevant_keys.any? { |k| changes[k].present? }
        get_changes(changes)
      end

      def get_changes(changes)
        get_conditions_changes(changes) if changes.key?(:conditions)
        get_requester_field_conditions_changes(changes) if changes.key?(:requester_field_conditions)
        get_assignment_config_changes(changes) if changes.key?(:assignment_config)
      end

      def get_assignment_config_changes(changes)
        assignment_configs = changes[:assignment_config]
        return if assignment_configs.blank?

        # Handle availability and load_score configs
        process_basic_configs(assignment_configs)

        # Handle priority configs
        process_priority_configs(assignment_configs)
      end

      def process_basic_configs(configs)
        allowed_labels = [:availability, :load_score, :skill_score]

        configs.slice(*allowed_labels).each do |label, config|
          @humanized_changes << assignment_config_changes(config, label)
        end
      end

      def process_priority_configs(configs)
        priority_labels = AuditLog::Transformers::TransformerConstants::PRIORITY_CONFIGS
        priority_configs = configs.slice(*priority_labels).compact

        return if priority_configs.empty?

        sorted_priorities = calculate_priorities(priority_configs)
        idx = 0
        while idx < sorted_priorities.size
          label = sorted_priorities[idx][0]
          ordinal = get_ordinal(idx)
          @humanized_changes << t("assignment_config.priority", index: ordinal, label: get_config_name(label))
          idx += 1
        end
      end

      def assignment_config_changes(config, label)
        return agent_assignment_config_changes(config) if label == :availability
        other_assignment_config_change(config, label)
      end

      def other_assignment_config_change(config, label)
        old_val, new_val = config.map(&:to_i)
        return if old_val == new_val
        if old_val > 0 && new_val == 0
          t("assignment_config.disabled", label: get_config_name(label))
        elsif old_val == 0 && new_val > 0
          t("assignment_config.enabled", label: get_config_name(label))
        end
      end

      def agent_assignment_config_changes(config)
        old_config_value, new_config_value = config

        if old_config_value.nil?
          new_value = format_agent_value(new_config_value)
          t("assignment_config.set", new_config_value: new_value)
        else
          old_value = format_agent_value(old_config_value)
          new_value = format_agent_value(new_config_value)
          t("assignment_config.modified",
            old_config_value: old_value,
            new_config_value: new_value)
        end
      end

      def format_agent_value(value)
        (value == true) ? t("assignment_config.available_agents") : t("assignment_config.all_agents")
      end

      def get_config_name(label)
        key = AuditLog::Transformers::TransformerConstants::CONFIG_NAMES[label]&.downcase
        t("assignment_config.#{key}", default: label.to_s.humanize)
      end

      def calculate_priorities(configs)
        configs
          .select { |_, config| config[1].present? && config[1] != 0 }
          .sort_by { |_, config| -config[1].to_i }
      end

      def get_ordinal(index)
        AuditLog::Transformers::TransformerConstants::ORDINALS[index]
      end

      def get_conditions_changes(changes)
        return unless changes.key?(:conditions)
        @translated_keys = get_translation_keys
        state_change = changes[:conditions]
        process_match_type(state_change) if state_change.key?(:match_type)

        condition_changes_v2(state_change, :conditions)
      end

      def get_requester_field_conditions_changes(changes)
        return unless changes.key?(:requester_field_conditions)

        @translated_keys = get_requester_field_translation_keys
        state_change = changes[:requester_field_conditions]
        condition_changes_v2(state_change, :requester_field_conditions)
      end

      def process_match_type(state_change)
        @humanized_changes << match_type_changes(state_change.delete(:match_type))
      end

      def translated_label(key)
        return @translated_keys[key] if @translated_keys.key?(key)

        key_str = key.to_s
        custom_field = assignment_policy_object.get_custom_field(key_str)
        return custom_field.label if custom_field

        nested_field = assignment_policy_object.get_nested_field(key_str)
        return nested_field.label if nested_field

        key
      end
    end
  end
end
