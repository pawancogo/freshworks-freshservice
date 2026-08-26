account = Account.current

field_params = [
  {label: "Name",  name: "name".freeze, placeholder: "", type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], :default => true, :required => true},
  {label: "Primary Contact",  name: "primary_contact".freeze, placeholder: "", type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], :default => true, :required => false},
  {label: "Phone",  name: "phone".freeze, placeholder: "", type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_phone_number], default: true, :required => false },
  {label: "Mobile",  name: "mobile".freeze, placeholder: "", type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_phone_number], :default => true, :required => false},
  {label: "Email",  name: "email".freeze, placeholder: "", type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email], :default => true, :required => false},
  {label: "Description",  name: "description".freeze, placeholder: "", type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph], :default => true},
  {label: "Address",  name: "address".freeze, placeholder: "", type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph], :default => true, :required => false},
  {label: "Country",  name: "country".freeze, placeholder: "", type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, :required => false},
  {label: "State",  name: "state".freeze, placeholder: "", type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], :default => true, :required => false},
  {label: "City",  name: "city".freeze, placeholder: "", type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], :default => true, :required => false},
  {label: "ZipCode",  name: "zip".freeze, placeholder: "", type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], :default => true, :required => false}
]
field_params.each do |field_param|
  field_param.merge!({id: SecureRandom.hex(18)})
end

vendor_form = Itil::VendorForm.find_or_initialize_by(:name => "Default Vendor Form".freeze)
if vendor_form.new_record?
  begin
    vendor_form.fields = account.cloned_account? ? [] : field_params
    vendor_form.save!
  rescue => e
    NewRelic::Agent.notice_error(e, custom_params: { description: "Error occurred while creating vendor form for account id: #{account.id}", form_errors: vendor_form.to_s })
  end
end

