# frozen_string_literal: true
def get_agents_proxy(size = 1, options = {})
  agents = size.times.map do
    add_agent_to_account(@account, {
                           first_name: Faker::Name.name,
                           last_name: Faker::Name.name,
                           email: Faker::Internet.email,
                           job_title: Faker::Name.prefix,
                           phone: Faker::PhoneNumber.phone_number,
                           mobile: Faker::PhoneNumber.cell_phone,
                           scoreboard_level_id: 1,
                           reporting_manager_id: agents.__id__,
                           vip_user: true,
                           api_key_enabled: false,
                           time_format: '12h',
                           address: Faker::Address.street_address,
                           description: Faker::Lorem.characters(number: 20),
                           user_roles_attributes: options[:user_roles_attributes],
    active: 1})
  end
  Hash[
    agents.map do |agent|
      [agent.id.to_s, agent]
    end
  ]
end

def get_enhanced_agents_proxy(size = 1)
  agents = size.times.map do
    add_agent_to_account(@account, {
      first_name: Faker::Name.name,
      last_name: Faker::Name.name,
      email: Faker::Internet.email,
      job_title: nil,
      phone: nil,
      mobile: nil,
      address: nil,
      vip_user: false,
      api_key_enabled: false,
      scoreboard_level_id: nil,
      reporting_manager_id: nil,
      time_format: '12TT',
      location_id: 12,
      description: nil,
      active: 1})
  end
  Hash[
    agents.index_by do |agent|
      [agent.id.to_s, agent]
    end
  ]
end
def get_enhanced_agents_proxy_safe(size = 1)
  agents = size.times.map do
    add_agent_to_account(@account, {
      first_name: Faker::Name.name,
      last_name: Faker::Name.name,
      email: Faker::Internet.email,
      job_title: nil,
      phone: nil,
      mobile: nil,
      address: nil,
      vip_user: false,
      api_key_enabled: false,
      reporting_manager_id: nil,
      scoreboard_level_id: 100,
      location_id: 100,
      description: nil,
      active: 1})
  end
  Hash[
    agents.index_by do |agent|
      [agent.id.to_s, agent]
    end
  ]
end
def mock_enhanced_agent_response_safe(agents_enhanced_proxy_safe, action, options = {})
  {
    "links": [],
    "data": agents_enhanced_proxy_safe.size.times.map { random_agent_data(agents_enhanced_proxy_safe[agents_enhanced_proxy_safe.keys.sample], action, options[:update], options[:associated_object]) }
  }
end

def get_custom_fields_hash
  {
    "custom_fields": [
      {
        "name": "cf_org_custom_text",
        "column": "cf_str01",
        "label": "Org Custom Text",
        "value": "custom text xxx",
        "type": "text"
      },
      {
        "name": "cf_org_custom_paragraph",
        "column": "cf_text01",
        "label": "Org Custom Paragraph",
        "value": "custom para xxx",
        "type": "paragraph"
      },
      {
        "name": "cf_org_custom_checkbox",
        "column": "cf_boolean01",
        "label": "Org Custom Checkbox",
        "value": true,
        "type": "checkbox"
      },
      {
        "name": "cf_org_custom_number",
        "column": "cf_int01",
        "label": "Org Custom Number",
        "value": 12376,
        "type": "number"
      },
      {
        "name": "cf_org_custom_dropdown",
        "column": "cf_str02",
        "label": "Org Custom Dropdown",
        "value": "Third Custom Choice",
        "type": "dropdown"
      },
      {
        "name": "cf_org_custom_date",
        "column": "cf_date01",
        "label": "Org Custom Date",
        "value": "2023-01-25T00:00:00Z",
        "type": "date"
      },
      {
        "name": "cf_org_custom_phone_number",
        "column": "cf_str03",
        "label": "Org Custom Phone Number",
        "value": "9087654323",
        "type": "phone_number"
      },
      {
        "name": "cf_org_custom_url",
        "column": "cf_text02",
        "label": "Org Custom URL",
        "value": "https://www.freshservice.com",
        "type": "url"
      }
    ]
  }
end

def mock_enhanced_agent_response(agents_enhanced_proxy, action, options = {})
  {
    "links": [],
    "data": agents_enhanced_proxy.size.times.map { random_agent_data(agents_enhanced_proxy[agents_enhanced_proxy.keys.sample], action, options[:update], options[:associated_object]) }
  }
end
def mock_agent_response(agents_proxy, action, options={})
  {
    "links": [],
    "data": agents_proxy.size.times.map {
      random_agent_data(agents_proxy[agents_proxy.keys.sample], action, options[:update], options[:associated_object], options[:cf_state_change_array])
    }
  }
end

private

# rubocop:disable Cop/CopDisableFinder
# rubocop:disable Metrics/CyclomaticComplexity
# rubocop:disable Metrics/PerceivedComplexity
def random_agent_data(agent, action, update, associated_object, cf_state_change_array = false)
  {
    "actor": {
      "type": "0",
      "id": "3"
    },
    "action": action,
    "timestamp": 3.days.ago.to_f,
    "content": {
      "type": "agent",
      "properties": {
        "id": agent.id.to_s,
        "first_name": agent.first_name,
        "last_name": agent.last_name,
        "name": agent.name,
        "email": agent.email,
        "scoreboard_level": associated_object.is_a?(Hash) ? associated_object.fetch(:scoreboard_level, nil) : nil,
        "ip_address": random_ip,
        "actor": {
          "name": "System"
        }
      },
      "changes": random_agent_changes(agent, action, update, associated_object, cf_state_change_array),
      "associations": {
        "user": {
          "job_title": associated_object.is_a?(Hash) ? associated_object.fetch(:job_title, nil) : nil,
          "phone": associated_object.is_a?(Hash) ? associated_object.fetch(:phone, nil) : nil,
          "mobile": associated_object.is_a?(Hash) ? associated_object.fetch(:mobile, nil) : nil,
          "time_zone": associated_object.is_a?(Hash) ? associated_object.fetch(:time_zone, nil) : nil,
          "time_format": associated_object.is_a?(Hash) ? associated_object.fetch(:time_format, nil) : nil,
          "language": associated_object.is_a?(Hash) ? associated_object.fetch(:language, nil) : nil,
          "vip_user": associated_object.is_a?(Hash) ? associated_object.fetch(:vip_user, nil) : nil,
          "api_key_enabled": associated_object.is_a?(Hash) ? associated_object.fetch(:api_key_enabled, nil) : nil,
          "location_name": associated_object.is_a?(Hash) ? associated_object.fetch(:location_name, nil) : nil,
          "department_names": associated_object.is_a?(Hash) ? associated_object.fetch(:department_names, nil) : nil,
          "can_see_all_tickets_from_associated_departments": associated_object.is_a?(Hash) ? associated_object.fetch(:can_see_all_tickets_from_associated_departments, nil) : nil,
          "reporting_manager": associated_object.is_a?(Hash) ? associated_object.fetch(:reporting_manager, nil) : nil,
          "address": associated_object.is_a?(Hash) ? associated_object.fetch(:address, nil) : nil,
          "description": associated_object.is_a?(Hash) ? associated_object.fetch(:description, nil) : nil,
          "custom_fields": associated_object.is_a?(Hash) ? associated_object.fetch(:custom_fields, nil) : nil
        },
        "skills": generate_agent_skills_associations(agent, update, associated_object)
      }
    } 
  }
end

def generate_agent_skills_associations(agent, update, associated_object)
  return [] unless associated_object.is_a?(Hash) && associated_object[:skill_ids] && %w[skills_added skills_removed skills_enabled skills_disabled].include?(update)

  associated_object[:skill_ids].map do |skill_id|
    skill_name = begin
      skill = agent.account.skills.find(skill_id)
      skill.name
    rescue ActiveRecord::RecordNotFound
      "Test Skill #{skill_id}"
    end

    {
      "id": skill_id,
      "agent_id": agent.id,
      "name": skill_name,
      "proficiency": associated_object[:proficiency] || 2
    }
  end
end

def random_agent_changes(agent, action, update, associated_object, cf_state_change_array)
  case action
  when 'create'
    return {} unless associated_object
    model_changes = { "roles": { "add": [{ 'id': associated_object[:role_id], 'name': associated_object[:role_name] }] } }
    case update
    when 'signature_html'
      model_changes.merge!({ "signature_html": [nil, associated_object[:signature_html]] })
    end
    model_changes
  when 'delete'
    { }
  when 'update'
    case update
    when 'name_change'
      {
        "first_name": [
          agent.first_name,
          associated_object[:first_name]
        ],
        "last_name": [
          agent.last_name,
          associated_object[:last_name]
        ]
      }
    when 'name_change_with_old_first_name_nil'
      {
        "first_name": [
          nil,
          associated_object[:first_name]
        ],
        "last_name": [
          agent.last_name,
          associated_object[:last_name]
        ]
      }
    when 'name_change_with_old_last_name_nil'
      {
        "first_name": [
          agent.first_name,
          associated_object[:first_name]
        ],
        "last_name": [
          nil,
          associated_object[:last_name]
        ]
      }
    when 'name_change_with_old_name_nil'
      {
        "first_name": [
          nil,
          associated_object[:first_name]
        ],
        "last_name": [
          nil,
          associated_object[:last_name]
        ]
      }
    when 'first_name_change_nil'
      {
        "last_name": [
          nil,
          associated_object[:last_name]
        ]
      }
    when 'last_name_change_nil'
      {
        "first_name": [
          nil,
          associated_object[:first_name]
        ]
      }
    when "department_change"
      {
        "department": {
          "remove": [
            {
              "id": 33,
              "name": "HR"
            }
          ],
          "add": [
            {
              "id": 32,
              "name": "Strategy, Planning, & Learning"
            }
          ]
        }
      }
    when "department_add"
      {
        "department": {
          "add": [
            {
              "id": 32,
              "name": "Finance"
            }
          ]
        }
      }
    when "no_department"
      {
        "department": {}
      }
    when "department_remove"
      {
        "department": {
          "remove": [
            {
              "id": 33,
              "name": "HR"
            }
          ]
        }
      }
    when "can_see_all_tickets_change"
      {
        "department_head": [
          false,
          true
        ]
      }
    when "can_see_all_tickets_change_reverse"
      {
        "department_head": [
          true,
          false
        ]
      }
    when 'first_name_change'
      {
          "first_name": [
              agent.first_name,
              associated_object[:first_name]
          ]
      }
    when 'last_name_change'
      {
          "last_name": [
              agent.last_name,
              associated_object[:last_name]
          ]
      }
    when 'title_update'
      {
        "job_title": [
          agent.job_title,
          associated_object[:job_title]
        ]
      }
    when 'work_phone_update'
      {
        "phone": [
          agent.phone,
          associated_object[:phone]
        ]
      }
    when 'mobile_phone_update'
      {
        "mobile": [
          agent.mobile,
          associated_object[:mobile]
        ]
      }
    when 'mark_as_vip_update'
      {
        "vip_user": [
          agent.vip_user,
          associated_object[:vip_user]
        ]
      }
    when 'api_key_enabled_update'
      {
        "api_key_enabled": [
          agent.reload.api_key_enabled,
          associated_object[:api_key_enabled]
        ]
      }
    when 'address_update'
      {
        "address": [
          agent.address,
          associated_object[:address]
        ]
      }
    when 'background_info_update'
      {
        "description": [
          agent.description,
          associated_object[:description]
        ]
      }
    when 'signature_update_summary'
      {
        "signature_html": [
          agent.signature_html,
          associated_object[:signature_html]
        ]
      }
    when 'language_update'
      {
        "language": [
          agent.language,
          associated_object[:language]
        ]
      }
    when 'language_nil_update'
      {
        "language": [ nil, associated_object[:language] ]
      }
    when 'location_update'
      {
        "location_id": [
          agent.location_id,
          associated_object[:location_id]
        ]
      }
    when 'time_zone_update'
      {
        "time_zone": [
          agent.time_zone,
          associated_object[:time_zone]
        ]
      }
    when 'time_format_update'
      {
        "text_uc01": [
          agent.user.text_uc01,
          {"user_preferences": associated_object}]
      }
    when 'level_update'
      {
        "scoreboard_level_id": [
          agent.scoreboard_level_id,
          associated_object[:scoreboard_level_id]
        ]
      }
    when 'description_change'
      {
          "description": [
              agent.description,
              associated_object[:description]
          ]
      }
    when 'reporting_manager_update'
      {
        "reporting_manager_id": [
          agent.reporting_manager_id,
          associated_object[:reporting_manager_id]
        ]
      }
    when 'email_change'
      {
        "email": [
          agent.email,
          associated_object[:email]
        ]
      }
    when 'group_association'
      {
        "groups": {
          "add": [{
            "id": associated_object.id.to_s,
            "name": associated_object.name.to_s
          }]
        }
      }
    when 'group_association_team'
      {
        "groups": {
          "add": [{
                    "id": associated_object.id.to_s,
                    "observer": true,
                    "name": associated_object.name.to_s
                  }]
        }
      }
    when 'group_modification'
      {
        "groups": {
          "update": [{
                    "id": associated_object.id.to_s,
                    "name": associated_object.name.to_s
                  }]
        }
      }
    when 'group_modification_team'
      {
        "groups": {
          "update": [{
                       "id": associated_object.id.to_s,
                       "observer": [true, true],
                       "name": associated_object.name.to_s
                     }]
        }
      }
    when 'group_disassociation'
      {
        "groups": {
          "remove": [{
            "id": associated_object.id.to_s,
            "name": associated_object.name.to_s
          }]
        }
      }
    when 'group_disassociation_team'
      {
        "groups": {
          "remove": [{
                       "id": associated_object.id.to_s,
                       "observer": true,
                       "name": associated_object.name.to_s
                     }]
        }
      }
    when 'role_association'
      {
        "roles": {
          "add": [{'id': associated_object.id.to_s, 'name': associated_object.name.to_s}]
        }
      }
    when 'role_association_with_scope_groups'
      {
        "roles": {
          "add": [{'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 2, 'group_id': 1 }]
        }
      }
    when 'role_association_with_scope'
      {
        "roles": {
          "add": [{'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 0, 'group_id': nil }]
        }
      }
    when 'role_association_with_scope_invalid_groups'
      {
        "roles": {
          "add": [{'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 0, 'group_id': 9999999 }]
        }
      }
    when 'multiple_role_association'
      {
        "roles": {
          "add": [{'id': associated_object.id.to_s, 'name': associated_object.name.to_s},
                        {'id': associated_object.id.to_s, 'name': associated_object.name.to_s},
                        {'id': associated_object.id.to_s, 'name': associated_object.name.to_s}]
        }
      }
    when 'multiple_role_association_with_scope_groups'
      {
        "roles": {
          "add": [{'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 2, 'group_id': 1},
                  {'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 2, 'group_id': 1},
                  {'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 2, 'group_id': 1}]
        }
      }
    when 'multiple_role_association_with_scope'
      {
        "roles": {
          "add": [{'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 0, 'group_id': nil},
                  {'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 0, 'group_id': nil},
                  {'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 0, 'group_id': nil}]
        }
      }
    when 'multiple_role_association_with_scope_invalid_groups'
      {
        "roles": {
          "add": [{'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 0, 'group_id': 9999999},
                  {'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 0, 'group_id': 9999999},
                  {'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 0, 'group_id': 9999999}]
        }
      }
    when 'role_disassociation'
      {
        "roles": {
          "remove": [{'id': associated_object.id.to_s, 'name': associated_object.name.to_s}]
        }
      }
    when 'role_disassociation_with_scope_groups'
      {
        "roles": {
          "remove": [{'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 2, 'group_id': 1 }]
        }
      }
    when 'role_disassociation_with_scope_invalid_groups'
      {
        "roles": {
          "remove": [{'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 0, 'group_id': 9999999 }]
        }
      }
    when 'role_disassociation_with_scope'
      {
        "roles": {
          "remove": [{'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 0, 'group_id': nil }]
        }
      }
    when 'multiple_role_disassociation'
      {
        "roles": {
          "remove": [{'id': associated_object.id.to_s, 'name': associated_object.name.to_s},
                          {'id': associated_object.id.to_s, 'name': associated_object.name.to_s},
                          {'id': associated_object.id.to_s, 'name': associated_object.name.to_s}]
        }
      }
    when 'multiple_role_disassociation_with_scope_groups'
      {
        "roles": {
          "remove": [{'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 2, 'group_id': 1},
                     {'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 2, 'group_id': 1},
                     {'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 2, 'group_id': 1}]
        }
      }
    when 'multiple_role_disassociation_with_scope'
      {
        "roles": {
          "remove": [{'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 0, 'group_id': nil},
                     {'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 0, 'group_id': nil},
                     {'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 0, 'group_id': nil}]
        }
      }
    when 'multiple_role_disassociation_with_scope_invalid_groups'
      {
        "roles": {
          "remove": [{'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 0, 'group_id': 9999999},
                     {'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 0, 'group_id': 9999999},
                     {'id': associated_object.id.to_s, 'name': associated_object.name.to_s, 'scope': 0, 'group_id': 9999999}]
        }
      }
    when 'forget'
      {
        'forget': true
      }
    when 'opt_in_for_analytics'
      {
        'opt_in_for_analytics': true
      }
    when 'opt_out_of_analytics'
      {
        'opt_out_of_analytics': true
      }
    when 'assumed_agent'
      {
          'assumed_agent': [
              agent.name,
              associated_object[:name]
          ]
      }
    when 'reverted_agent'
      {
          'reverted_agent': [
              agent.name,
              associated_object[:name]
          ]
      }
    when 'custom_fields'
      if cf_state_change_array
        {
          "custom_fields": {
            associated_object[:cf_column_name] => associated_object[:cf_change]
          }
        }
      else
        {
          "custom_fields": {
            associated_object[:cf_column_name] => [
              associated_object[:cf_change][0],
              associated_object[:cf_change][1]
            ]
          }
        }
      end
    when 'first_name_change_check'
      {
        "first_name": [
          agent.first_name,
          associated_object[:first_name]
        ],
        "name": [
          agent.name,
          associated_object[:name]
        ]
      }
    when 'occasional_change'
      {
        "occasional":[
          agent.occasional,
          associated_object[:occasional]
        ]
      }
    when 'skills_added'
      {
        "skills_added": associated_object[:skill_ids]
      }
    when 'skills_removed'
      {
        "skills_removed": associated_object[:skill_ids]
      }
    when 'skills_enabled'
      {
        "skills_enabled": associated_object[:skill_ids]
      }
    when 'skills_disabled'
      {
        "skills_disabled": associated_object[:skill_ids]
      }
    end
  end
end
# rubocop:enable Metrics/CyclomaticComplexity
# rubocop:enable Metrics/PerceivedComplexity
# rubocop:enable Cop/CopDisableFinder

def random_ip
  IPAddr.new(rand(2**32), Socket::AF_INET).to_s
end

def mock_workspace_privilege_response(action, data = nil, workspace_id = nil, leader = nil)
  data ||= action
  {
    'links': [],
    'data': workspace_privilege_data(action, data, workspace_id, leader)
  }
end

def workspace_privilege_data(action, data, workspace_id = nil, leader = nil)
  {
    'actor': {
      'name': 'System',
      'type': '0',
      'id': '3'
    },
    'timestamp': 3.days.ago.to_f,
    'object':{
      'type': 'workspace_privilege',
      'id': '73',
      'workspace_display_id': workspace_id || 1,
      'agent_id': 36
    },
    'content': {
      'type': 'workspace_privilege',
      'properties': {
        'agent_email': 'hellboy@gmail.com',
        'actor': {
          'name': 'System'
        },
        'agent_name': 'hellboy',
        'agent_scopes_adv': {
          'problem': {
            'scope': 'Global Access',
            'groups': nil
          },
          'ticket': {
            'scope': 'Global Access',
            'groups': nil
          },
          'solution': {
            'scope': 'Global Access',
            'groups': nil
          },
          'change': {
            'scope': 'Global Access',
            'groups': nil
          },
          'purchase_order': {
            'scope': 'Global Access'
          },
          'software': {
            'scope': 'Global Access'
          },
          'csat': {
            'scope': 'Global Access',
            'groups': nil
          },
          'release': {
            'scope': 'Global Access',
            'groups': nil
          },
          'asset': {
            'scope': 'Global Access',
            'groups': nil
          },
          'alerts': {
            'scope': 'Global Access'
          },
          'contract': {
            'scope': 'Global Access',
            'groups': nil
          }
        },
        'leader': workspace_privilege_leader(leader) || false,
        'user_id': 55,
        'workspace_display_id': workspace_id || 1,
        'id': 73,
        'workspace': {
          'id': workspace_id || 1,
          'logo_id': 2,
          'name': 'IT',
          'workspace_logo': nil
        },
        'ip_address': '127.0.0.1',
        'created_at': '2022-06-08T19:36:26+05:30',
        'updated_at': '2022-06-08T19:36:26+05:30',
        'agent_id': 36
      },
      'changes': workspace_privilege_content(data) || {},
    },
    'action': action,
  }
end

def workspace_privilege_leader(leader)
  case leader
  when 'leader'
    true
  end
end

def workspace_privilege_content(data)
  case data
  when 'create'
    {
      "roles":{
        "add":[{ "id":15, "name":"IT Agent", "scope":0, "group_id":nil }]
      }
    }
  when 'create_without_role'
  when 'add_role'
    {
      "roles":{
        "add":[{ "id":15, "name":"IT Agent", "scope":0, "group_id":nil }]
      }
    }
  when 'add_role_account_level'
    {
      "roles":{
        "add":[{ "id":108, "name":"Workspace Admin", "scope":0, "group_id":nil }]
      }
    }
  when 'add_role_with_groups'
    {
      "roles":{
        "add":[{ "id":108, "name":"IT Agent", "scope":2, "group_id":1 }]
      }
    }
  when 'remove_role'
    {
      "roles":{
        "remove":[{ "id":107, "name":"Change Manager", "scope":0, "group_id":nil }]
      }
    }
  when 'remove_role_with_groups'
    {
      "roles":{
        "remove":[{ "id":107, "name":"Change Manager", "scope":2, "group_id":1 }]
      }
    }
  when 'remove_role_with_differentgroups'
    {
      "roles":{
        "remove":[{ "id":107, "name":"Change Manager", "scope":2, "group_id":900000000 }]
      }
    }
  when 'remove_role_account_level'
    {
      "roles":{
        "remove":[{ "id":107, "name":"Workspace Admin", "scope":0, "group_id":nil }]
      }
    }
  when 'add_and_remove_roles'
    {
      "roles":{
        "remove":[{ "id":15, "name":"IT Agent", "scope":0, "group_id":nil }],
        "add":[{ "id":105, "name":"IT Supervisor", "scope":0, "group_id":nil }]
      }
    }
  when 'add_and_remove_roles_with_groups'
    {
      "roles":{
        "remove":[{ "id":15, "name":"IT Agent", "scope":2, "group_id":1 }],
        "add":[{ "id":105, "name":"IT Supervisor", "scope":2, "group_id":1 }]
      }
    }
  when 'add_and_remove_roles_with_differentgroups'
    {
      "roles":{
        "remove":[{ "id":15, "name":"IT Agent", "scope":2, "group_id":900000000 }],
        "add":[{ "id":105, "name":"IT Supervisor", "scope":2, "group_id":90000000 }]
      }
    }
  end
end
