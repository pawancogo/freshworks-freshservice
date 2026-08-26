module Cmdb::VendorFieldsTestHelper

  def vendor_default_fields
    field_params = [
      {label: 'Name',  name: 'name'.freeze, placeholder: '', type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, required: true},
      {label: 'Primary Contact',  name: 'primary_contact'.freeze, placeholder: '', type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, required: false},
      {label: 'Phone',  name: 'phone'.freeze, placeholder: '', type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_phone_number], default: true, required: false },
      {label: 'Mobile',  name: 'mobile'.freeze, placeholder: '', type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_phone_number], default: true, required: false},
      {label: 'Email',  name: 'email'.freeze, placeholder: '', type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email], default: true, required: false},
      {label: 'Description',  name: 'description'.freeze, placeholder: '', type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph], default: true},
      {label: 'Address',  name: 'address'.freeze, placeholder: '', type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph], default: true, required: false},
      {label: 'Country',  name: 'country'.freeze, placeholder: '', type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, required: false},
      {label: 'State',  name: 'state'.freeze, placeholder: '', type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, required: false},
      {label: 'City',  name: 'city'.freeze, placeholder: '', type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, required: false},
      {label: 'ZipCode',  name: 'zip'.freeze, placeholder: '', type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, required: false}
    ]
    field_params.each do |field_param|
      field_param.merge!({id: SecureRandom.hex(18)})
    end
    field_params
  end

  def vendor_custom_field(deleted = false)
    @custom_field_label = Faker::Name.name
    {
      vendor_field: [
        {
          default: false,
          position: 1,
          deleted: deleted,
          required: false,
          label: @custom_field_label,
          placeholder: 'Enter value',
          type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_decimal],
          choices: [],
          fields: [],
          field_options: {},
          dom_type: 'decimal',
          custom: true
        },
        {
          default: false,
          position: 2,
          deleted: deleted,
          required: false,
          label: Faker::Name.name,
          placeholder: 'Enter value',
          type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_phone_number],
          action: 'create',
          choices: [],
          fields: [],
          field_options: {},
          dom_type: 'text',
          custom: true
        }
      ].to_json
    }
  end
end
