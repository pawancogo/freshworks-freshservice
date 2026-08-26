# frozen_string_literal: true
account = Account.current

# It's account level fixture and hence to ensure the fixture is seeded once, primary WS check is added here.
def self.primary_ws?
  Current.workspace_creation_seeding[:workspace_id].to_i == Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
end

begin
  offboarding_form = account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if (Current.workspace_creation_seeding.nil? || primary_ws?) && account.features_included?(:offboarding) && account.employee_offboarding_form.blank?
rescue => e
  NewRelic::Agent.notice_error(e, custom_params:
    { description: "Error occurred while creating Emp Offboarding form for ACC ID = #{account.id}",
      form_errors: offboarding_form&.errors&.messages.to_s })
end
