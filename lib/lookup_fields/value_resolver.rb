# frozen_string_literal: true

module LookupFields
  module ValueResolver
    include ::LookupFields::Constants

    # Resolves lookup field values based on data source
    # @param data_source [String] The data source identifier (e.g., 'requesters', 'departments', 'bo_123')
    # @param value [Integer] The ID of the record to resolve
    # @return [Hash, String, nil] The resolved value(s) or nil if not found
    def value_from_data_source(data_source, value)
      case data_source
      when ::LookupFields::Constants::ASSETS
        resolve_asset_value(value)
      when ::LookupFields::Constants::LOCATIONS
        resolve_location_value(value)
      when ::LookupFields::Constants::REQUESTERS, ::LookupFields::Constants::AGENTS, ::LookupFields::Constants::ALL_USERS
        resolve_user_value(value)
      when ::LookupFields::Constants::DEPARTMENTS
        resolve_department_value(value)
      when ::LookupFields::Constants::VENDORS
        resolve_vendor_value(value)
      else
        resolve_business_object_value(data_source, value)
      end
    end

    def value_from_data_source_id(data_source_id, value)
      data_source_info = ::LookupFields::Constants::DATA_SOURCES.find { |ds| ds[0] == data_source_id }
      if data_source_info
        datasource_symbol = data_source_info[1]
        value_from_data_source(datasource_symbol.to_s, value)
      else
        resolve_business_object_value("bo_#{data_source_id}", value)
      end
    end

    def resolve_user_lookup_value(field_name, id)
      if field_name == 'reporting_manager_id'
        user = ::User.find_by(id: id)
        return nil unless user
        {
          'value' => user.name_with_suffix
        }
      else
        department = ::Itil::Department.find_by(id: id)
        return nil unless department
        {
          'value' => department.name
        }
      end
    end

    def resolve_workspace_value(value)
      record = Account.current.workspaces_from_cache_by_display_ids[value]
      {
        'name' => record&.name
      }
    end

    private

    def resolve_asset_value(value)
      record = ::Cmdb::ConfigItem.find_by(id: value)
      {
        'value' => record&.name,
        'asset_tag' => record&.asset_tag
      }
    end

    def resolve_user_value(value)
      record = ::User.find_by(id: value)
      {
        'value' => User.current&.id.eql?(record&.id) ? ("#{record&.name} (Me)") : record&.name,
        'email' => record&.email
      }
    end

    def resolve_department_value(value)
      record = ::Itil::Department.find_by(id: value)
      {
        'value' => record&.name
      }
    end

    def resolve_vendor_value(value)
      record = ::Itil::Vendor.find_by(id: value)
      {
        'value' => record&.name
      }
    end

    def resolve_location_value(value)
      record = ::Cmdb::Location.find_by(id: value)
      {
        'value' => record&.name
      }
    end

    def resolve_business_object_value(data_source, value)
      if data_source.start_with?('bo_')
        ::Itil::BusinessObject.find_by(id: data_source.split('_').last)&.then do |business_object|
          lego_entity = business_object.lego_entity
          lego_record = ::Lego::LegoRecord.where(business_object.lego_entity_id, { bo_display_id: value }).data.first
          if lego_record
            # Get the identity field from lego entity form options
            identity_field = lego_entity.form_options['fs_identity_fields'].to_s.to_sym
            identity_value = lego_record.data[identity_field]
            {
              'value' => identity_value
            } if identity_value.present?
          end
        end
      else
        ::Rails.logger.info "data source is not present: #{data_source} value: #{value}"
        { 'value' => value }
      end
    end
  end
end
