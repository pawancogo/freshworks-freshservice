# frozen_string_literal: true
module AuditLog
  module Transformers
    class Location < AuditLog::Transformers::ModuleTransformer
      CREATE_PROPERTIES_HASH = %w[parent_id contact_name email phone].freeze
      UPDATE_IGNORE_KEY = %w[ancestry_depth].freeze

      def humanize_create(humanized_changes)
        super
        process_configs_for_create(humanized_changes)
      end

      def humanize_update(humanized_changes, changes)
        (changes || {}).map do |attribute, state_change|
          next unless should_process?(attribute.to_s, state_change)
          case attribute
          when :name
            process_name_change(humanized_changes, changes[:name][1])
          when :ancestry
            process_ancestry_change(humanized_changes, changes[:ancestry][1])
          else
            previous_val = get_value_or_default(state_change[0])
            new_val = get_value_or_default(state_change[1])
            attribute_name = module_level_translation(attribute.to_s)
            humanized_changes << Array.wrap( t('update', {field: attribute_name, previous_val: previous_val, new_val: new_val }))
          end
        end
        humanized_changes.unshift( Array.wrap(t('updation', { module_name: @module_name, name: @name })) ) if humanized_changes.length > 1
      end

      private

      def process_configs_for_create(humanized_changes)
        CREATE_PROPERTIES_HASH.each do |attribute_name|
          if attribute_name == 'parent_id'
            attribute_val = parent_location(@properties[attribute_name.to_sym])
          else
            attribute_val = @properties[attribute_name.to_sym]
          end
          next if attribute_val.nil?
          if attribute_name == 'parent_id'
            humanized_changes << Array.wrap(t('set_attribute', {attribute_name: I18n.t('audit_log.jolt_common.label.cmdb_location.parent_location'), attribute_val: attribute_val}))
          else
            humanized_changes << Array.wrap(t('set_attribute', {attribute_name: I18n.t('audit_log.jolt_common.label.cmdb_location.' + attribute_name), attribute_val: get_value_or_default(attribute_val)}))
          end
        end
      end

      def parent_location(location_id)
        ::Account.current.cmdb_locations.find_by(id: location_id)&.name
      end

      def should_process?(attribute, state_change)
        return false unless super
        return false if UPDATE_IGNORE_KEY.include?(attribute.downcase)
        true
      end

      def process_ancestry_change(humanized_changes, state_change)
        previous_ancestry = state_change[0]
        new_ancestry = state_change[1]
        previous_parent_location = get_value_or_default(parent_location(previous_ancestry&.split("/")&.last))
        new_parent_location = get_value_or_default(parent_location(new_ancestry&.split("/")&.last))
        humanized_changes << Array.wrap(t('update', { field: I18n.t('audit_log.jolt_common.label.cmdb_location.parent_location'), previous_val: previous_parent_location, new_val: new_parent_location }))
      end

      def process_name_change(humanized_changes, state_change)
        old_name = get_value_or_default(state_change[0])
        new_name = get_value_or_default(state_change[1])
        humanized_changes << Array.wrap(t('update', { field: I18n.t('audit_log.jolt_common.label.name'), previous_val: old_name, new_val: new_name }))
      end
    end
  end
end
