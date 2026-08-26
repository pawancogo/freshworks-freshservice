# frozen_string_literal: true
def get_dummy_requester(size = 1, options = {})
  requesters = size.times.map do
    add_new_user(@account, {
        first_name: Faker::Name.name,
        last_name: Faker::Name.name,
        email: options[:email] || Faker::Internet.email,
        job_title: Faker::Name.prefix,
        phone: options[:phone] || Faker::PhoneNumber.phone_number,
        mobile: Faker::PhoneNumber.cell_phone,
        reporting_manager_id: options[:reporting_manager_id],
        vip_user: true,
        time_format: '12h',
        address: Faker::Address.street_address,
        description: Faker::Lorem.characters(number: 20),
        active: 1})
  end
  requesters.index_by { |requester| requester.id.to_s }
end

def mock_requester_hypertail_response(requester_hash, action, options = {})
  {
      links: [],
      data: requester_hash.size.times.map { random_requester_data(requester_hash[requester_hash.keys.first], action, options[:update], options[:associated_object]) }
  }
end

def random_user_field_response(action, changes = nil)
  changes ||= { "label":[ 'Test_field2', 'Test_field2 23' ], "user_field_group_id": [@user_field_group1.id,  @user_field_group2.id] }
  {
    "actor": { "type": '0', "id": @agent.id, "name": @agent.name },
    "timestamp": 3.days.ago.to_f,
    "action": action,
    "ip_address": random_ip,
    "content": {
      "type": 'contact_field',
      "properties": {
        "id": '1',
        "label": Faker::Name.name,
        "default": [true, false].sample
      },
      "changes": changes
    }
  }
end

def random_user_field_group_response(action, changes = nil)
  changes ||= {
    "label": %w[Testfshaksjasas12 Testfshaksjasas],
    "visibility": [ nil, 'specific_admins' ],
    "view_access_roles": {
      "add": [ { "id": 3, "name": 'IT Supervisor' } ],
      "remove": [ { "id": 3, "name": 'IT Agent' } ],
      "invalid_hash": []
    },
    "edit_access_roles": {
      "add": [ { "id": 3, "name": 'IT Supervisor' } ],
      "remove": [ { "id": 3, "name": 'IT Agent' } ],
      "invalid_hash": []
    },
    "invalid_hash": { "invalid_hash": [] }
  }
  {
    "actor": { "type": '0', "id": @agent.id, "name": @agent.name },
    "timestamp": 3.days.ago.to_f,
    "action": action,
    "ip_address": random_ip,
    "content": {
      "type": 'contact_field',
      "properties": {
        "id": '1',
        "label": Faker::Name.name,
        "default": [true, false].sample
      },
      "changes": changes
    }
  }
end

def get_requester_custom_fields_hash
  {
      custom_fields: [ { name: 'cf_org_custom_text', column: 'cf_str01', label: 'Org Custom Text', value: 'custom text xxx', type: 'text' },
                       { name: 'cf_org_custom_paragraph', column: 'cf_text01', label: 'Org Custom Paragraph', value: 'custom para xxx', type: 'paragraph' },
                       { name: 'cf_org_custom_checkbox', column: 'cf_boolean01', label: 'Org Custom Checkbox', value: true, type: 'checkbox' },
                       { name: 'cf_org_custom_number', column: 'cf_int01', label: 'Org Custom Number', value: 12376, type: 'number' },
                       { name: 'cf_org_custom_dropdown', column: 'cf_str02', label: 'Org Custom Dropdown', value: 'Third Custom Choice', type: 'dropdown' },
                       { name: 'cf_org_custom_date', column: 'cf_date01', label: 'Org Custom Date', value: '2023-01-25T00:00:00Z', type: 'date' },
                       { name: 'cf_org_custom_phone_number', column: 'cf_str03', label: 'Org Custom Phone Number', value: '9087654323', type: 'phone_number' },
                       { name: 'cf_org_custom_url', column: 'cf_text02', label: 'Org Custom URL', value: 'https://www.freshservice.com', type: 'url' }
      ]
  }
end

def get_requester_cf_with_cgi_values_hash
  {
      custom_fields: [ { name: 'cf_org_custom_text', column: 'cf_str01', label: 'Org Custom Text', value: '<script>alert(1)</script>', type: 'text' },
                       { name: 'cf_org_custom_paragraph', column: 'cf_text01', label: 'Org Custom Paragraph', value: '<script>alert(1)</script>', type: 'paragraph' },
                       { name: 'cf_org_custom_phone_number', column: 'cf_str03', label: 'Org Custom Phone Number', value: '<script>alert(1)</script>', type: 'phone_number' }
      ]
  }
end

private

def random_requester_data(requester, action, update, associated_object)
  {
      actor: { type: '0', id: '3' },
      action: action,
      timestamp: 3.days.ago.to_f,
      content: {
          type: 'user',
          properties: mock_properties(requester, associated_object),
          changes: random_requester_changes(requester, action, update, associated_object),
          associations: {
              reporting_manager: mock_reporting_manager_name(associated_object),
              location: location_name(associated_object),
              journey_request: journey_title(associated_object),
          }
      }
  }
end

def mock_properties(requester, associated_object)
  properties = {
      id: requester.id.to_s,
      first_name: requester.first_name,
      last_name: requester.last_name,
      name: requester.name,
      email: requester.email,
      emails: associated_object.is_a?(Hash) ? associated_object.fetch(:emails, [requester.email]) : [requester.email],
      ip_address: random_ip,
      actor: { name: 'System' }
  }
  [:job_title, :phone, :mobile, :time_zone, :time_format, :time_format, :language, :department_names, :department_head, :change_department_head, :vip_user, :reporting_manager_id, :address, :description, :custom_fields].each do |attribute|
    properties[attribute] = fetch_attribute_value(associated_object, attribute)
  end
  return properties
end

def fetch_attribute_value(associated_object, attribute)
  return associated_object.is_a?(Hash) ? associated_object.fetch(attribute, nil) : nil
end

def random_requester_changes(requester, action, update, associated_object)
  case action
  when 'create'
    return { }
  when 'update'
    case update
    when 'name_change'
      {
          first_name: [ requester.first_name, associated_object[:first_name] ],
          last_name: [ requester.last_name, associated_object[:last_name] ]
      }
    when 'department_head'
      {
          department_head: [ false, true ]
      }
    when 'department_head_reverse'
      {
          department_head: [ true, false ]
      }
    when 'change_department_head'
      {
          change_department_head: [ false, true ]
      }
    when 'change_department_head_reverse'
      {
          change_department_head: [ true, false ]
      }
    when 'first_name_change'
      {
          first_name: [ requester.first_name, associated_object[:first_name] ]
      }
    when 'last_name_change'
      {
          last_name: [ requester.last_name, associated_object[:last_name] ]
      }
    when 'title_update'
      {
          job_title: [ associated_object[:old_job_title], associated_object[:job_title] ]
      }
    when 'work_phone_update'
      {
          phone: [ associated_object[:old_phone], associated_object[:phone] ]
      }
    when 'mobile_phone_update'
      {
          mobile: [ associated_object[:old_mobile], associated_object[:mobile] ]
      }
    when 'mark_as_vip_update'
      {
          vip_user: [ associated_object[:old_vip_user], associated_object[:vip_user] ]
      }
    when 'address_update'
      {
          address: [ associated_object[:old_address], associated_object[:address] ]
      }
    when 'language_update'
      {
          language: [ requester.language, associated_object[:language] ]
      }
    when 'language_nil_update'
      {
        language: [ nil, associated_object[:language] ]
      }
    when 'location_update'
      {
          location_id: [ associated_object[:old_location_id], associated_object[:location_id] ]
      }
    when 'time_zone_update'
      {
          time_zone: [ requester.time_zone, associated_object[:time_zone] ]
      }
    when 'time_format_update'
      {
          text_uc01: [ { user_preferences: associated_object[:old_time_format]}, { user_preferences: associated_object[:new_time_format]} ]
      }
    when 'description_change'
      {
          description: [ associated_object[:old_description], associated_object[:description] ]
      }
    when 'reporting_manager_update'
      {
          reporting_manager_id: [ associated_object[:old_reporting_manager_id], associated_object[:reporting_manager_id] ]
      }
    when 'email_change'
      {
          email: [ requester.email, associated_object[:email] ]
      }
    when 'emails_added_change'
      {
          emails: { added: [associated_object[:emails]] }
      }
    when 'emails_removed_change'
      {
          emails: { removed: [associated_object[:emails]] }
      }
    when 'forget_with_last_name'
      {
          first_name: [ requester.first_name, associated_object[:first_name]],
          last_name: [ requester.last_name, associated_object[:last_name]],
          email: [ requester.email, associated_object[:email]],
          forgotten: [ false, true ]
      }
    when 'forget_without_last_name'
      {
          first_name: [ requester.first_name, associated_object[:first_name]],
          email: [ requester.email, associated_object[:email]],
          forgotten: [ false, true ]
      }
    when 'forget_without_email'
      {
          first_name: [ requester.first_name, associated_object[:first_name]],
          last_name: [ requester.last_name, associated_object[:last_name]],
          forgotten: [ false, true ]
      }
    when 'opt_in_for_analytics'
      {
          opt_in_for_analytics: true
      }
    when 'opt_out_of_analytics'
      {
          opt_out_of_analytics: true
      }
    when 'department_add_change'
      {
          department: { add: [ { name: associated_object[:department]} ] }
      }
    when 'department_remove_change'
      {
          department: { remove: [ { name: associated_object[:department]} ] }
      }
    when 'department_multi_add_change'
      {
          department: { add: [ { name: associated_object[:department] }, { name: associated_object[:sec_department] } ] }
      }
    when 'department_multi_remove_change'
      {
          department: { remove: [ { name: associated_object[:department] }, { name: associated_object[:sec_department] } ] }
      }
    when 'requester_group_add_change'
      {
          requester_groups: { add: [ { name: associated_object[:requester_group_name]} ] }
      }
    when 'requester_group_remove_change'
      {
          requester_groups: { remove: [ { name: associated_object[:requester_group_name]} ] }
      }
    when 'assumed_agent'
      {
          assumed_agent: [ requester.name, associated_object[:name] ]
      }
    when 'reverted_agent'
      {
          reverted_agent: [ requester.name, associated_object[:name] ]
      }
    when 'convert_to_agent'
      {
          helpdesk_agent: [ false, true ]
      }
    when 'convert_to_requester'
      {
          helpdesk_agent: [ true, false ]
      }
    when 'custom_fields'
      {
          custom_fields: { associated_object[:cf_column_name] => [ associated_object[:cf_change][0], associated_object[:cf_change][1] ] }
      }
    when 'deactivated_requester'
      {
          deactivated: true
      }
    when 'reactivated_requester'
      {
          reactivated: true
      }
    end
  end
end

def mock_reporting_manager_name(associated_object)
  if associated_object.is_a?(Hash) && associated_object[:reporting_manager_first_name].present?
    manager_name = { first_name: associated_object.fetch(:reporting_manager_first_name, nil) }
    manager_name[:last_name] = associated_object.fetch(:reporting_manager_last_name, nil) if associated_object.fetch(:reporting_manager_last_name, nil).present?
    return manager_name
  else
    {}
  end
end

def location_name(associated_object = {})
  return (associated_object.is_a?(Hash) && associated_object[:location_name].present?) ? { name: associated_object.fetch(:location_name, nil) } : {}
end

def journey_title(associated_object)
  return (associated_object.is_a?(Hash) && associated_object[:journey_request_title].present?) ? { title: associated_object.fetch(:journey_request_title, nil) } : {}
end

def random_ip
  IPAddr.new(rand(2**32), Socket::AF_INET).to_s
end
