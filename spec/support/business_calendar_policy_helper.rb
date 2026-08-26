# frozen_string_literal: true
module BusinessCalendarPolicyHelper
  include BusinessCalendarsHelper
  include WorkspaceHelper

  def create_business_calendar_policy(params = {})
    business_calendar_policy = FactoryBot.build(:business_calendar_policy, {
      name: params[:name] || Faker::Lorem.characters(number: 15),
      description: Faker::Lorem.sentence(word_count: 2),
      account_id: params[:account_id] || @account.id,
      data: params[:data],
      workspace_id: params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id,
      module_type: params[:module_type],
      position: params[:position] || @account.business_calendar_policies.maximum(:position).to_i + 1,
      business_calendar_id: params[:business_calendar_id] || create_business_calendar({ workspace_id: params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id }).id
    })
    business_calendar_policy.save(validate: false)
    business_calendar_policy
  end

  def business_calendar_policy_param(params = {})
    {
      name: params[:name] || Faker::Lorem.characters(number: 10),
      description: params[:description] || Faker::Lorem.sentence,
      data: {
        conditions: (params[:conditions] || {
          all: [
            {
              "name": 'priority',
              "value": '4',
              "operator": 'is',
              "evaluate_on": params[:module_type] || 'ticket'
            }
          ]
        })
      },
      module_type: params[:module_type] || 'ticket',
      workspace_id: params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id,
      business_calendar_id: params[:business_calendar_id] || create_business_calendar({ workspace_id: params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id }).id,
    }
  end

  def invert_position(policies)
    hash = {}
    i, j = 0, policies.length - 1
    while i < j
      hash[policies[i].id] = policies[j].position
      hash[policies[j].id] = policies[i].position
      i += 1
      j -= 1
    end
    hash
  end
end
