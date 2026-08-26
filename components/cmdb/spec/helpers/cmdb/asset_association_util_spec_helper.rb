# frozen_string_literal: true
module Cmdb::AssetAssociationUtilSpecHelper
  def asset_fields_labels(module_name)
    field_configs = configured_fields(module_name)
    type_fields = type_fields_hash(field_configs)
    default_field_label_mapping = Asset::FieldsWrapper.new.asset_association_fields.each_with_object({}) { |field, hsh| hsh[field[:name]] = field[:label] }
    field_configs.each_with_object([]) do |field, response|
      if field.key?(:type_field_id)
        response.append({ label: type_fields[field[:type_field_id]][:label], position: field[:position], name: type_fields[field[:type_field_id]][:name] })
      else
        response.append({ label: default_field_label(default_field_label_mapping[field[:name]]), position: field[:position], name: field[:name] })
      end
    end
  end

  def default_fields_labels_array(agent_portal = false)
    fields = agent_portal ? Cmdb::AssetAssociationConfigFields::AGENT_PORTAL_DEFAULT_FIELDS : Cmdb::AssetAssociationConfigFields::REQUESTER_PORTAL_DEFAULT_FIELDS
    default_field_label_mapping = Asset::FieldsWrapper.new.asset_association_fields.each_with_object({}) { |field, hsh| hsh[field[:name]] = field[:label] }
    labels = fields.map do |field|
      { label: I18n.t(default_field_label_mapping[field[:name]]), position: field[:position], name: field[:name] }
    end
    asset_state_label = { label: @asset_state_field.label, position: labels.last[:position] + 1, name: @asset_state_field.name }
    asset_state_label[:type_field_id] = @asset_state_field.id if agent_portal
    labels << asset_state_label
    serial_number_label = { label: @serial_number_field.label, position: labels.last[:position] + 1, name: @serial_number_field.name }
    serial_number_label[:type_field_id] = @serial_number_field.id if agent_portal
    labels << serial_number_label
  end

  def asset_default_fields_data(assets, options = {})
    assets_array = []
    default_type_fields = @account.ci_types.hardware.ci_type_fields.where(field_type: Cmdb::AssetAssociationConfigFields::DEFAULT_TYPE_FIELDS)
    asset_state = default_type_fields.detect { |fields| fields.field_type == 'default_asset_state' }
    serial_number = default_type_fields.detect { |fields| fields.field_type == 'default_serial_number' }
    assets.includes(:ci_type).each do |asset|
      state_name = @account.ci_asset_states.find_by(state_id: asset.asset_state).name if asset.asset_state.present?
      asset_hash = {'id' => asset.id, 'display_id' => asset.display_id, 'name' => asset.name, 'asset_tag' => asset.asset_tag, 'ci_type_name' => asset.ci_type_name, asset_state.name => state_name || '--', serial_number.name => asset.serial_number || '--'}
      asset_hash.merge!(options[:addtitonal_fields]) if options[:addtitonal_fields]
      assets_array << asset_hash
    end
    options[:with_total_entries] ? [assets_array, assets.count] : assets_array
  end

  def destroy_fields_config(module_name)
    @account.configs.find_by(config_type: Config::TYPES[:"#{module_name}_asset_fields"]).destroy
  end

  def clear_requester_request_store_value
    RequestStore.store.delete(:requester_portal_asset_type_fields)
  end

  def configured_fields(module_name)
    Config.public_send("#{module_name.to_s}_asset_fields_config")&.dig(:asset_association_fields)&.sort_by { |field| field[:position] } || Cmdb::AssetAssociationConfigFields.default_config(:requester_portal)
  end

  def type_fields_hash(field_configs)
    type_field_ids = field_configs.map { |field| field[:type_field_id] }.compact
    Cmdb::CiTypeField.where(id: type_field_ids).each_with_object({}) do |ci_type, hash|
      hash[ci_type.id] = { label: ci_type.label, name: ci_type.name }
    end
  end

  def default_field_label(name)
    I18n.t((name == 'department_name' && Account.current.msp_enabled?) ? 'cmdb.labels.company' : name)
  end

  def assert_search_response_with_meta(asset_name)
    assert_response 200
    assert_equal parse_response(response.body)['assets'].first['name'], asset_name
    assert_equal JSON.parse(response.body)['meta']['labels'], default_fields_labels_array(true).map { |label| label.stringify_keys }
    assert_equal JSON.parse(response.body)['meta']['total_count'], 1
  end
end
