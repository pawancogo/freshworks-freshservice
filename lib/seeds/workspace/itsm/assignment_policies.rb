# frozen_string_literal: true
module Seeds
  module Workspace
    module Itsm
      class AssignmentPolicies < Seeds::BaseFixture
        attr_reader :workspace_id

        def initialize(workspace_id: current_workspace.display_id)
          @workspace_id = workspace_id
        end

        def seed
          template_type = Current.workspace_creation_seeding[:template_type]
          send("seed_#{template_type}_workspace_assignment_policies", template_type) if !current_workspace.cloned_workspace? && ::Account.current.route_iq_enabled?
        end

        private

        def seed_all_purpose_workspace_assignment_policies(template_type)
          construct_policy_params_and_build(template_type)
        end

        def seed_hr_workspace_assignment_policies(template_type)
          construct_policy_params_and_build(template_type)
        end

        def seed_facilities_workspace_assignment_policies(template_type)
          construct_policy_params_and_build(template_type)
        end

        def seed_legal_workspace_assignment_policies(template_type)
          construct_policy_params_and_build(template_type)
        end

        def seed_finance_workspace_assignment_policies(template_type)
          construct_policy_params_and_build(template_type)
        end

        def seed_blank_template_workspace_assignment_policies(template_type)
          construct_policy_params_and_build(template_type)
        end

        def seed_it_workspace_assignment_policies(template_type)
          default_it_policies.each do |policy_attrs|
            build_policy(**policy_attrs)
          end
        end

        def default_it_policies
          [
            {
              name: 'Default Assignment Policy for Ticket',
              description: 'This is the Default Assignment Policy for Ticket',
              ticket_type: TicketConstants::INCIDENT,
              availability: true,
              load_score: 100,
              skill_score: 0
            },
            {
              name: 'Default Assignment Policy for ServiceRequest',
              description: 'This is the Default Assignment Policy for ServiceRequest',
              ticket_type: TicketConstants::SERVICE_REQUEST,
              availability: false,
              load_score: 100,
              skill_score: 0
            },
            {
              name: 'Default Assignment Policy for Major Ticket',
              description: 'This is the Default Assignment Policy for Major Ticket',
              ticket_type: TicketConstants::MAJOR_INCIDENT,
              availability: true,
              load_score: 0,
              skill_score: 100
            }
          ]
        end

        def construct_policy_params_and_build(template_type)
          request_type = Current.workspace_creation_seeding&.dig(:selected_request_type) || ::Workspace::TEMPLATE_DEFAULT_REQUEST_TYPES[template_type.to_sym]
          build_policy(
            name: "Default Assignment Policy for #{request_type}",
            description: "This is the Default Assignment Policy for #{request_type}",
            ticket_type: request_type,
            availability: true,
            load_score: 100,
            skill_score: 0
          )
        end

        def build_policy(name:, description:, ticket_type:, availability:, load_score:, skill_score:)
          IntelligentAssignment::Policy.seed(:account_id, :name, :workspace_id) do |policy|
            policy.account_id = current_account.id
            policy.name = name
            policy.description = description
            policy.active = false
            policy.data = {
              assignment_config: {
                availability: availability,
                load_score: load_score,
                skill_score: skill_score
              },
              conditions: {
                all: [
                  {
                    name: 'ticket_type',
                    operator: 'is',
                    value: ticket_type,
                    evaluate_on: 'ticket'
                  }
                ]
              }
            }.with_indifferent_access
            policy.module_type = :ticket
            policy.workspace_id = workspace_id
          end
        end
      end
    end
  end
end
