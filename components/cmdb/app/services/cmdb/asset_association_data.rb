# frozen_string_literal: true
module Cmdb
  class AssetAssociationData < ApplicationService
    include DateTimeFormatter
    include CurrencyMethods
    include Cmdb::CmdbHelper

    # table refers to account's association
    FIELD_TYPE_TO_REFERENCED_TABLE_MAPPING = {
      'default_vendor' => {table: 'itil_vendors'},
      'default_product' => {table: 'itil_products'},
      'default_asset_state' => {table: 'ci_asset_states', column: :state_id},
      'default_domain' => {table: 'domains'},
      'default_aws_account' => {table: 'cloud_services', scope: {service_type: Integrations::CloudService::SERVICE_TYPE[:aws]}},
      'default_installed_machine' => {table: 'config_items'}
    }

    ASSET_DEFAULT_FIELDS_INFO_BY_NAME = {
      'ci_type_name' => {association: 'ci_type'},
      'location_name' => {association: 'location'},
      'department_name' => {association: 'department'},
      'group_name' => {association: 'group'},
      'used_by' => {association: 'user'},
      'agent_name' => {association: 'agent'},
      'end_of_life' => {col_type: 'date_only'},
      'assigned_on' => {col_type: 'date'}
    }

    def initialize(assets, module_name, portal_type, preview_fields = nil, cmdb_request_type = nil)
      @scoper = assets.is_a?(ActiveRecord::Relation) ? assets : Cmdb::ConfigItem.where(id: assets.map(&:id))
      @module_name = module_name
      @portal_type = portal_type
      @cmdb_request_type = cmdb_request_type
      @preview_fields = preview_fields
      @configured_asset_fields = preview_fields || personalized_asset_fields(portal_type, module_name)
      @sort_by = Cmdb::AssetAssociationConstants::ASSETS_TO_ASSOCIATE_ORDER_BY
      @assets_array = []
    end

    def call
      set_additional_info_to_configured_fields
      construct_eager_loads
      assets = @scoper.includes(eager_loads).order(sort_by)
      load_referenced_field_data(assets) # in level_fields table ids of vendor, product, aws_account, domain, asset_states is only stored, loading its corresponding name.
      load_ci_types_ancestry(assets.map { |asset| asset.ci_type_id }.uniq)
      build_assets_array(assets)
      @assets_array
    end

    private

    attr_reader :configured_asset_fields, :portal_type, :module_name, :sort_by, :eager_loads, :preview_fields, :cmdb_request_type

    def personalized_asset_fields(portal_type, module_name)
      portal_type.eql?(:agent_portal) ? Cmdb::AssetAssociationConfigFields.agent_personalised_fields(module_name, cmdb_request_type) : Cmdb::AssetAssociationConfigFields.fields_for_requester(module_name)
    end

    def set_additional_info_to_configured_fields
      additional_field_info_hash = Cmdb::AssetAssociationConfigFields.new(module_name, portal_type, preview_fields, cmdb_request_type).type_fields_additional_info
      configured_asset_fields.each_with_index do |field, index|
        if field.key?(:type_field_id) # type_fields
          field.merge!(additional_field_info_hash[field[:type_field_id]])
          set_nested_fields(field.delete(:nested_fields), index) if field[:field_type] == 'nested_field'
        else # default fields
          field.merge!(ASSET_DEFAULT_FIELDS_INFO_BY_NAME[field[:name]]) if ASSET_DEFAULT_FIELDS_INFO_BY_NAME.key?(field[:name])
        end
      end
    end

    def set_nested_fields(nested_fields, nested_field_position)
      @configured_asset_fields.insert(nested_field_position + 1, *nested_fields)
    end

    def construct_eager_loads
      @eager_loads = portal_type.eql?(:agent_portal) ? ['user'] : [] # in agent portal used_by value is required even if used_by field is not personlised.
      configured_asset_fields.each do |field|
        if field.key?(:table_name)
          @eager_loads << field[:table_name].singularize
        elsif field.key?(:association)
          @eager_loads << field[:association]
        end
      end
      @eager_loads.uniq!
    end

    def load_referenced_field_data(assets)
      referenced_type_fields.each do |field|
        referenced_ids = assets.map { |asset| asset.public_send(field[:table_name].singularize)&.public_send(field[:column_name]) }.compact.uniq
        referenced_values = {}
        @field_type_to_table_mapping = FIELD_TYPE_TO_REFERENCED_TABLE_MAPPING[field[:field_type]]
        referenced_values = referenced_field_values(referenced_ids)  if referenced_ids.present?
        instance_variable_set("@#{@field_type_to_table_mapping[:table]}", referenced_values)
      end
    end

    def referenced_type_fields
      @configured_asset_fields.select { |field| FIELD_TYPE_TO_REFERENCED_TABLE_MAPPING.key?(field[:field_type]) }
    end

    def referenced_field_values(referenced_ids)
      ref_column = @field_type_to_table_mapping[:table].eql?('ci_asset_states') ? :state_id : :id
      current_account.public_send(@field_type_to_table_mapping[:table]).where(@field_type_to_table_mapping[:scope]).where("#{ref_column}": referenced_ids).select(ref_column, :name).each_with_object({}) do |record, hash|
        hash[record[ref_column]] = record.name
      end
    end

    def load_ci_types_ancestry(ci_type_ids)
      @ci_type_ancestry = {}
      Cmdb::CiType.find_from_cache({ids: ci_type_ids}).each do |ci_type|
        @ci_type_ancestry[ci_type.id] = ci_type.ancestry.split('/').map(&:to_i) if ci_type.ancestry
      end
    end

    def configured_default_asset_fields
      return @configured_default_asset_fields if @configured_default_asset_fields.present?
      default_fields = configured_asset_fields.each_with_object([]) { |field, arr| arr << field[:name] if !field[:type_field_id] }
      @configured_default_asset_fields = Asset::FieldsWrapper.new.asset_association_fields.each_with_object([]) { |field, arr| arr << field if default_fields.include?(field[:name]) }
    end

    def build_assets_array(assets)
      assets.each do |asset|
        fields_data = {'id' => asset.id, 'display_id' => asset.display_id}
        fields_data.merge!({'used_by' => asset.used_by || '--'}) if portal_type.eql?(:agent_portal) && !cmdb_request_type
        default_field_values = Asset::Services::AssetData.new({asset: asset, fields: configured_default_asset_fields, is_translate: true, date_only_format: { format: :short_day_separated, include_year: true }, date_format: { include_year: true }, source: 'data_table' }).call
        configured_asset_fields.each do |field|
          field_value = default_field_values[field[:name]] || get_field_value(asset, field) if applicable_field_for_asset?(field, asset)
          fields_data[field[:name]] = field_value || '--'
        end
        @assets_array << fields_data
      end
      @assets_array
    end

    def applicable_field_for_asset?(field, asset)
      return true if field[:ci_type_id].blank? # default field
      field[:ci_type_id] == asset.ci_type_id || @ci_type_ancestry[asset.ci_type_id]&.include?(field[:ci_type_id])
    end

    def get_field_value(asset, field)
      value = type_field?(field) ? asset.public_send(field[:table_name].singularize)&.public_send(field[:column_name]) : asset.public_send(field[:name])
      return I18n.t(Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY[value]) if field[:name] == 'impact'
      if Asset::Filters::Constants::REFERENCED_LEVEL_FIELDS.include?(field[:field_type])
        referenced_data_hash = instance_variable_get("@#{FIELD_TYPE_TO_REFERENCED_TABLE_MAPPING[field[:field_type]][:table]}")
        return referenced_data_hash[value] # setting name of vendor, product, aws_account, domain, asset_state from ids.
      end
      value = format_value_based_on_field_type(field, value)
      value = format_value_based_on_col_type(field, value)
      value
    end

    def type_field?(field)
      field.key?(:table_name)
    end

    def format_value_based_on_field_type(field, value)
      case field[:field_type]
      when 'default_warranty'
        Cmdb::CmdbHelper.warranty_display_value(value)
      when 'default_cost', 'default_cloud_cost'
        value.present? ? cost_currency(value) : value
      when 'default_aws_region'
        value.present? ? Itil::AwsConstants::REGION_NAMES_BY_ID[value.to_i] : value
      when 'default_health'
        value ||= Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:operational]
        Cmdb::AssetAssociationConstants::SERVICE_REQ_TYPE_IDENTIFIER.eql?(cmdb_request_type) ? value : I18n.t("ci_type_fields.health.#{Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_KEY[value]}")
      when 'custom_lookup'
        value.present? ? get_value_by_lookup_field_name(field[:name], value)&.dig(:value) : '--'
      else
        value
      end
    end

    def format_value_based_on_col_type(field, value)
      case field[:col_type]
      when 'date'
        formated_date(value, {translate: true})
      when 'date_only'
        formated_date(value, {format: :short_day_separated, include_year: true, translate: true})
      when 'checkbox'
        value.present? ? I18n.t('common_values.yes') : I18n.t('common_values.no')
      else
        value
      end
    end
  end
end
