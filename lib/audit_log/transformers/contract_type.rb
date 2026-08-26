# frozen_string_literal: true
module AuditLog
  module Transformers
    class ContractType < AuditLog::Transformers::ModuleTransformer
      UPDATE_IGNORE_KEY = %w(approval_required description)
      attr_accessor :single_update_field

      def humanize_create(humanized_changes)
        super
        humanized_changes << Array.wrap(I18n.t('audit_log.jolt_common.label.set_large_fields', attribute_name:  I18n.t('audit_log.jolt_common.label.description'))) if @properties[:description].present?
        humanized_changes << ["<strong>#{I18n.t('audit_log.jolt_common.label.cmdb_contracttype.approval_required')}</strong>"] if @properties[:approval_required]
      end

      def humanize_update(humanized_changes, changes)
        return humanize_single_update(humanized_changes, changes) if single_line_update?(changes)
        super
        add_description_update(humanized_changes) if changes[:description].present?
        add_approval_change(humanized_changes, changes[:approval_required]) if changes[:approval_required].present?
      end

      private

      def audit_object_id
        @entry.dig(:content, :properties, :contract_type_id)
      end

      def should_process?(attribute, state_change)
        return false unless super
        return false if UPDATE_IGNORE_KEY.include?(attribute.downcase)
        true
      end

      def single_line_update?(changes)
        changed_keys = (changes.keys.map(&:to_s) - TransformerConstants::CHANGE_IGNORE_KEYS.to_a)
        return false if changed_keys.size > 1
        @single_update_field = changed_keys.first.to_sym
        true
      end

      def humanize_single_update(humanized_changes, changes)
        if changes[:approval_required].present?
          add_approval_change(humanized_changes, changes[:approval_required])
        elsif changes[:description].present?
          add_description_update(humanized_changes)
        else
          add_single_line_update(humanized_changes, changes)
        end
      end

      def add_single_line_update(humanized_changes, changes)
        previous_val = changes[@single_update_field][0]
        new_val = changes[@single_update_field][1]
        humanized_changes << Array.wrap( t('update', { field: @single_update_field.to_s, previous_val: previous_val, new_val: new_val }))
      end

      def add_description_update(humanized_changes)
        humanized_changes << Array.wrap(I18n.t('audit_log.jolt_common.label.modify_large_fields', attribute_name: I18n.t('audit_log.jolt_common.label.description')))
      end

      def add_approval_change(humanized_changes, approval_changes)
        new_approval_val = approval_changes[1].presence
        transform_txt = new_approval_val ? I18n.t('audit_log.jolt_common.label.cmdb_contracttype.approval_required') : I18n.t('audit_log.jolt_common.label.cmdb_contracttype.approval_not_required')
        humanized_changes << ["<strong>#{transform_txt}</strong>"]
      end
    end
  end
end
