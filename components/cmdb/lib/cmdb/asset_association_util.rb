# frozen_string_literal: true
require 'pagy'
require 'pagy/extras/countless'
require 'pagy/extras/overflow'

class Cmdb::AssetAssociationUtil
  include Pagy::Backend

  def initialize(module_name, portal_type, preview_fields = nil, cmdb_request_type = nil)
    @module_name = module_name
    @portal_type = portal_type
    @preview_fields = preview_fields
    @cmdb_request_type = cmdb_request_type
  end

  def asset_fields_data(options, filter_by = {}, entity_record = nil)
    @filter_by = filter_by.slice(*Cmdb::AssetAssociationConstants::ASSETS_TO_ASSOCIATE_FILTERABLE_FIELDS) if filter_by.present?
    @entity_record = entity_record
    set_variables_from_opts(options)
    filtered_assets_data
  end

  def fields_labels
    configured_fields = preview_fields || personalised_fields
    additional_type_fields_info_hash = Cmdb::AssetAssociationConfigFields.new(module_name, portal_type, preview_fields, cmdb_request_type).type_fields_additional_info({for_headers: true})
    configured_fields.each do |field|
      if field.key?(:type_field_id) # type_fields
        field.merge!(additional_type_fields_info_hash[field[:type_field_id]])
      else
        field.merge!(label: default_field_label_mapping[field[:name]])
      end
    end
    labels_array(configured_fields)
  end

  def default_field_label_mapping
    @default_field_label_mapping ||= Asset::FieldsWrapper.new.asset_association_fields.each_with_object({}) { |field, hsh| hsh[field[:name]] = field[:label] }
  end

  class << self
    def association_filter_key(module_name, cmdb_request_type = nil)
      key = cmdb_request_type ? "#{module_name}_#{cmdb_request_type}" : module_name
      key.to_sym
    end
  end

  private

  attr_reader :module_name, :portal_type, :cmdb_request_type, :page, :per_page, :request_uuid, :display_ids_to_exclude, :include_total_count, :preview_fields, :entity_record, :filter_by

  def set_variables_from_opts(options)
    @page = options[:page].to_i
    @per_page = options[:per_page].to_i
    @request_uuid = options[:request_uuid]
    @display_ids_to_exclude = options[:display_ids_to_exclude] if entity_record.nil?
    @include_total_count = options[:include_total_count] || false
  end

  def personalised_fields
    personalised_fields = portal_type.eql?(:agent_portal) ? Cmdb::AssetAssociationConfigFields.agent_personalised_fields(module_name, cmdb_request_type) : Cmdb::AssetAssociationConfigFields.fields_for_requester(module_name)
    personalised_fields.sort_by { |field| field[:position] }
  end

  def filtered_assets_data
    if filter_config.present?
      filter_query = filter_config
      filter_condition = Cmdb::AssetsToAssociateConditionBuilder.new(entity_record, display_ids_to_exclude, filter_by).filter_condition_for_search(filter_query.size)
      filter_query += " AND #{filter_condition}" if filter_condition.present?
      if filter_query.length <= Cmdb::AssetAssociationConstants::MAX_FRESHQUERY_SIZE
        assets, total_count = Asset::AssetSearchWithFilter.filter(filter_query).results({page: page, per_page: per_page, uuid: request_uuid, with_total_entries: true})
      else
        Rails.logger.error "Freshquery size greater than Max Freshquery size : #{Cmdb::AssetAssociationConstants::MAX_FRESHQUERY_SIZE}"
        assets = []
        total_count = 0
      end
    else
      pagy, assets = include_total_count ? pagy(assets_from_db, items: per_page, page: page, outset: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:offset]) : pagy_countless(assets_from_db, items: per_page, page: page, outset: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:offset])
      total_count = pagy.count if include_total_count
    end
    asset_with_fields_data = Cmdb::AssetAssociationData.call(assets, module_name, portal_type, preview_fields, cmdb_request_type)
    include_total_count ? [asset_with_fields_data, total_count] : asset_with_fields_data
  end

  def filter_config
    portal_type.eql?(:agent_portal) ? agent_asset_filter_config : requester_asset_filter_config
  end

  def requester_asset_filter_config
    Config.public_send("#{module_name}_asset_fields")&.config&.dig(:filter)
  end

  def agent_asset_filter_config
    Config.agent_asset_association_filter_config&.[](module_name.to_sym)
  end

  def assets_from_db
    filter_condition = Cmdb::AssetsToAssociateConditionBuilder.new(entity_record, display_ids_to_exclude, filter_by).filter_condition_for_db
    if portal_type.eql?(:agent_portal)
      joins = 'inner join cmdb_ci_level_0_fields on cmdb_ci_level_0_fields.config_item_id = cmdb_config_items.id and cmdb_ci_level_0_fields.account_id = cmdb_config_items.account_id' if filter_condition.include? 'cmdb_ci_level_0_fields'
      Cmdb::ConfigItem.active.permissible(User.current).joins(joins).where(filter_condition).order(Cmdb::AssetAssociationConstants::ASSETS_TO_ASSOCIATE_ORDER_BY)
    else
      Cmdb::ConfigItem.active.where(filter_condition).order(Cmdb::AssetAssociationConstants::ASSETS_TO_ASSOCIATE_ORDER_BY)
    end
  end

  def labels_array(fields)
    labels = []
    fields.each do |field|
      labels << {label: translated_label(field), position: field[:position], name: field[:name]}
      labels.last.merge!(type_field_id: field[:type_field_id]) if portal_type.eql?(:agent_portal) && field.key?(:type_field_id)
      labels.last.merge!({ nested_fields: field[:nested_fields] }) if field[:field_type].eql?('nested_field') # handle translation if we introduce any default nested field.
    end
    labels
  end

  def translated_label(field)
    if field.key?(:type_field_id)
      I18n.t( "ci_type_fields.#{field[:field_type]}", default: field[:label] )
    else
      (field[:name] == 'department_name' && Account.current.msp_enabled?) ? I18n.t('cmdb.labels.company') : I18n.t(field[:label])
    end
  end
end
