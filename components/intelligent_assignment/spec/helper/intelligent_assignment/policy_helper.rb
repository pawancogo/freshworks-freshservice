# frozen_string_literal: true
module IntelligentAssignment
  module PolicyHelper
    def create_assignment_policy(params = {})
      assignment_policy = FactoryBot.build(:assignment_policy, params)
      assignment_policy.save(validate: false)
      assignment_policy
    end

    def assignment_policy_parameter(params = {})
      {
        name: params[:name] || Faker::Lorem.characters(number: 10),
        description: params[:description] || Faker::Lorem.sentence,
        data: params[:data] ||
          {
            "assignment_config":{
                "availability": true,
                "load_score": 70,
                "skill_score": 30
            },
          conditions: params[:conditions] || {
            all: [
              {
                "name": 'priority',
                "value": '4',
                "operator": 'is',
                "evaluate_on": params[:module_type] || 'ticket'
              }
            ]
          }
        },
        active: params.fetch(:active, true),
        module_type: params[:module_type] || 'ticket',
        workspace_id: params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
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
end
