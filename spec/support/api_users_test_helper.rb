['contact_fields_helper.rb', 'group_helper.rb'].each { |file| require "#{Rails.root}/spec/support/#{file}" }
module ApiUsersTestHelper
  include GroupHelper
  include ContactFieldsHelper
  # Patterns
  def contact_pattern(expected_output = {}, ignore_extra_keys = true, contact)
    expected_custom_field = (expected_output[:custom_fields] && ignore_extra_keys) ? expected_output[:custom_fields].ignore_extra_keys! : expected_output[:custom_fields]
    custom_field = contact.custom_field.map { |k, v| [CustomFieldDecorator.display_name(k), v] }.to_h
    contact_custom_field = (custom_field && ignore_extra_keys) ? custom_field.ignore_extra_keys! : custom_field
    result = {
      address: expected_output[:address] || contact.address,
      can_see_all_tickets_from_associated_departments: expected_output[:can_see_all_tickets_from_associated_departments] || contact.department_head,
      background_information: expected_output[:background_information] || contact.description,
      primary_email: expected_output[:email] || contact.email,
      id: Integer,
      job_title: expected_output[:job_title] || contact.job_title,
      language: expected_output[:language] || contact.language,
      mobile_phone_number: expected_output[:mobile_phone_number] || contact.mobile,
      first_name: expected_output[:first_name] || contact.first_name,
      last_name: expected_output[:last_name] || contact.last_name,
      work_phone_number: expected_output[:work_phone_number] || contact.phone,
      time_zone: expected_output[:time_zone] || contact.time_zone,
      time_format: expected_output[:time_format] || contact.time_format,
      custom_fields:  expected_custom_field || contact_custom_field,
      location_id: expected_output[:location_id] || contact.location_id,
      location_name: expected_output[:location_name] || contact.location&.name,
      reporting_manager_id: expected_output[:reporting_manager_id] || contact.reporting_manager_id,
      active: !(expected_output[:deleted] || contact.deleted),
      has_logged_in: expected_output[:active] || contact.active,
      external_id: expected_output[:external_id] || contact.external_id,
      created_at: expected_output[:created_at] || contact.created_at,
      updated_at: expected_output[:updated_at] || contact.updated_at,
      is_agent: expected_output[:is_agent] || contact.agent?,
      vip_user: expected_output[:vip_user] || contact.vip_user,
      can_see_all_changes_from_associated_departments: expected_output[:can_see_all_changes_from_associated_departments] || contact.change_department_head
    }

    result.merge!(
      secondary_emails: expected_output[:secondary_emails] ||
      contact.user_emails.where(primary_role: false).map(&:email)
    )
    result.merge!(
      department_ids: expected_output[:department_ids] || contact.department_ids
    )
    result.merge!(
      department_names: expected_output[:department_names] || contact.get_department_names
    )
    result.merge!(work_schedule_id: expected_output[:work_schedule_id] || contact.work_schedule_id) if Account.current.workload_management_enabled?
    result
  end

  def deleted_contact_pattern(expected_output = {}, contact)
    contact_pattern(expected_output, contact).merge(deleted: (expected_output[:deleted] || contact.deleted).to_s.to_bool)
  end

  def unique_external_id_contact_pattern(expected_output = {}, contact)
    contact_pattern(expected_output, contact).merge!(unique_external_id: expected_output[:unique_external_id] || contact.unique_external_id)
  end

  def deleted_unique_external_id_contact_pattern(expected_output = {}, contact)
    deleted_contact_pattern(expected_output, contact).merge!(unique_external_id: expected_output[:unique_external_id] || contact.unique_external_id)
  end

  def contact_pattern_with_workload(expected_output = {}, contact)
    contact_pattern(expected_output, contact).merge(business_calendar_id: contact.business_calendar_id)
  end

  def make_agent_pattern(expected_output = {}, agent_user)
    agent = agent_user.agent
    agent_pattern = {
      available_since: agent.active_since,
      available: agent.available,
      created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
      id: Integer,
      occasional: expected_output[:occasional] || agent.occasional,
      signature: expected_output[:signature] || agent.signature_html,
      ticket_scope: expected_output[:ticket_scope] || agent.ticket_permission,
      updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
      role_ids: expected_output[:role_ids] || agent_user.role_ids,
      group_ids: expected_output[:group_ids] || agent.group_ids
    }
    {
      active: agent_user.active,
      created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
      email: agent_user.email,
      job_title: agent_user.job_title,
      language: agent_user.language,
      last_login_at: agent_user.last_login_at,
      mobile: agent_user.mobile,
      name: agent_user.name,
      phone: agent_user.phone,
      time_zone: agent_user.time_zone,
      updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
      agent: agent_pattern
    }
  end

  def index_contact_pattern(contact)
    keys = [
      :avatar, :tags, :other_emails, :deleted,
      :other_companies, :view_all_tickets
    ]
    keys -= [:deleted] if contact.deleted
    contact_pattern(contact).except(*keys)
  end

  def index_contact_pattern_with_unique_external_id(contact)
    keys = [:avatar, :tags, :other_emails, :deleted]
    keys -= [:deleted] if contact.deleted
    unique_external_id_contact_pattern(contact).except(*keys)
  end

  def v1_contact_payload
    { user: v1_contact_params }.to_json
  end

  def v2_contact_payload
    v2_contact_params.to_json
  end

  def v2_multipart_payload
    {
      name: Faker::Name.name,
      email: Faker::Internet.email,
      avatar: Rack::Test::UploadedFile.new(Rails.root.join('spec/fixtures/files/image33kb.jpg'), 'image/jpg')
    }
  end

  def v1_contact_update_payload
    { user: v1_contact_params.except(:name, :email) }.to_json
  end

  def v2_contact_update_payload
    v2_contact_params.except(:name, :email).to_json
  end

  # private
  def v1_contact_params
    comp  = Company.first || create_company
    {
      name: Faker::Lorem.characters(number: 10), address: Faker::Lorem.characters(number: 10), phone: '1234567890',
      mobile: '1234567891', description: Faker::Lorem.characters(number: 20), email: Faker::Internet.email,  job_title: Faker::Lorem.characters(number: 10),
      language: 'en', time_zone: 'Chennai', company_id: comp.id
    }
  end

  def v2_contact_params
    comp  = create_company
    {
      name: Faker::Lorem.characters(number: 10), address: Faker::Lorem.characters(number: 10),  phone: '1234567892',
      mobile: '1234567893', description: Faker::Lorem.characters(number: 20), email: Faker::Internet.email,  job_title: Faker::Lorem.characters(number: 10),
      language: 'en', time_zone: 'Chennai', company_id: comp.id
    }
  end

  def other_emails_for_test(contact)
    contact.user_emails.reject(&:primary_role).map(&:email)
  end

  def add_user_email(contact, email, options = {})
    params = { email: email }
    params.merge!(options) if options.any?
    u = UserEmail.new(params)
    u.user_id =  contact.id
    u.save
  end

  def get_other_companies(contact)
    other_companies = []
    contact.user_companies.where(default: false).each do |company|
      other_companies << {
        company_id: company.company_id,
        view_all_tickets: company.client_manager
      }
    end
    other_companies
  end

  def get_client_manager(contact)
    default_company = get_default_company(contact)
    default_company ? default_company.client_manager : nil
  end

  def get_company_id(contact)
    default_company = get_default_company(contact)
    default_company ? default_company.company_id : nil
  end

  def get_default_company(contact)
    contact.user_companies.find_by(default: true)
  end
end
