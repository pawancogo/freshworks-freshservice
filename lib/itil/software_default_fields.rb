# frozen_string_literal: true
module Itil::SoftwareDefaultFields
  def self.get_default_fields
    field_params = [
      { name: 'name', label: 'Name', type: Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, required: true},
      { name: 'description', label: 'Description', type: Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph], default: true, required: false},
      { name: 'status', label: 'Status', type: Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], default: true, required: false},
      { name: 'application_type', label: 'Type', type: Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], default: true, required: true},
      { name: 'manufacturer_id', label: 'Publisher', type: Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], default: true, required: false},
      { name: 'category_id', label: 'Category', type: Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], default: true, required: false },
      { name: 'user_id', label: 'Managed By', type: Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], default: true, required: false},
      { name: 'notes', label: 'Notes', type: Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph], default: true, required: false}
    ]

    field_params.insert(2, {name: 'workspace_id', label: 'Workspace',
      type: Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
      default: true, required: false})

    field_params.each do |field_param|
      field_param.merge!({id: SecureRandom.hex(18)})
    end
    field_params
  end
end
