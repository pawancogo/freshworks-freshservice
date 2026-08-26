# frozen_string_literal: true
module AuditLog
  module Transformers
    class RelationshipType < AuditLog::Transformers::ModuleTransformer
      LABELS = %w(downstream_relation upstream_relation)
      IMPACT_DIRECTION = %w(downstream_impact upstream_impact)

      def humanize_create(humanized_changes)
        @name = @properties[:upstream_relation]
        super
        LABELS.each { |label| humanized_changes << Array.wrap(t('set_attribute', { attribute_name: I18n.t("audit_log.jolt_common.label.cmdb_relationshiptype.#{label}"), attribute_val: get_value_or_default(@properties[label.to_sym]) })) }
        humanized_changes << Array.wrap(I18n.t('audit_log.jolt_common.label.set_large_fields', attribute_name:  I18n.t('audit_log.jolt_common.label.description'))) if @properties[:description].present?
        IMPACT_DIRECTION.each { |impact| humanized_changes << Array.wrap(I18n.t('audit_log.jolt_common.label.set_large_fields', attribute_name: I18n.t("audit_log.jolt_common.label.cmdb_relationshiptype.#{impact}"))) if @properties[impact.to_sym] }
      end

      def humanize_update(humanized_changes, changes)
        return [] if changes.blank?
        label_update(humanized_changes, changes)
        description_update(humanized_changes) if changes[:description].present?
        impact_direction_update(humanized_changes, changes[:additional_info]) if changes[:additional_info].present?
        humanized_changes.unshift(Array.wrap(t('updation', { module_name: @module_name, name: @properties[:upstream_relation] }))) if humanized_changes.size > 1
      end

      def humanize_destroy(humanized_changes)
        @name = @properties[:upstream_relation]
        super
      end

      private

      def object_name(properties)
        @entry.dig(:content, :properties, :upstream_relation)
      end

      def label_update(humanized_changes, changes)
        %i(backward_relationship forward_relationship).each do |relation|
          next unless changes.key?(relation)
          label = (relation == :backward_relationship) ? 'upstream_relation' : 'downstream_relation'
          humanized_changes << Array.wrap( t('update', {field: I18n.t("audit_log.jolt_common.label.cmdb_relationshiptype.#{label}"), previous_val: get_value_or_default(changes[relation][0]), new_val: get_value_or_default(changes[relation][1]) }))
        end
      end

      def description_update(humanized_changes)
        humanized_changes << Array.wrap(I18n.t('audit_log.jolt_common.label.modify_large_fields', attribute_name: I18n.t('audit_log.jolt_common.label.description')))
      end

      def impact_direction_update(humanized_changes, additional_info_changes)
        impact_changes = additional_info_changes.map { |val| YAML.safe_load(val) rescue {} }
        IMPACT_DIRECTION.each do |impact_dir|
          next unless impact_changes.last.key?(impact_dir)
          translate_key = impact_changes.last[impact_dir] ? 'audit_log.jolt_common.label.set_large_fields' : 'audit_log.jolt_common.label.cmdb_relationshiptype.remove_impact'
          humanized_changes << Array.wrap(I18n.t(translate_key, attribute_name: I18n.t("audit_log.jolt_common.label.cmdb_relationshiptype.#{impact_dir}")))
        end
      end
    end
  end
end
