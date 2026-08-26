# frozen_string_literal: true
module Asset
  class ConfigItemTransformer < InstanceManagementTransformer
    def transform(result_hash, object, options = {})
      ci_type_fields_hash = fields_map.merge(nested_fields_map)
      indexed_fields = build_indexed_fields

      result_hash[:custom_fields] = object.levelfield_values.each_with_object({}) do |(key, value), hash|
        if value.present? && indexed_fields.key?(key)
          field = indexed_fields[key]
          field_type = field.field_type
          add_associated_dependencies(field, object) unless field_type == 'default_domain'
          reference = object.public_send(field_type)
          if field_type == 'default_domain'
            value = reference&.name
          else
            value = construct_dependency(reference)
          end
        end
        hash[ci_type_fields_hash[key]] = value
      end
    end

    private

    def fields_map
      Account.current.ci_type_fields.map { |f| [ f.name, f.api_name ] }.to_h
    end

    def nested_fields_map
      Account.current.nested_fields.map { |f| [ f.name, f.api_name ] }.to_h
    end

    def build_indexed_fields
      Account.current.reference_ci_type_fields.index_by(&:name)
    end

    def add_associated_dependencies(field, object)
      return unless Cmdb::AssetAssociationData::FIELD_TYPE_TO_REFERENCED_TABLE_MAPPING.key?(field.field_type)
      field_value = object.public_send(field[:table_name].singularize)&.public_send(field[:column_name])
      table_name = Cmdb::AssetAssociationData::FIELD_TYPE_TO_REFERENCED_TABLE_MAPPING[field[:field_type]]&.dig(:table)
      associated_mod = Account.current.public_send(table_name).find_by(id: field_value)
      construct_dependency(associated_mod)
    end
  end
end
