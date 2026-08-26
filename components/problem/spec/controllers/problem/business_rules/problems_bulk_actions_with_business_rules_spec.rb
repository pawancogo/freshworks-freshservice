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
          item: params[:item]
        }.compact
      )

      # Handle description
      problem.problem_body.update!(description_html: nil) if params[:remove_description]
      problem
    end

    describe 'Bulk Actions with Business Rules - pick_up, assign_multiple' do
      context 'pick_up action with business rules' do
        before do
          create_problem_business_rule_with_default_fields(
            name: 'Pick Up - Mandate Description',
            rule_data: {
              condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] },
              action_data: { action: [{ name: ['description_html'], property: 'mandate' }] }
            }
          )
        end

        it 'successfully picks up problem when business rule conditions are met' do
          problem = create_problem(status: 1, description: 'Problem 1 with description')
          put :pick_up, params: construct_params({ ids: [problem.display_id], type: 'PROBLEM' })[:params]
          expect(response.status).to eq(204)
          problem.reload
          expect(problem.owner_id).to eq(@agent.id)
        end

        it 'fails to pick up problem when business rule conditions are not met (missing description)' do
          problem = create_problem(status: 1, remove_description: true)
          put :pick_up, params: construct_params({ ids: [problem.display_id], type: 'PROBLEM' })[:params]

          expect(response.status).to eq(207)
          response_data = JSON.parse(response.body)
          expect(response_data['errors'][0]['code']).to eq('violated_business_rules')
          expect(response_data['errors'][0]['ids']).to include(problem.display_id)
        end

        it 'handles pick_up with multiple problems (curl: ids=[162,159])' do
          problem1 = create_problem(status: 1, description: 'Problem 1 with description')
          problem2 = create_problem(status: 1, description: 'Problem 2 with description')
          put :pick_up, params: construct_params({ ids: [problem1.display_id, problem2.display_id], type: 'PROBLEM' })[:params]

          expect(response.status).to eq(204)
          problem1.reload
          problem2.reload
          expect(problem1.owner_id).to eq(@agent.id)
          expect(problem2.owner_id).to eq(@agent.id)
        end

        it 'validates business rules and returns 207 with failed items when conditions not met' do
          problem = create_problem(status: 1, remove_description: true) # No description
          put :pick_up, params: construct_params({ ids: [problem.display_id], type: 'PROBLEM' })[:params]

          expect(response.status).to eq(207)
          response_hash = JSON.parse(response.body)
          expect(response_hash['errors']).to be_present
          expect(response_hash['errors'][0]['ids']).to include(problem.display_id)
          expect(response_hash['errors'][0]['code']).to eq('violated_business_rules')
          expect(response_hash['errors'][0]['message']).to be_present
        end

        it 'handles multiple problems with mixed business rule validation results' do
          problem1 = create_problem(status: 1, description: 'Problem 1 with description')
          problem2 = create_problem(status: 1, remove_description: true) # No description - should fail
          problem3 = create_problem(status: 2, description: 'Problem 3 with description') # Different status - should pass

          put :pick_up, params: construct_params({ ids: [problem1.display_id, problem2.display_id, problem3.display_id], type: 'PROBLEM' })[:params]

          expect(response.status).to eq(207)
          response_hash = JSON.parse(response.body)
          expect(response_hash['errors']).to be_present
          expect(response_hash['errors'][0]['ids']).to include(problem2.display_id)
          expect(response_hash['errors'][0]['ids']).not_to include(problem1.display_id)
          expect(response_hash['errors'][0]['ids']).not_to include(problem3.display_id)
        end

        it 'skips business rules validation when feature flag is disabled' do
          allow(Account.current).to receive(:itsm_problem_business_rule?).and_return(false)
          problem = create_problem(status: 1)
          put :pick_up, params: construct_params({ ids: [problem.display_id], type: 'PROBLEM' })[:params]
          expect(response.status).to eq(204)
          problem.reload
          expect(problem.owner_id).to eq(@agent.id)
        end
      end

      context 'assign_multiple action with business rules' do
        before do
          create_problem_business_rule_with_default_fields(
            name: 'Assign Multiple - Unmandate Description',
            rule_data: {
              condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] },
              action_data: { action: [{ name: ['description_html'], property: 'unmandate' }] }
            }
          )
        end

        it 'successfully assigns problems when business rule conditions are met' do
          problem = create_problem(status: 1, priority: 2, remove_description: true)
          put :assign_multiple, params: construct_params({ ids: [problem.display_id], type: 'PROBLEM', owner_id: another_agent.id })[:params]

          expect(response.status).to eq(204)
          problem.reload
          expect(problem.owner_id).to eq(another_agent.id)
        end

        it 'handles assign_multiple with owner_id' do
          problem1 = create_problem(status: 1, priority: 2, remove_description: true)
          problem2 = create_problem(status: 1, priority: 3, remove_description: true)
          put :assign_multiple, params: construct_params({ ids: [problem1.display_id, problem2.display_id], type: 'PROBLEM', owner_id: another_agent.id })[:params]

          expect(response.status).to eq(204)
          problem1.reload
          problem2.reload
          expect(problem1.owner_id).to eq(another_agent.id)
          expect(problem2.owner_id).to eq(another_agent.id)
        end

        it 'handles assign_multiple with both owner_id and group_id' do
          problem1 = create_problem(status: 1, priority: 2, remove_description: true)
          problem2 = create_problem(status: 1, priority: 3, remove_description: true)
          put :assign_multiple, params: construct_params({ ids: [problem1.display_id, problem2.display_id], type: 'PROBLEM', owner_id: another_agent.id, group_id: group_with_another_agent.id })[:params]
          expect(response.status).to eq(204)
          problem1.reload
          problem2.reload
          expect(problem1.owner_id).to eq(another_agent.id)
          expect(problem1.group_id).to eq(group_with_another_agent.id)
          expect(problem2.owner_id).to eq(another_agent.id)
          expect(problem2.group_id).to eq(group_with_another_agent.id)
        end
      end

      context 'real curl examples for bulk actions' do
        before do
          create_problem_business_rule_with_default_fields(
            name: 'Real Curl Examples - Mandate Description',
            rule_data: {
              condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] },
              action_data: { action: [{ name: ['description_html'], property: 'mandate' }] }
            }
          )
        end

        it 'handles pick_up with 204' do
          problem1 = create_problem(status: 1, description: 'Problem 1 with description')
          problem2 = create_problem(status: 1, description: 'Problem 2 with description')
          put :pick_up, params: construct_params({ ids: [problem1.display_id, problem2.display_id], type: 'PROBLEM' })[:params]

          expect(response.status).to eq(204)
          problem1.reload
          problem2.reload
          expect(problem1.owner_id).to eq(@agent.id)
          expect(problem2.owner_id).to eq(@agent.id)
        end

        it 'handles assign_multiple curl example with owner_id' do
          problem1 = create_problem(status: 1, description: 'Problem 1 with description')
          problem2 = create_problem(status: 1, description: 'Problem 2 with description')
          put :assign_multiple, params: construct_params({ ids: [problem1.display_id, problem2.display_id], type: 'PROBLEM', owner_id: another_agent.id })[:params]

          expect(response.status).to eq(204)
          problem1.reload
          problem2.reload
          expect(problem1.owner_id).to eq(another_agent.id)
          expect(problem2.owner_id).to eq(another_agent.id)
        end

        it 'handles assign_multiple curl example with owner_id and group_id' do
          problem1 = create_problem(status: 1, description: 'Problem 1 with description')
          problem2 = create_problem(status: 1, description: 'Problem 2 with description')
          put :assign_multiple, params: construct_params({ ids: [problem1.display_id, problem2.display_id], type: 'PROBLEM', owner_id: @agent.id, group_id: another_group.id })[:params]

          expect(response.status).to eq(204)
          problem1.reload
          problem2.reload
          expect(problem1.owner_id).to eq(@agent.id)
          expect(problem1.group_id).to eq(another_group.id)
          expect(problem2.owner_id).to eq(@agent.id)
          expect(problem2.group_id).to eq(another_group.id)
        end

        it 'validates business rules for curl examples when conditions not met' do
          problem1 = create_problem(status: 1, remove_description: true) # No description - should fail
          problem2 = create_problem(status: 1, description: 'Problem 2 with description') # Should pass
          put :pick_up, params: construct_params({ ids: [problem1.display_id, problem2.display_id], type: 'PROBLEM' })[:params]

          expect(response.status).to eq(207)
          response_hash = JSON.parse(response.body)
          expect(response_hash['errors']).to be_present
          expect(response_hash['errors'][0]['ids']).to include(problem1.display_id)
          expect(response_hash['errors'][0]['ids']).not_to include(problem2.display_id)
        end
      end

      context 'complex business rules with multiple conditions' do
        before do
          create_problem_business_rule_with_default_fields(
            name: 'Complex Multi-Field Rule',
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

        it 'validates complex business rules for pick_up action' do
          problem = create_problem(status: 1, priority: 3, description: 'Complex problem', category: 'Hardware')
          put :pick_up, params: construct_params({ ids: [problem.display_id], type: 'PROBLEM' })[:params]

          expect(response.status).to eq(204)
          problem.reload
          expect(problem.owner_id).to eq(@agent.id)
        end

        it 'fails complex business rules validation for pick_up action when conditions met' do
          problem = create_problem(status: 1, priority: 2, remove_description: true)
          put :pick_up, params: construct_params({ ids: [problem.display_id], type: 'PROBLEM' })[:params]
          expect(response.status).to eq(207)
          response_hash = JSON.parse(response.body)
          expect(response_hash['errors']).to be_present
          expect(response_hash['errors'][0]['ids']).to include(problem.display_id)
        end

        it 'validates complex business rules for assign_multiple action' do
          problem = create_problem(status: 1, priority: 2, description: 'Complex problem', category: 'Software')
          put :assign_multiple, params: construct_params({ ids: [problem.display_id], type: 'PROBLEM', owner_id: another_agent.id })[:params]

          expect(response.status).to eq(204)
          problem.reload
          expect(problem.owner_id).to eq(another_agent.id)
        end
      end

      context 'edge cases and error handling' do
        it 'handles non-existent problem ids gracefully' do
          put :pick_up, params: construct_params({ ids: [99999], type: 'PROBLEM' })[:params]
          expect(response.status).to eq(207)
        end

        it 'handles mixed valid and invalid problem ids' do
          problem = create_problem(status: 1, description: 'Valid problem')
          put :pick_up, params: construct_params({ ids: [problem.display_id, 99999], type: 'PROBLEM' })[:params]
          expect(response.status).to eq(207)
          problem.reload
          expect(problem.owner_id).to eq(@agent.id)
        end
      end

      context 'unmandate fields using business rules for pick_up' do
        let(:custom_field) { create_required_custom_field('custom_text', required: true) }

        it 'successfully unmandates default and custom fields when priority is 4' do
          create_problem_business_rule_with_default_fields(
            name: 'Unmandate Fields',
            rule_data: {
              condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] },
              action_data: { action: [{ name: ['description_html'], property: 'unmandate' }, { name: [custom_field.name], property: 'unmandate' }] }
            }
          )
          problem = create_problem(status: 1, priority: 4, description: 'Test problem')
          put :pick_up, params: construct_params({ ids: [problem.display_id], type: 'PROBLEM' })[:params]
          expect(response.status).to eq(204)
          cleanup_custom_fields({ field: custom_field })
        end
      end
    end

    describe 'validate_business_rules_for_bulk_action unit tests' do
      let(:problem1) { double('Problem', display_id: 1, workspace: double('Workspace', workspace_condition: 123)) }
      let(:problem2) { double('Problem', display_id: 2, workspace: double('Workspace', workspace_condition: 123)) }
      let(:validator) { instance_double('ItilBusinessRuleCore::Validator') }
      let(:validation_result) { instance_double('ItilBusinessRuleCore::ValidationResult') }
      let(:br_params) { { workspace_id: 32 } }
      let(:target_workspace_id) { 32 }

      before do
        allow(ItilBusinessRuleCore::Validator).to receive(:new).and_return(validator)
        allow(validator).to receive(:validate).and_return(validation_result)
        allow(controller).to receive(:params_for_br).and_return(br_params)
        allow(controller).to receive(:params).and_return({ workspace_id: target_workspace_id })
        allow(controller).to receive(:current_user).and_return(@agent)
        allow(controller).to receive(:ember_source?).and_return(true)
      end

      it 'initializes @failed_ids array' do
        controller.instance_variable_set(:@items, [problem1])
        controller.instance_variable_set(:@unprivileged_ids, [])
        allow(validation_result).to receive(:errors).and_return([])

        controller.send(:validate_business_rules_for_bulk_action)

        expect(controller.instance_variable_get(:@failed_ids)).to eq([])
      end

      it 'passes target workspace_id to validator context' do
        controller.instance_variable_set(:@items, [problem1])
        controller.instance_variable_set(:@unprivileged_ids, [])
        allow(validation_result).to receive(:errors).and_return([])

        controller.send(:validate_business_rules_for_bulk_action)

        expect(ItilBusinessRuleCore::Validator).to have_received(:new).with(
          hash_including(context: hash_including(workspace_id: target_workspace_id))
        )
      end

      it 'adds item display_id to @failed_ids when validation has errors' do
        controller.instance_variable_set(:@items, [problem1, problem2])
        controller.instance_variable_set(:@unprivileged_ids, [])

        # First item passes, second fails
        allow(validation_result).to receive(:errors).and_return([], [{ error: 'test' }])

        controller.send(:validate_business_rules_for_bulk_action)

        expect(controller.instance_variable_get(:@failed_ids)).to eq([2])
      end

      it 'skips unprivileged items' do
        controller.instance_variable_set(:@items, [problem1, problem2])
        controller.instance_variable_set(:@unprivileged_ids, [1])
        allow(validation_result).to receive(:errors).and_return([])

        controller.send(:validate_business_rules_for_bulk_action)

        # Should only validate problem2
        expect(ItilBusinessRuleCore::Validator).to have_received(:new).once
      end

      it 'filters failed items from @items' do
        controller.instance_variable_set(:@items, [problem1, problem2])
        controller.instance_variable_set(:@unprivileged_ids, [])

        allow(validation_result).to receive(:errors).and_return([{ error: 'test' }], [])

        controller.send(:validate_business_rules_for_bulk_action)

        # problem1 should be filtered out
        expect(controller.instance_variable_get(:@items)).to eq([problem2])
      end
    end
  end
end
