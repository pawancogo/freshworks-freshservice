account = Account.current

begin
  onboarding_form = account.employee_onboarding_form || account.build_employee_onboarding_form(name: 'Employee Onboarding Form'.freeze, fields: [])
  if onboarding_form.new_record?
    onboarding_form.save!
  end
rescue => e
  form_errors = onboarding_form ? onboarding_form.errors.messages : nil
  NewRelic::Agent.notice_error(e, custom_params: { description: "Error occurred while creating Emp Onboarding form for ACC ID = #{account.id}", form_errors: form_errors.to_s })
end
