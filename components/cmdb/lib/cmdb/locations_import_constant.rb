# frozen_string_literal: true
class Cmdb::LocationsImportConstant
  DEFAULT_FIELDS = {name: '0', parent: '1', contact_name: '10', email: '2',
                    phone: '3', address1: '4', address2: '5', city: '6',
                    state: '7', country: '8', zip: '9'}

  LOCATION_IMPORT_FIELDS = [
    OpenStruct.new({ name: 'name', label: 'cmdb.location_import.fields.name', required: true }),
    OpenStruct.new({ name: 'primary', label: 'cmdb.location_import.fields.primary', required: false }),
    OpenStruct.new({ name: 'contact_name', label: 'cmdb.location_import.fields.contact_name', required: false }),
    OpenStruct.new({ name: 'email', label: 'cmdb.location_import.fields.email', required: false }),
    OpenStruct.new({ name: 'phone', label: 'cmdb.location_import.fields.phone', required: false }),
    OpenStruct.new({ name: 'address_line1', label: 'cmdb.location_import.fields.address', required: false }),
    OpenStruct.new({ name: 'city', label: 'cmdb.location_import.fields.city', required: false }),
    OpenStruct.new({ name: 'state', label: 'cmdb.location_import.fields.state', required: false }),
    OpenStruct.new({ name: 'country', label: 'cmdb.location_import.fields.country', required: false }),
    OpenStruct.new({ name: 'zipcode', label: 'cmdb.location_import.fields.zipcode', required: false })
  ].freeze

  MSP_IMPORT_FIELDS = [
                        OpenStruct.new({ name: 'workspace_id', label: 'cmdb.location_import.fields.workspace_id', required: true })
                      ] + Cmdb::LocationsImportConstant::LOCATION_IMPORT_FIELDS.freeze
end
