# frozen_string_literal: true

class AssetEventWorkflowTransformer < InstanceManagementTransformer
  include ::InstanceManagement::WorkflowExportConcern

  attr_accessor :ci_type

  def transform(result_hash, object, options = {})
    transform_additional_config(result_hash)
    super
  end

  private

  def transform_additional_config(result_hash)
    additional_attributes = YAML.safe_send(:load, result_hash[:additional_config])
    if additional_attributes.key?(:asset_type_id) && additional_attributes[:asset_type_id] != Admin::WorkflowsHelper::ALL_ASSETS_ID
      self.ci_type = Account.current.ci_types.find(additional_attributes[:asset_type_id])
      additional_attributes[:asset_type_id] = transform_value_to_api_name(additional_attributes[:asset_type_id], :ci_type_id, entity_field)
    end
    result_hash[:additional_config] = additional_attributes.to_yaml
  end

  def module_name
    :configitem
  end

  def module_fields_list
    return [] unless ci_type

    fields = []
    Account.current.ci_type_fields.includes(:nested_fields).where(ci_type_id: ci_type.path_ids).each do |field|
      fields.concat(field.nested_fields)
      fields << field
    end

    fields
  end

  def transform_event_field_name(field_name, transform_name)
    model = fields_list.detect { |field| field_column_name(field).eql?(field_name) }
    model.blank? && (return ::InstanceManagement::Utils.apply_not_transformed_mark(field_name))
    transform_name || model.field_type == 'custom_dropdown' || (return ::InstanceManagement::Utils.apply_not_transformed_mark(field_name))
    construct_dependency(model)
  end

  def field_module_type
    :AssetTypeFieldConfiguration
  end

  def field_column_name(field)
    field.name
  end

  def transform_source_value(field_value)
    source_value = Account.current.cmdb_config_item_sources.detect { |source| source.id.to_s.eql?(field_value.to_s) }
    source_value&.value
  end

  def transform_field_value(field_value, field_name)
    Rails.logger.info " transform_field_value  #{field_value} #{field_name}"
    field = fields_list.detect { |f| f.api_name == field_name.to_s }
    return field_value unless field.respond_to?(:field_type) && field.field_type.in?(%w[default_product default_vendor])

    if field.field_type == 'default_product'
      model, config_type = [Account.current.itil_products.find_by(id: field_value), :ProductConfiguration]
    else
      model, config_type = [Account.current.itil_vendors.find_by(id: field_value), :VendorConfiguration]
    end

    construct_dependency(model, field_value, config_type)
  end

  def entity_field_value_for_event(e_data, custom_nested_field)
    custom_nested_field || fields_list.detect { |field| field_column_name(field).eql?(e_data[:name]) }.present?
  end

  def transform_value_for_asset(field_value, type)
    return field_value if field_value.in?(GROUP_DEFAULT_VALUE) || field_value.blank?
    class_name = Va::Constants::WF_LOOKUP_CLASS_MAPPER[type].to_s
    model_class = ActiveRecord::Base.const_get(class_name.to_s)
    model = model_class.find_by(id: field_value)
    construct_dependency(model, field_value, model_class.new.safe_send(:configuration_name))
  end
end
