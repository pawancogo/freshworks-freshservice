# frozen_string_literal: true
# Identifier hash is formed with values of fields in FieldsForHashConstruction and ci types's root ref id
# Eg: "serial_no_value-mac_addre_value-uuid_value-ref_id_value"
module Asset
  class IdentifierHashGeneratorService < ApplicationService
    MANDATORY_FIELDS_FOR_HASH_GENERATION = ['default_serial_number']

    def initialize(asset)
      @asset = asset
      @level_field_attributes = asset.level_field_attributes
      @ci_type = asset.ci_type
      @account_id = Account.current.id
      @md5_hash = nil
    end

    def call
      begin
        return asset.identifier_hash if ignore_update? # ignore updating identifier_hash of cloud asset created by probe/scan agent when update made from any other source
        fields = FieldsForHashConstruction.new(ci_type).fetch_fields
        field_values = []
        fields.each { |field| field_values << { field_type: field[:field_type], value: level_field_attributes_value(field) } }
        if fields.present? && mandatory_field_values_present_for_hash_generation?(field_values)
          input_array = field_values.map { |field_value| field_value[:value] }
          input_array << ci_type_root_ref_id # appending ci_type's root's ref_id at the end for hash construction
          @md5_hash = AssetMd5HashGenerator.call(input_array)
        end
      rescue => err
        Rails.logger.error("Error on generating identifier hash for account_id - #{@account_id} for #{@ci_type.label} asset - #{err} : #{err.backtrace[0..3].join("\n")}")
      end
      @md5_hash
    end

    private

    attr_reader :asset, :level_field_attributes, :ci_type

    def mandatory_field_values_present_for_hash_generation?(field_values)
      MANDATORY_FIELDS_FOR_HASH_GENERATION.all? do |mandatory_field|
        field_values.find { |field_value| field_value[:field_type] == mandatory_field }[:value].present?
      end
    end

    def ignore_update?
      asset.cloud? && asset_updated_by_native_discovery? && !asset.from_discovery
    end

    def asset_updated_by_native_discovery?
      (Cmdb::CmdbHelper::MANAGED_ASSET_AUTHORS_LABEL & asset.sources.pluck(:value)).present?
    end

    def level_field_attributes_value(field)
      return level_field_attributes[field[:name]] if level_field_attributes.key?(field[:name])
      asset.persisted? ? fetch_level_field_value_from_db(field) : nil
    end

    def fetch_level_field_value_from_db(field)
      table_name = field[:table_name].singularize
      column_name = field[:column_name]
      asset.safe_send(table_name)&.safe_send(column_name)
    end

    def ci_type_root_ref_id
      ci_type.root.ref_id
    end
  end

  class FieldsForHashConstruction
    # do not change fields order
    # name of ci_type is referred from ci_types.yml
    FIELDS_FOR_HASH_CONSTRUCTION_BY_TYPE = {
      computer: [ {field_type: 'default_serial_number', ci_type: :hardware}, {field_type: 'default_mac_address', ci_type: :computer}, {field_type: 'default_uuid', ci_type: :computer}],
      router: [{field_type: 'default_serial_number', ci_type: :hardware}, {field_type: 'default_mac_address', ci_type: :router}],
      switch: [{field_type: 'default_serial_number', ci_type: :hardware}, {field_type: 'default_mac_address', ci_type: :switch}],
      firewall: [{field_type: 'default_serial_number', ci_type: :hardware}, {field_type: 'default_mac_address', ci_type: :firewall}],
      access_point: [{field_type: 'default_serial_number', ci_type: :hardware}, {field_type: 'default_mac_address', ci_type: :access_point}],
      snmp: [{field_type: 'default_serial_number', ci_type: :hardware}, {field_type: 'default_mac_address', ci_type: :snmp}],
      printer: [{field_type: 'default_serial_number', ci_type: :hardware}, {field_type: 'default_mac_address', ci_type: :printer}],
      compute_vmware_vcenter_host: [ {field_type: 'default_serial_number', ci_type: :hardware}, {field_type: 'default_mac_address', ci_type: :computer}, {field_type: 'default_uuid', ci_type: :computer}, {field_type: 'default_item_id', ci_type: :computer}],
      compute_vmware_vcenter_vm: [ {field_type: 'default_serial_number', ci_type: :hardware}, {field_type: 'default_mac_address', ci_type: :computer}, {field_type: 'default_uuid', ci_type: :computer}, {field_type: 'default_item_id', ci_type: :computer}],
      compute_azure_vm: [ {field_type: 'default_serial_number', ci_type: :hardware}, {field_type: 'default_mac_address', ci_type: :computer}, {field_type: 'default_uuid', ci_type: :computer}, {field_type: 'default_item_id', ci_type: :computer}],
      compute_aws_vm: [ {field_type: 'default_serial_number', ci_type: :hardware}, {field_type: 'default_mac_address', ci_type: :computer}, {field_type: 'default_uuid', ci_type: :computer}, {field_type: 'default_item_id', ci_type: :computer}]
    }

    def initialize(ci_type)
      @ci_type = ci_type
      @ci_types_from_cache = Cmdb::CiType.ci_types_by_ref_id_cache
      @base_ci_type = get_base_ci_type
    end

    def fetch_fields
      field_types, ci_type_ids = Set.new, Set.new
      fields_for_hash_construction = FIELDS_FOR_HASH_CONSTRUCTION_BY_TYPE
      return [] unless fields_for_hash_construction.key?(base_ci_type)
      fields_for_hash_construction[base_ci_type].each do |field|
        field_types << field[:field_type]
        ci_type_ids << ci_types_from_cache[Cmdb::CmdbConstants::CI_TYPES[field[:ci_type]]].id
      end
      type_fields_hash = Cmdb::CiTypeField.select(:id, :field_type, :name, :table_name, :column_name).where(field_type: field_types, ci_type_id: ci_type_ids).index_by(&:field_type)
      fields_for_hash_construction[base_ci_type].map { |field| type_fields_hash[field[:field_type]] }
    end

    private

    attr_reader :ci_types_from_cache, :base_ci_type, :ci_type

    def get_base_ci_type
      fields_for_hash_construction = FIELDS_FOR_HASH_CONSTRUCTION_BY_TYPE
      fields_for_hash_construction.keys.each do |type|
        return type if ci_type.safe_send("type_of_#{type}?")
      end
      nil
    end
  end
end
