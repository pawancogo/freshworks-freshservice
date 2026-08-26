# frozen_string_literal: true

class Helpdesk::SlaPolicy
  module CentralV2Methods
    extend ActiveSupport::Concern

    included do
      include ::Helpdesk::BaseLevelPolicy::CentralMethods
      include ::Helpdesk::SlaPolicy::AuditHelper
    end

    def build_conditions(source_hash, target_hash)
      changed_conditions = {}
      category_hash = build_category(source_hash[:category] || {}, target_hash[:category] || {}) if source_hash[:category] || target_hash[:category]
      changed_conditions[:category] = category_hash if category_hash.present?
      ticket_type_hash = build_ticket_type(source_hash, target_hash) if source_hash[:ticket_type] || target_hash[:ticket_type]
      changed_conditions[:ticket_type] = ticket_type_hash if ticket_type_hash.present?
      changed_conditions.merge!(build_condition_names(source_hash, target_hash))
      changed_conditions
    end

    def build_condition_names(source_hash, target_hash)
      condition_names = {}
      [:department_id, :group_id, :source].each do |condition|
        old_condition_ids = source_hash[condition]
        new_condition_ids = target_hash[condition]
        if (old_condition_ids || []).sort != (new_condition_ids || []).sort
          condition_names[condition] = [old_condition_ids, new_condition_ids]
          case condition
          when :department_id
            condition_names[:department_names] = construct_condition_names(old_condition_ids, new_condition_ids, 'departments')
          when :source
            condition_names[:source_names] = build_source_names(old_condition_ids, new_condition_ids)
          when :group_id
            condition_names[:group_names] = construct_condition_names(old_condition_ids, new_condition_ids, 'groups')
          end
        end
      end
      condition_names
    end

    def build_source_names(old_source_ids, new_source_ids)
      old_source_names = []
      old_source_ids.each { |source_item| old_source_names << I18n.t(TicketConstants::SOURCE_NAMES_BY_KEY[source_item]) } if old_source_ids.present?
      new_source_names = []
      new_source_ids.each { |target_item| new_source_names << I18n.t(TicketConstants::SOURCE_NAMES_BY_KEY[target_item]) } if new_source_ids.present?
      [old_source_names.present? ? old_source_names : nil, new_source_names.present? ? new_source_names : nil]
    end

    def build_ticket_type(source_hash, target_hash)
      ticket_type_changes = {}
      ticket_type_changes[:ticket_type] = [source_hash[:ticket_type], target_hash[:ticket_type]] if source_hash[:ticket_type] != target_hash[:ticket_type]
      source_catalog_items = source_hash.dig(:requested_parent_catalog_item, :ids)
      target_catalog_items = target_hash.dig(:requested_parent_catalog_item, :ids)
      source_catalog_category = source_hash[:requested_parent_catalog_category]
      target_catalog_category = target_hash[:requested_parent_catalog_category]
      ticket_type_changes.merge!(build_ticket_sub_condition('service_item', source_catalog_items, target_catalog_items, 'catalog_items')) if source_catalog_items != target_catalog_items
      ticket_type_changes.merge!(build_ticket_sub_condition('service_category', source_catalog_category, target_catalog_category, 'catalog_categories')) if source_catalog_category != target_catalog_category
      ticket_type_changes
    end

    def build_ticket_sub_condition(key, source_catalog_ids, target_catalog_ids, table_name)
      ticket_sub_condition = {}
      ticket_sub_condition["#{key}_ids".to_sym] = [source_catalog_ids, target_catalog_ids]
      ticket_sub_condition["#{key}".to_sym] = construct_condition_names(source_catalog_ids, target_catalog_ids, table_name)
      ticket_sub_condition
    end

    def build_category(source_category, target_category)
      changed_categories = {}
      changed_categories[:category] = [source_category[:value], target_category[:value]] if source_category[:value] != target_category[:value]
      Itil::NestedField::CATEGORY_LEVELS.each do |nested_category_type|
        old_nested_category = get_nested_category(nested_category_type, source_category)
        new_nested_category = get_nested_category(nested_category_type, target_category)
        changed_categories[nested_category_type] = [old_nested_category.present? ? old_nested_category : nil, new_nested_category.present? ? new_nested_category : nil] if (old_nested_category.present? || new_nested_category.present?) && (old_nested_category != new_nested_category)
      end
      changed_categories
    end

    def get_nested_category(nested_category_type, category)
      category[:nested_rules].detect { |nested_field| nested_field[:name].to_sym.eql?(nested_category_type) }[:value] if category[:nested_rules]
    end
  end
end
