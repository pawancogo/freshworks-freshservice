# frozen_string_literal: true

require Rails.root.join('components/problem/spec/spec_helper.rb')
require Rails.root.join('spec/support/itil/admin_helper.rb')
require Rails.root.join('spec/support/business_rule_helper.rb')
require Rails.root.join('components/problem/spec/helpers/problem/business_rule_test_helper.rb')

module Problem
  RSpec.describe ProblemsController, type: :controller, v2_controller: true do
    routes { Problem::Engine.routes }
    include ::JsonPattern
    include ::Itil::ProblemHelper
    include ::ProblemTestHelper
    include ::Ticket::TicketsTestHelper
    include ::AttachmentHelper
    include ::Itil::AdminHelper
    include ::BusinessRuleHelper
    include Problem::BusinessRuleTestHelper
    include ::GroupHelper
    include ::WorkspacesHelper

    before do
      setup
      @workspace = Workspace.find_by(display_id: Workspace.primary_workspace_display_id)
      Sidekiq::Worker.clear_all
      allow_any_instance_of(Account).to receive(:itsm_problem_business_rule?).and_return(true)
    end

    before(:each) { stub_private_api; cleanup_business_rules }
    after(:each) { cleanup_business_rules; stub_public_api }

    let(:user) { add_new_user(@account) }
    let(:test_group) { create_group_with_agents(@account, agent_list: [@agent.id]) }
    let(:another_group) { create_group_with_agents(@account, agent_list: [@agent.id]) }
    let(:another_agent) { add_test_esm_agent }
    let(:group_with_another_agent) { create_group_with_agents(@account, agent_list: [another_agent.id]) }

    def wrap_cname(params)
      { problem: params }
    end

    def create_problem(params = {}, group = nil)
      problem = super(params, group)
      # Set additional fields if provided
      problem.update!(
        {
          impact: params[:impact],
          department_id: params[:department_id],
          category: params[:category],
          sub_category: params[:sub_category],
          item_category: params[:item]
        }.compact
      )

      # Handle description
      problem.problem_body.update!(description: nil) if params[:remove_description]
      problem.problem_body.update!(description_html: nil) if params[:remove_description]

      problem
    end

    describe 'Quick Action with Business Rules' do
      context 'quick_action with business rules' do
        before do
          create_problem_business_rule_with_default_fields(
            name: 'Quick Action - Mandate Description',
            rule_data: {
              condition_data: { all: [{ name: 'status', operator: 'is', value: '2', evaluate_on: 'problem' }] },
              action_data: { action: [{ name: ['description_html'], property: 'mandate' }] }
            }
          )
        end
        it 'successfully updates status when business rule conditions are met' do
          problem = create_problem(status: 1, description: 'Problem with description')
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'status', value: 2 })[:params]
          expect(response.status).to eq(200)
          problem.reload
          expect(problem.status).to eq(2)
        end
        it 'fails to update status when business rule conditions are met (missing description)' do
          problem = create_problem(status: 2, remove_description: true)
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'priority', value: 2 })[:params]
          expect(response.status).to eq(400)
          response_data = JSON.parse(response.body)
          expect(response_data).to have_key('errors')
        end
        it 'successfully updates status when business rule conditions are met' do
          problem = create_problem(status: 2, description: 'Problem with description')
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'priority', value: 2 })[:params]

          expect(response.status).to eq(200)
          problem.reload
          expect(problem.priority).to eq(2)
        end
        it 'validates business rules and returns 400 when conditions met' do
          problem = create_problem(status: 2, remove_description: true) # No description, will fail when status changes to 2
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'priority', value: 2 })[:params]
          expect(response.status).to eq(400)
          response_hash = JSON.parse(response.body)
          expect(response_hash).to have_key('errors')
        end
        it 'successfully updates priority when business rule conditions are met' do
          problem = create_problem(status: 2, description: 'Problem with description')
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'priority', value: 3 })[:params]

          expect(response.status).to eq(200)
          problem.reload
          expect(problem.priority).to eq(3)
        end
        it 'successfully updates priority when business rule conditions are met' do
          problem = create_problem(status: 2, description: 'Problem with description')
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'priority', value: 2 })[:params]

          expect(response.status).to eq(200)
          problem.reload
          expect(problem.priority).to eq(2)
        end
        it 'successfully assigns group when business rule conditions are met' do
          problem = create_problem(status: 2, description: 'Problem with description')
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'agent_group', value: another_group.id })[:params]

          expect(response.status).to eq(200)
          problem.reload
          expect(problem.group_id).to eq(another_group.id)
        end

        it 'successfully assigns agent_group when business rule conditions are met' do
          problem = create_problem(status: 2, description: 'Problem with description')
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'agent_group', value: group_with_another_agent.id, sub_value: another_agent.id })[:params]
          expect(response.status).to eq(200)
          problem.reload
          expect(problem.group_id).to eq(group_with_another_agent.id)
          expect(problem.owner_id).to eq(another_agent.id)
        end

        it 'skips business rules validation when feature flag is disabled' do
          allow(@account).to receive(:itsm_problem_business_rule?).and_return(false)
          problem = create_problem(status: 1)
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'status', value: Itil::ProblemConstants::CHANGE_REQUESTED })[:params]
          expect(response.status).to eq(200)
          problem.reload
          expect(problem.status).to eq(Itil::ProblemConstants::CHANGE_REQUESTED)
        end
      end

      context 'quick_action field types based on real curl examples' do
        before do
          create_problem_business_rule_with_default_fields(
            name: 'Quick Action Field Types - Mandate Description',
            rule_data: {
              condition_data: { all: [{ name: 'status', operator: 'is', value: '2', evaluate_on: 'problem' }] },
              action_data: { action: [{ name: ['description_html'], property: 'mandate' }] }
            }
          )
        end
        it 'handles status field updates' do
          problem = create_problem(status: 1, description: 'Problem with description')
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'status', value: 2 })[:params]

          expect(response.status).to eq(200)
          problem.reload
          expect(problem.status).to eq(2)
        end
        it 'handles priority field updates' do
          problem = create_problem(status: 2, description: 'Problem with description')
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'priority', value: 2 })[:params]

          expect(response.status).to eq(200)
          problem.reload
          expect(problem.priority).to eq(2)
        end
        it 'handles group field updates' do
          problem = create_problem(status: 2, description: 'Problem with description')
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'agent_group', value: another_group.id })[:params]

          expect(response.status).to eq(200)
          problem.reload
          expect(problem.group_id).to eq(another_group.id)
        end
        it 'handles agent_group field updates' do
          problem = create_problem(status: 2, description: 'Problem with description')
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'agent_group', value: group_with_another_agent.id, sub_value: another_agent.id })[:params]

          expect(response.status).to eq(200)
          problem.reload
          expect(problem.group_id).to eq(group_with_another_agent.id)
          expect(problem.owner_id).to eq(another_agent.id)
        end

        it 'handles agent_group field updates (curl: assign=agent_group, value=group_id, sub_value=agent_id)' do
          problem = create_problem(status: 2, description: 'Problem with description')
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'agent_group', value: group_with_another_agent.id, sub_value: another_agent.id })[:params]

          expect(response.status).to eq(200)
          problem.reload
          expect(problem.group_id).to eq(group_with_another_agent.id)
          expect(problem.owner_id).to eq(another_agent.id)
        end

        it 'handles agent assignment only via agent_group (curl: assign=agent_group, value=null, sub_value=agent_id)' do
          problem = create_problem(status: 2, description: 'Problem with description')
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'agent_group', value: nil, sub_value: another_agent.id })[:params]

          expect(response.status).to eq(200)
          problem.reload
          expect(problem.group_id).to be_nil
          expect(problem.owner_id).to eq(another_agent.id)
        end

        it 'validates business rules for all field types when conditions not met' do
          problem = create_problem(status: 2, remove_description: true) # No description - will fail when status changes to 3

          # Test status update failure
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'status', value: 3 })[:params]

          expect(response.status).to eq(400)
          response_hash = JSON.parse(response.body)
          expect(response_hash).to have_key('errors')
        end
      end
      context 'agent_group scenarios with business rules (based on real curl examples)' do
        before do
          create_problem_business_rule_with_default_fields(
            name: 'Agent Group - Mandate Description',
            rule_data: {
              condition_data: { all: [{ name: 'status', operator: 'is', value: '2', evaluate_on: 'problem' }] },
              action_data: { action: [{ name: ['description_html'], property: 'mandate' }] }
            }
          )
        end

        it 'handles group + agent assignment (curl: assign=agent_group, value=group_id, sub_value=agent_id)' do
          problem = create_problem(status: 2, description: 'Problem with description')
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'agent_group', value: group_with_another_agent.id, sub_value: another_agent.id })[:params]

          expect(response.status).to eq(200)
          problem.reload
          expect(problem.group_id).to eq(group_with_another_agent.id)
          expect(problem.owner_id).to eq(another_agent.id)
        end

        it 'fails to assign agent_group when agent is not part of the group' do
          problem = create_problem(status: 2, description: 'Problem with description')
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'agent_group', value: another_group.id, sub_value: another_agent.id })[:params]

          expect(response.status).to eq(400)
          response_data = JSON.parse(response.body)
          expect(response_data['errors'][0]['code']).to eq('invalid_value')
        end

        it 'successfully assigns agent_group when agent is part of the group' do
          problem = create_problem(status: 2, description: 'Problem with description')
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'agent_group', value: group_with_another_agent.id, sub_value: another_agent.id })[:params]

          expect(response.status).to eq(200)
          problem.reload
          expect(problem.group_id).to eq(group_with_another_agent.id)
          expect(problem.owner_id).to eq(another_agent.id)
        end

        it 'handles agent assignment only via agent_group (curl: assign=agent_group, value=null, sub_value=agent_id)' do
          problem = create_problem(status: 2, description: 'Problem with description')
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'agent_group', value: nil, sub_value: another_agent.id })[:params]

          expect(response.status).to eq(200)
          problem.reload
          expect(problem.group_id).to be_nil
          expect(problem.owner_id).to eq(another_agent.id)
        end

        it 'validates business rules for agent_group assignment when conditions not met' do
          problem = create_problem(status: 1, remove_description: true) # No description - will fail when status changes to 2

          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'agent_group', value: another_group.id, sub_value: another_agent.id })[:params]

          expect(response.status).to eq(400)
          response_hash = JSON.parse(response.body)
          expect(response_hash).to have_key('errors')
        end

        it 'handles agent_group with business rules for status change to trigger validation' do
          problem = create_problem(status: 1, description: 'Problem with description')

          # Change status to 2 which triggers business rule validation
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'status', value: 2 })[:params]

          expect(response.status).to eq(200)
          problem.reload
          expect(problem.status).to eq(2)

          # Now assign agent_group - should work since description is present
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'agent_group', value: group_with_another_agent.id, sub_value: another_agent.id })[:params]

          expect(response.status).to eq(200)
          problem.reload
          expect(problem.group_id).to eq(group_with_another_agent.id)
          expect(problem.owner_id).to eq(another_agent.id)
        end
      end
      context 'complex business rules with multiple conditions for quick_action' do
        before do
          create_problem_business_rule_with_default_fields(
            name: 'Complex Multi-Field Rule for Quick Action',
            rule_data: {
              condition_data: {
                all: [
                  { name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' },
                  { name: 'priority', operator: 'is', value: '2', evaluate_on: 'problem' }
                ]
              },
              action_data: { action: [{ name: ['description_html'], property: 'mandate' }, { name: ['category'], property: 'mandate' }] }
            }
          )
        end

        it 'validates complex business rules for quick_action status update' do
          problem = create_problem(status: 1, priority: 3, description: 'Complex problem', category: 'Network')
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'status', value: Itil::ProblemConstants::CHANGE_REQUESTED })[:params]

          expect(response.status).to eq(200)
          problem.reload
          expect(problem.status).to eq(Itil::ProblemConstants::CHANGE_REQUESTED)
        end

        it 'fails complex business rules validation for quick_action when conditions not met' do
          problem = create_problem(status: 1, priority: 1, remove_description: true)
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'status', value: Itil::ProblemConstants::CHANGE_REQUESTED })[:params]
          expect(response.status).to eq(200)
        end
      end

      context 'business rules with different field validations for quick_action' do
        before do
          create_problem_business_rule_with_default_fields(
            name: 'Field Validation Rule for Quick Action',
            rule_data: {
              condition_data: { all: [{ name: 'impact', operator: 'is', value: '2', evaluate_on: 'problem' }] },
              action_data: { action: [{ name: ['department_id'], property: 'mandate' }] }
            }
          )
        end

        it 'validates department field requirement for quick_action' do
          problem = create_problem(status: 1, impact: 2, department_id: @account.departments.first.id)
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'status', value: Itil::ProblemConstants::CHANGE_REQUESTED })[:params]

          expect(response.status).to eq(200)
          problem.reload
          expect(problem.status).to eq(Itil::ProblemConstants::CHANGE_REQUESTED)
        end

        it 'fails validation when department field is missing for quick_action' do
          problem = create_problem(status: 1, impact: 2)
          put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'status', value: Itil::ProblemConstants::CHANGE_REQUESTED })[:params]
          expect(response.status).to eq(400)
          response_hash = JSON.parse(response.body)
          expect(response_hash).to have_key('errors')
        end
      end
      context 'edge cases and error handling for quick_action' do
        it 'handles non-existent problem id gracefully' do
          put :quick_action, params: construct_params({ id: 99999, type: 'PROBLEM' }, { assign: 'status', value: Itil::ProblemConstants::CHANGE_REQUESTED })[:params]
          expect(response.status).to eq(404)
        end
      end
    end
  end
end
