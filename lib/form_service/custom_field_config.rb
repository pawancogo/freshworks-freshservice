# frozen_string_literal: true
module FormService::CustomFieldConfig
  extend ActiveSupport::Concern

  MODULE_CONFIG = YAML.load_file("#{Rails.root}/config/formserv_cf_configs.yml").deep_symbolize_keys!

  CUSTOM_FIELD_COL_CONFIG = [
    :custom_db_columns,
    :custom_blob_db_columns,
    :custom_fields_supported,
    :fs_custom_legacy_field_types,
    :fs_custom_legacy_fields_by_key
  ].freeze

  module ClassMethods
    def formserv_configs(args = {})
      return unless args[:form]
      klass = name.constantize
      FormService::CustomFieldConfig.set_cf_constants(klass, args[:form])
    end
  end

  def set_cf_constants(klass, form_name)
    raise "Please add form and it's configs in formserv_cf_configs.yml to setup required form constants for #{klass.to_s}" unless MODULE_CONFIG[form_name].present?
    CUSTOM_FIELD_COL_CONFIG.each do |field_config|
      config = send(field_config, form_name)
      klass.const_set(field_config.upcase, config) if config.present?
    end
  end

  private

  def fetch_legacy_fields_configs(form_name, key)
    def_columns = MODULE_CONFIG[:cf_defaults][key]
    module_columns = (MODULE_CONFIG[form_name][key] || [])
    return {} unless module_columns.present?
    module_columns = module_columns.flatten
    def_columns.select { |col_key, _value| module_columns.include?(col_key) }
  end

  def fs_custom_legacy_field_types(form_name)
    fetch_legacy_fields_configs(form_name, :fs_custom_legacy_field_types).values
  end

  def fs_custom_legacy_fields_by_key(form_name)
    fs_custom_legacy_field_types(form_name).each_with_object({}) { | i, result | result[i[2]] = i[0] }
  end

  [:custom_db_columns, :custom_blob_db_columns].each do |method_name|
    define_method method_name do |form_name|
      MODULE_CONFIG[form_name][method_name]
    end
  end

  [:custom_fields_supported].each do |method_name|
    define_method method_name do |form_name|
      configs = MODULE_CONFIG[form_name][method_name] || []
      return unless configs.present?
      configs.flatten
    end
  end
  extend self
end
