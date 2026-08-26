# frozen_string_literal: true
class Cmdb::AssetAssociationValidation < ApiValidation
  validate :validate_module_name
  validate :validate_cmdb_request_type
  validate :validate_size
  validate :validate_name_presence
  validate :validate_position
  validate :validate_name_type_field_id_presence
  validate :validate_name_data_type
  validate :validate_type_field_id_data_type

  def initialize(params, agent_portal = false)
    @fields = params[:fields] || []
    @module_name = params[:module]
    @cmdb_request_type = params[:cmdb_request_type]
    @agent_portal = agent_portal
  end

  def validate_module_name
    errors.add(:module_name, message: 'Invalid module name') if @agent_portal && !Cmdb::AssetAssociationConstants::ASSET_ASSOCIATION_MODULE_TO_FILTER_ID.key?(@module_name&.to_sym)
  end

  def validate_cmdb_request_type
    errors.add(:cmdb_request_type, message: 'Invalid asset type') if @agent_portal && @cmdb_request_type.present? && !Cmdb::AssetAssociationConstants::ASSOCIATION_TYPE.include?(@cmdb_request_type)
  end

  def validate_size
    errors.add(:size, message: 'Invalid size') if @fields.size > 10
  end

  def validate_name_presence
    errors.add(:name, message: 'Name default field should be present') unless @fields.any? { |field| field['name'] == 'name' }
  end

  def validate_position
    errors.add(:position, message: 'Invalid position') unless @fields.all? { |field| field.key?('position') && field['position'].is_a?(Integer) && field['position'].between?(1, 10) }
  end

  def validate_name_type_field_id_presence
    errors.add(:id, message: 'Key name or type field id should be present') unless @fields.all? { |field| field.key?('name') ^ field.key?('type_field_id') }
  end

  def validate_name_data_type
    errors.add(:name, message: 'Name should be a string') unless @fields.all? { |field| field.key?('name') ? field['name'].is_a?(String) : true }
  end

  def validate_type_field_id_data_type
    errors.add(:id, message: 'TypeField id should be a number') unless @fields.all? { |field| field.key?('type_field_id') ? field['type_field_id'].is_a?(Integer) : true }
  end
end
