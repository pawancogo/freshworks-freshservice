# frozen_string_literal: true
class Cmdb::AssetAssociationConfigFields
  extend Cmdb::AssetAssociationPersonalisedFieldsRemover

  REQUESTER_PORTAL_DEFAULT_FIELDS = [
    {
        "position": 1,
        "name": "name"
    },
    {
        "position": 2,
        "name": "asset_tag"
    },
    {
        "position": 3,
        "name": "ci_type_name"
    }
  ].deep_freeze

  DEFAULT_TYPE_FIELDS = %w( default_asset_state default_serial_number ).freeze

  DEFAULT_SERVICE_TYPE_FIELDS = %w( default_health ).freeze

  AGENT_PORTAL_DEFAULT_FIELDS = [
    {
        'position': 1,
        'name': 'name'
    },
    {
        'position': 2,
        'name': 'ci_type_name'
    },
    {
        'position': 3,
        'name': 'used_by'
    },
    {
        'position': 4,
        'name': 'location_name'
    }
  ].deep_freeze

  AGENT_PORTAL_SERVICE_DEFAULT_FIELDS = [
    {
        'position': 1,
        'name': 'name'
    },
    {
        'position': 2,
        'name': 'ci_type_name'
    },
    {
        'position': 3,
        'name': 'impact'
    },
    {
        'position': 4,
        'name': 'group_name'
    },
    {
        'position': 5,
        'name': 'agent_name'
    }
  ].deep_freeze

  class << self
    def fields_for_requester(module_name)
      fields = Config.public_send("#{module_name.to_s}_asset_fields_config")&.dig(:asset_association_fields).deep_dup || default_config(:requester_portal)
      reject_invalid_fields(fields)
      fields
    end

    def agent_personalised_fields(module_name, cmdb_request_type = nil)
      # this method is called two times in same request to avoid same computation storing it with requeststore.
      key = agent_personalised_fields_config_key(module_name, cmdb_request_type)
      personalised_fields = RequestStore.fetch(key) do
        fields = agent_personalised_fields_config(module_name, cmdb_request_type)&.data_set&.[]('fields').each { |field| field.deep_symbolize_keys! } || (Cmdb::AssetAssociationConstants::SERVICE_REQ_TYPE_IDENTIFIER.eql?(cmdb_request_type) ? default_config(:agent_portal_associated_service) : default_config(:agent_portal))
        reject_invalid_fields(fields, true)
        fields
      end
      personalised_fields.deep_dup
    end

    def agent_personalised_fields_config_key(module_name, cmdb_request_type = nil)
      key = cmdb_request_type ? "agent_personalised_fields_for_#{module_name}_#{cmdb_request_type}" : "agent_personalised_fields_for_#{module_name}"
      key.to_sym
    end

    def agent_personalised_fields_config(module_name, cmdb_request_type = nil)
      filter_type_id = Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:asset_association_filter]
      filter_key = Cmdb::AssetAssociationUtil.association_filter_key(module_name, cmdb_request_type)
      Wf::PersonalisedColumnsView.find_by(user_id: User.current.id, filter_type_id: filter_type_id, filter_id: Cmdb::AssetAssociationConstants::ASSET_ASSOCIATION_MODULE_TO_FILTER_ID[filter_key])
    end

    def get_headers_for(module_name)
      translate_asset_association_fields(fields_for_requester(module_name))
    end

    def translate_asset_association_fields(fields)
      name_label_map = default_field_labels
      type_field_ids = fields.map { |f| f[:type_field_id] }.compact
      name_label_map.merge!(type_field_labels(type_field_ids))
      unusable_ids = type_field_ids - @type_fields.ids # Safe handling to discard the deleted asset type fields present in configs
      fields = fields.reject { |field| unusable_ids.include?(field[:type_field_id]) } if unusable_ids.present?
      fields.map do |field|
        key = field[:name].present? ? :name : :type_field_id
        value = field[:name] || field[:type_field_id]
        {
          "#{key}": value,
          label: translate_label(*name_label_map[value]),
          position: field[:position]
        }
      end
    end

    def default_field_labels # will return a hash containing name as key and label as value
      Asset::FieldsWrapper.new.asset_association_fields.each_with_object({}) { |field, hsh| hsh[field[:name]] = [field[:label]] }
    end

    def type_field_labels(type_field_ids)
      @type_fields = Account.current.ci_type_fields.visible.where(id: type_field_ids)
      @type_fields.each_with_object({}) do |field, hsh|
        hsh[field.id] = ["ci_type_fields.#{field.field_type}", field.label]
      end
    end

    def translate_label(key_name, field_name = nil)
      I18n.exists?(key_name) ? I18n.t(key_name) : field_name
    end

    def persist_asset_fields_config(asset_association_config, module_type)
      fields = ActiveSupport::JSON.decode(asset_association_config)
      return false unless Cmdb::AssetAssociationValidation.new({ fields: fields }).valid?
      config = { asset_association_fields: fields }.deep_symbolize_keys
      filter = Config.send("#{module_type}_asset_fields_config")&.dig(:filter)
      config[:filter] = filter if filter.present?
      if(module_type == :ticket)
        Config.ticket_asset_fields = config
      else
        Config.change_asset_fields = config
      end
      return true
    end

    def default_config(portal_type)
      fields = case portal_type
      when :agent_portal
        AGENT_PORTAL_DEFAULT_FIELDS.deep_dup
      when :agent_portal_associated_service
        AGENT_PORTAL_SERVICE_DEFAULT_FIELDS.deep_dup
      else # :requester_portal
        REQUESTER_PORTAL_DEFAULT_FIELDS.deep_dup
      end
      last_field_position = fields.last[:position] + 1
      fields, last_field_position = add_workspace_field(fields, last_field_position) if add_workspace_field_to_default_config?(portal_type)
      add_default_type_fields(fields, last_field_position, portal_type)
    end

    def add_workspace_field_to_default_config?(portal_type)
      portal_type.eql?(:agent_portal) && Workspace.multi_workspace_mode?
    end

    def add_workspace_field(fields, last_field_position)
      fields << { position: last_field_position, name: Cmdb::AssetAssociationConstants::WORKSPACE_FIELD_NAME }
      return fields, last_field_position + 1
    end

    def add_default_type_fields(fields, last_field_position, portal_type)
      if portal_type.eql?(:agent_portal_associated_service)
        default_type_fields = DEFAULT_SERVICE_TYPE_FIELDS
        ci_type = Cmdb::CiType.services
      else
        default_type_fields = DEFAULT_TYPE_FIELDS
        ci_type = Cmdb::CiType.hardware
      end
      return fields if ci_type.disabled
      type_field_id_by_type = Account.current.ci_type_fields.visible.where(field_type: default_type_fields, ci_type_id: ci_type.id).pluck(:field_type, :id).to_h
      default_type_fields.each do |field_type|
        next unless type_field_id_by_type.key?(field_type)
        fields << { position: last_field_position, type_field_id: type_field_id_by_type[field_type] }
        last_field_position += 1
      end
      fields
    end

    def reject_invalid_fields(asset_fields, reject_type_fields = false)
      asset_fields.reject! { |field| field[:name] == Cmdb::AssetAssociationConstants::WORKSPACE_FIELD_NAME } if !Workspace.multi_workspace_mode?
      return unless reject_type_fields # for requester portal config case, requester portal configs are cleared immediately after type field is deleted.
      type_field_ids = asset_fields.map { |f| f[:type_field_id] }.compact
      ids_to_be_removed = type_field_ids - Cmdb::CiTypeField.visible.where(id: type_field_ids).ids if type_field_ids.present?
      asset_fields.reject! { |field| ids_to_be_removed.include?field[:type_field_id] } if ids_to_be_removed.present?
    end
  end

  def initialize(module_name, portal_type, preview_fields = nil, cmdb_request_type = nil)
    @module_name = module_name
    @portal_type = portal_type
    @preview_fields = preview_fields
    @cmdb_request_type = cmdb_request_type
  end

  def type_fields_additional_info(options = {})
    type_fields_info_hash = {}
    config_fields = preview_fields || (portal_type.eql?(:agent_portal) ? self.class.agent_personalised_fields(module_name, cmdb_request_type) : self.class.fields_for_requester(module_name))
    # asset type fields is needed for both label headers and the asset list in 1st page, to avoid quering same data storing it with requeststore.
    type_fields = RequestStore.fetch(:"#{portal_type}_asset_type_fields") { type_fields_from_db(config_fields).to_a }
    type_fields.each do |field|
      type_fields_info_hash[field.id] = options[:for_headers] ? extract_field_values(field, [:name, :label, :field_type]) : extract_field_values(field, [:name, :field_type, :col_type, :table_name, :column_name, :ci_type_id])
      type_fields_info_hash[field.id].merge!(nested_fields: nested_field_info(field, options)) if field[:field_type] == 'nested_field'
    end
    type_fields_info_hash
  end

  def nested_field_info(nested_type_field, options = {} )
    nested_fields = []
    nested_type_field.nested_fields.each do |nested_field|
      nested_fields << ( options[:for_headers] ? extract_field_values(nested_field, [:name, :label]) : extract_field_values(nested_field, [:name, :table_name, :column_name]).merge(ci_type_id: nested_type_field.ci_type_id) )
    end
    nested_fields
  end

  private

  attr_reader :preview_fields, :module_name, :portal_type, :cmdb_request_type

  def type_fields_from_db(config_fields)
    return [] unless type_field_configured?(config_fields)
    asset_type_field_ids = config_fields.map { |field| field[:type_field_id] }.compact
    Cmdb::CiTypeField.visible.select('id, name, label, field_type, table_name, column_name, ci_type_id, col_type').includes(:nested_fields)
      .where("id in (?) and ci_type_id != ?", asset_type_field_ids, 0)
  end

  def type_field_configured?(config_fields)
    config_fields.any? { |field| field.key?(:type_field_id) }
  end

  def extract_field_values(field, columns)
    columns.each_with_object({}) do |column, hash|
      hash[column] = field[column.to_sym]
    end
  end
end
