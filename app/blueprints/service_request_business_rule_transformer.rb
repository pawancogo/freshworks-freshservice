# frozen_string_literal: true

class ServiceRequestBusinessRuleTransformer < InstanceManagementTransformer
  attr_accessor :item
  include ::InstanceManagement::BusinessRuleExportConcern

  def transform(result_hash, object, options = {})
    self.item = object.associated_item
    result_hash[:rule_data] = object.rule_data.deep_symbolize_keys!
    construct_dependency(item, object.item_id, :CatalogItemConfiguration)
    transform_actions(result_hash)
    transform_conditions(result_hash)
    return result_hash, dependency_hash
  end

  def field_type(_type = nil)
    :service_request
  end

  def fields_list
    item&.flat_fields || []
  end

  def field_module_type(field_type = :service_request)
    if [:current_user, :requester, :requested_for].include?(field_type.to_sym)
      :UserFieldConfiguration
    else
      :CatalogItemFormFieldConfiguration
    end
  end

  def field_choice_module_type
    'Catalog::ItemFormFieldChoiceConfiguration'.to_sym
  end

  def fields_based_on_type(field_type = :service_request)
    if [:current_user, :requester, :requested_for].include?(field_type.to_sym)
      Account.current.contact_form.contact_fields_from_cache
    else
      fields_list
    end
  end

  def choice_column(field, type)
    if field.multi_select_field?
      :id
    elsif field.dropdown?
      (type == :condition) ? :value : :id
    else
      :value
    end
  end

  def transform_action_names(action_data)
    values = action_data[:name]
    bundle_items, fields = values.partition { |str| str.start_with?('bundleitem_') }
    bundle_items = item_api_names(bundle_items)
    fields.map! { |val| field_api_name(val, field_type) }
    action_data[:name] = bundle_items + fields
    action_data
  end

  def item_api_names(bundle_items)
    return [] if bundle_items.blank?
    item_ids = bundle_items.map { |str| str.split('bundleitem_').last }.reject(&:nil?)
    api_names = []
    Account.current.catalog_items.where(id: item_ids, deleted: false).each do |b_item|
      api_names << construct_dependency(b_item)
    end
    api_names.map! { |val| "bundleitem_#{val}" }
  end

  def transform_nested_action_values(action_data)
    field_name = action_data[:name][0]
    field = fields_list.detect { |field| field.name.eql?(field_name) }
    return action_data if field.blank?
    choices = field.nested_field_choices([:id, :value, :api_name])
    action_data[:values] = transform_nested_options(action_data[:values], choices)
    action_data
  end

  def transform_nested_options(nested_choices, picklist_values, level = 1)
    return nested_choices if level > 3
    nested_choices.each do |nested_choice|
      picklist = picklist_values.detect { |choice| choice[:id].eql?(nested_choice[:display_id]) }
      next if picklist.blank?
      nested_choice[:display_id] = picklist[:api_name]
      nested_choice[:nested_options] = transform_nested_options(nested_choice[:nested_options], picklist[:nested_choices], level + 1) if nested_choice[:nested_options].present?
    end
    nested_choices
  end

  def transform_field_name(field_name, evaluate_on)
    if evaluate_on == 'requester' && field_name == :group_ids
      "#{evaluate_on}_#{field_name}".to_sym
    else
      field_name
    end
  end

  def dependencies_expected_keys
    %i(dependencies associated_item)
  end
end
