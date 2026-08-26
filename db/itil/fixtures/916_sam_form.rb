account = Account.current
begin
  field_params = Itil::SoftwareDefaultFields.get_default_fields
  sam_form = account.cmdb_application_form || account.build_cmdb_application_form(fields: account.cloned_account? ? []: field_params)
  sam_form.name = 'Default Software Form'.freeze
  sam_form.module_id = FormService::Constants::FORM_MODULES[:cmdb_application]
  sam_form.save! if sam_form.new_record?
rescue => e
  error_msg = sam_form ? sam_form.errors.messages : e.message
  NewRelic::Agent.notice_error(e, custom_params: { description: "Error occurred while creating sam form for account id: #{account.id}", error: error_msg.to_s })
end
