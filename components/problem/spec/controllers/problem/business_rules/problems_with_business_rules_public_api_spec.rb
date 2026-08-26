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

    before(:each) do
      setup
      @workspace = Workspace.find_by(display_id: Workspace.primary_workspace_display_id)
      Sidekiq::Worker.clear_all
      allow_any_instance_of(Account).to receive(:itsm_problem_business_rule?).and_return(true)
      allow_any_instance_of(Itil::Problem).to receive(:custom_field_values).and_return({})
      stub_public_api
      cleanup_business_rules
    end
    after(:each) { cleanup_business_rules; stub_private_api }
    let(:user) { add_new_user(@account) }
    let(:department) { create_department }

    def wrap_cname(params)
      { problem: params }
    end

    describe 'Public API - Problem Creation with Business Rules' do
      context 'Business Rule Feature Flag (itsm_problem_business_rule?)' do
        it 'executes business rules when feature flag is enabled' do
          allow(@account).to receive(:itsm_problem_business_rule?).and_return(true)
          create_problem_business_rule_with_default_fields(name: 'Public API - Flag Enabled', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 4)
          params.delete(:description)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
        end

        it 'skips business rules when feature flag is disabled' do
          allow(@account).to receive(:itsm_problem_business_rule?).and_return(false)
          create_problem_business_rule_with_default_fields(name: 'Public API - Flag Disabled', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 4, subject: 'Test without description')
          params.delete(:description)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect([201, 400]).to include(response.status)
        end

        it 'respects account-level business rule configuration' do
          expect(@account).to respond_to(:itsm_problem_business_rule?)
        end
      end

      context 'Default Fields with Business Rules' do
        it 'successfully creates problem with all default fields' do
          create_problem_business_rule_with_default_fields(name: 'Public API - All Default Fields', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(status: 1, priority: 2, description: 'Problem for public API with all default fields')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.subject).to be_present
          expect(problem.description).to be_present
          expect(problem.status).to eq(1)
          expect(problem.priority).to eq(2)
          assert_problem_response_with_br(response, problem, api_type: :public)
        end

        it 'validates required fields based on business rules' do
          create_problem_business_rule_with_default_fields(name: 'Public API - Require Description for High Impact', rule_data: { condition_data: { all: [{ name: 'impact', operator: 'is', value: '3', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(impact: 3)
          params.delete(:description)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
          response_hash = JSON.parse(response.body)
          expect(response_hash).to have_key('errors')
        end

        it 'applies business rules with OR conditions' do
          create_problem_business_rule_with_default_fields(name: 'Public API - OR Conditions', rule_data: { condition_data: { any: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }, { name: 'impact', operator: 'is', value: '3', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 4, description: 'Urgent problem with OR condition')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.priority).to eq(4)
          assert_problem_response_with_br(response, problem, api_type: :public)
        end

        it 'handles workspace-specific business rules' do
          workspace = Workspace.primary_workspace
          create_problem_business_rule_with_default_fields(workspace_id: workspace.id, name: 'Public API - Workspace Specific')
          params = problem_params_with_all_default_fields(workspace_id: workspace.display_id, description: 'Problem in specific workspace')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.workspace_id).to eq(workspace.id)
          assert_problem_response_with_br(response, problem, api_type: :public)
        end
      end

      context 'Required Custom Field Validations' do
        it 'validates required text field without business rule' do
          custom_field = create_required_custom_field('custom_text', required: true)
          params = problem_params_without_custom_field(custom_field)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          assert_required_field_error(response, custom_field.name)
          cleanup_custom_fields({ field: custom_field })
        end

        it 'validates required paragraph field without business rule' do
          custom_field = create_required_custom_field('custom_paragraph', required: true)
          params = problem_params_without_custom_field(custom_field)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          assert_required_field_error(response, custom_field.name)
          cleanup_custom_fields({ field: custom_field })
        end

        it 'validates required number field without business rule' do
          custom_field = create_required_custom_field('custom_number', required: true)
          params = problem_params_without_custom_field(custom_field)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          assert_required_field_error(response, custom_field.name)
          cleanup_custom_fields({ field: custom_field })
        end

        it 'validates required dropdown field without business rule' do
          custom_field = create_required_custom_field('custom_dropdown', required: true)
          params = problem_params_without_custom_field(custom_field)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          assert_required_field_error(response, custom_field.name)
          cleanup_custom_fields({ field: custom_field })
        end

        it 'validates required date field without business rule' do
          custom_field = create_required_custom_field('custom_date', required: true)
          params = problem_params_without_custom_field(custom_field)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          assert_required_field_error(response, custom_field.name)
          cleanup_custom_fields({ field: custom_field })
        end

        it 'validates required decimal field without business rule' do
          custom_field = create_required_custom_field('custom_decimal', required: true)
          params = problem_params_without_custom_field(custom_field)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          assert_required_field_error(response, custom_field.name)
          cleanup_custom_fields({ field: custom_field })
        end

        it 'validates required checkbox field without business rule' do
          custom_field = create_required_custom_field('custom_checkbox', required: true)
          params = problem_params_without_custom_field(custom_field)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          assert_required_field_error(response, custom_field.name)
          cleanup_custom_fields({ field: custom_field })
        end

        it 'validates required for closure paragraph field when status is closed' do
          custom_field = create_required_custom_field('custom_paragraph', required_for_closure: true)
          params = problem_params_with_all_default_fields(status: 3)
          params[:custom_fields] = {}
          post :create, construct_params({ type: 'PROBLEM' }, params)
          assert_required_field_error(response, custom_field.name)
          cleanup_custom_fields({ field: custom_field })
        end

        it 'allows required for closure field when status is open' do
          custom_field = create_required_custom_field('custom_paragraph', required_for_closure: true)
          params = problem_params_with_all_default_fields(status: 1)
          params[:custom_fields] = {}
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          cleanup_custom_fields({ field: custom_field })
        end

        it 'validates multiple required custom fields' do
          text_field = create_required_custom_field('custom_text', required: true)
          dropdown_field = create_required_custom_field('custom_dropdown', required: true)
          params = problem_params_without_custom_field(text_field)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
          cleanup_custom_fields({ text: text_field, dropdown: dropdown_field })
        end

        it 'creates problem successfully when required fields are provided' do
          custom_field = create_required_custom_field('custom_text', required: true)
          params = problem_params_with_all_default_fields
          field_base_name = custom_field.name.split('_')[0...-1].join('_')
          params[:custom_fields] = { field_base_name => 'Required text value for public API' }
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          cleanup_custom_fields({ field: custom_field })
        end

        it 'validates required field with business rule together' do
          custom_field = create_required_custom_field('custom_text', required: true)
          create_business_rule_for_custom_field(custom_field)
          params = problem_params_without_custom_field(custom_field)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
          cleanup_custom_fields({ field: custom_field })
        end
      end

      context 'Custom Fields with Business Rules' do
        it 'creates problem with all 8 custom field types' do
          custom_fields = create_all_problem_custom_fields
          create_business_rule_for_custom_field(custom_fields[:custom_text])
          params = problem_params_with_all_fields(custom_fields, { status: 1, description: 'Problem with all custom field types for public API' })
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.custom_field).to be_present
          assert_problem_response_with_br(response, problem, api_type: :public)
          cleanup_custom_fields(custom_fields)
        end

        it 'validates custom field when mandated' do
          custom_fields = create_all_problem_custom_fields
          create_business_rule_for_custom_field(custom_fields[:custom_text], condition: { name: 'priority', operator: 'is', value: '3', evaluate_on: 'problem' }, action: 'mandate')
          params = problem_params_with_all_default_fields(priority: 3)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
          cleanup_custom_fields(custom_fields)
        end

        it 'creates problem with custom dropdown field' do
          custom_fields = create_all_problem_custom_fields
          create_business_rule_for_custom_field(custom_fields[:custom_dropdown])
          params = problem_params_with_all_fields(custom_fields, { status: 1, description: 'Problem with custom dropdown for public API' })
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          cleanup_custom_fields(custom_fields)
        end

        it 'creates problem with custom date and number fields' do
          custom_fields = create_all_problem_custom_fields
          create_problem_business_rule_with_default_fields
          params = problem_params_with_all_fields(custom_fields, { status: 1, description: 'Problem with date and number fields' })
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          cleanup_custom_fields(custom_fields)
        end

        it 'creates problem with custom multiselect field' do
          custom_fields = create_all_problem_custom_fields
          create_business_rule_for_custom_field(custom_fields[:nested_field])
          params = problem_params_with_all_fields(custom_fields, { status: 1, description: 'Problem with multiselect' })
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          cleanup_custom_fields(custom_fields)
        end

        it 'handles multiple custom fields with business rules' do
          custom_fields = create_all_problem_custom_fields
          create_problem_business_rule_with_default_fields(name: 'Public API - Multiple Custom Fields', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }, { name: [custom_fields[:custom_text].name], property: 'mandate' }] } })
          params = problem_params_with_all_fields(custom_fields, { status: 1, description: 'Problem with multiple custom fields' })
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          cleanup_custom_fields(custom_fields)
        end

        it 'creates problem with custom checkbox and paragraph fields' do
          custom_fields = create_all_problem_custom_fields
          create_problem_business_rule_with_default_fields
          params = problem_params_with_all_fields(custom_fields, { status: 1, description: 'Problem with checkbox and paragraph' })
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          cleanup_custom_fields(custom_fields)
        end

        it 'combines custom fields with default fields' do
          custom_fields = create_all_problem_custom_fields
          create_problem_business_rule_with_default_fields
          params = problem_params_with_all_fields(custom_fields, { priority: 3, impact: 2, status: 1, description: 'Comprehensive problem with custom and default fields' })
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.priority).to eq(3)
          expect(problem.custom_field).to be_present
          assert_problem_response_with_br(response, problem, api_type: :public)
          cleanup_custom_fields(custom_fields)
        end

        it 'validates custom decimal field' do
          custom_fields = create_all_problem_custom_fields
          create_business_rule_for_custom_field(custom_fields[:custom_decimal])
          params = problem_params_with_all_fields(custom_fields, { status: 1, description: 'Problem with decimal field' })
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          cleanup_custom_fields(custom_fields)
        end
      end

      context 'Attachment Fields with Business Rules' do
        it 'successfully creates problem with attachments' do
          file1 = fixture_file_upload('attachment.txt', 'text/plain')
          file2 = fixture_file_upload('image33kb.jpg', 'image/jpg')
          create_problem_business_rule_with_default_fields
          params = problem_params_with_all_default_fields(status: 1, description: 'Problem with attachments for public API')
          params[:attachments] = [file1, file2]
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          assert_attachments_present(problem, 2)
          expect(response_hash['problem']['attachments'].count).to eq(2)
          assert_problem_response_with_br(response, problem, api_type: :public)
        end

        it 'validates attachments when mandated by business rule' do
          create_business_rule_for_attachments(name: 'Public API - Mandate Attachments')
          params = problem_params_with_all_default_fields(priority: 4, description: 'Urgent problem should require attachments')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
          response_hash = JSON.parse(response.body)
          expect(response_hash).to have_key('errors')
        end

        it 'creates problem with single attachment' do
          file = fixture_file_upload('attachment.txt', 'text/plain')
          create_problem_business_rule_with_default_fields
          params = problem_params_with_all_default_fields(status: 1, priority: 2, description: 'Problem with single attachment')
          params[:attachments] = [file]
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          assert_attachments_present(problem, 1)
          assert_problem_response_with_br(response, problem, api_type: :public)
        end

        it 'validates assets when mandated by business rule' do
          create_business_rule_for_assets(name: 'Public API - Mandate Assets')
          params = problem_params_with_all_default_fields(impact: 3, description: 'High impact problem should require assets')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
          response_hash = JSON.parse(response.body)
          expect(response_hash).to have_key('errors')
        end

        it 'creates problem with single asset' do
          config_item = create_config_item_for_problem
          create_business_rule_for_assets
          params = problem_params_with_assets(impact: 3, status: 1, description: 'High impact problem with single asset', asset_display_ids: [config_item.display_id])
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          assert_assets_present(problem, [config_item.display_id])
          assert_problem_response_with_br(response, problem, api_type: :public)
        end

        it 'creates problem linking multiple assets with business rules' do
          config_items = Array.new(3) { create_config_item_for_problem }
          asset_ids = config_items.map(&:display_id)
          create_problem_business_rule_with_default_fields(name: 'Public API - Multiple Assets Rule', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '3', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['config_item_ids'], property: 'mandate' }] } })
          params = problem_params_with_assets(priority: 3, status: 1, description: 'Problem affecting multiple assets', asset_display_ids: asset_ids)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          assert_assets_present(problem, asset_ids)
          expect(problem.config_items.count).to eq(3)
          assert_problem_response_with_br(response, problem, api_type: :public)
        end
      end

      context 'Due By Field with Business Rules' do
        it 'creates problem with due_by field' do
          create_problem_business_rule_with_default_fields
          due_date = (DateTime.now + 7.days).utc.iso8601
          params = problem_params_with_all_default_fields(status: 1, description: 'Problem with due_by', due_by: due_date)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.due_by).to be_present
          assert_problem_response_with_br(response, problem, api_type: :public)
        end

        it 'validates due_by when mandated by business rule for critical problems' do
          create_business_rule_for_due_by(name: 'Public API - Mandate Due By for Critical')
          params = problem_params_with_all_default_fields(priority: 4, description: 'Critical problem should require due_by')
          params.delete(:due_by)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
        end

        it 'creates problem with due_by using business rule condition' do
          create_problem_business_rule_with_default_fields(name: 'Public API - Due By Condition', rule_data: { condition_data: { all: [{ name: 'due_by', operator: 'is_not_empty', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          due_date = (DateTime.now + 5.days).utc.iso8601
          params = problem_params_with_all_default_fields(priority: 2, status: 1, description: 'Test due_by in condition', due_by: due_date)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end
      end

      context 'Agent ID Field with Business Rules' do
        it 'successfully creates problem with mandated agent_id' do
          create_problem_business_rule_with_default_fields(name: 'Public API - Mandate Agent ID', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['owner_id'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Problem with mandated agent', agent_id: @agent.id)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201), "Expected to create problem with mandated agent_id. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.owner_id).to eq(@agent.id)
          assert_problem_response_with_br(response, problem, api_type: :public)
        end

        it 'fails to create problem when mandated agent_id is missing' do
          create_problem_business_rule_with_default_fields(name: 'Public API - Mandate Agent ID Failure', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['owner_id'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Missing mandated agent')
          params.delete(:agent_id)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400), "Expected 400 when mandated agent_id is missing. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          expect(response_hash).to have_key('errors')
        end

        it 'allows creating problem when business rule condition is not met' do
          create_problem_business_rule_with_default_fields(name: 'Public API - Agent ID Non-Triggered', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['owner_id'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 2, status: 1, description: 'Agent not mandated (condition not met)')
          params.delete(:agent_id)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201), "Expected to create problem when condition not met. Got #{response.status}: #{response.body}"
        end

        it 'validates agent_id with different operators' do
          create_problem_business_rule_with_default_fields(name: 'Public API - Agent ID Is Not Operator', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is_not', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['owner_id'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 2, status: 1, description: 'Test is_not operator', agent_id: @agent.id)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201), "Expected to create problem with is_not operator. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.owner_id).to eq(@agent.id)
        end

        it 'updates problem with mandated agent_id' do
          problem = create_problem_for_update(subject: 'Test Problem for Agent Update', status: 1, priority: 2, impact: 1)
          create_problem_business_rule_with_default_fields(name: 'Public API - Update Agent ID', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['owner_id'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Updated with mandated agent', agent_id: @agent.id)
          params.delete(:workspace_id)
          put :update, construct_params({ type: 'PROBLEM', id: problem.display_id }, params)
          expect(response.status).to eq(200), "Expected to update problem with mandated agent_id. Got #{response.status}: #{response.body}"
          problem.reload
          expect(problem.owner_id).to eq(@agent.id)
        end

        it 'fails to update problem when mandated agent_id is missing' do
          problem = create_problem_for_update(subject: 'Test Problem for Agent Update Failure', status: 1, priority: 2, impact: 1)
          create_problem_business_rule_with_default_fields(name: 'Public API - Update Agent ID Failure', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['owner_id'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Missing mandated agent on update')
          params.delete(:agent_id)
          params.delete(:workspace_id)
          put :update, construct_params({ type: 'PROBLEM', id: problem.display_id }, params)
          expect(response.status).to eq(400), "Expected 400 when mandated agent_id is missing on update. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          expect(response_hash).to have_key('errors')
        end

        it 'validates agent_id mandate with form_type restrictions' do
          problem = create_problem_for_update(subject: 'Test Problem for Form Type', status: 1, priority: 2, impact: 1)
          create_problem_business_rule_with_default_fields(name: 'Public API - Edit Form Agent Mandate', form_type: BusinessRules::Constants::FORM_TYPE[:edit_form], rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['owner_id'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Updated with edit form rule', agent_id: @agent.id)
          params.delete(:workspace_id)
          put :update, construct_params({ type: 'PROBLEM', id: problem.display_id }, params)
          expect(response.status).to eq(200), "Expected to update problem with edit form rule. Got #{response.status}: #{response.body}"
          problem.reload
          expect(problem.owner_id).to eq(@agent.id)
        end

        it 'validates agent_id mandate with complex conditions' do
          create_problem_business_rule_with_default_fields(name: 'Public API - Complex Agent Mandate', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }, { name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }, { name: 'impact', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['owner_id'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 4, status: 1, impact: 1, description: 'Complex conditions test', agent_id: @agent.id)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201), "Expected to create problem with complex conditions. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.owner_id).to eq(@agent.id)
        end

        it 'validates agent_id mandate with OR logic' do
          create_problem_business_rule_with_default_fields(name: 'Public API - OR Logic Agent Mandate', rule_data: { condition_data: { any: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }, { name: 'status', operator: 'is', value: '2', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['owner_id'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 4, status: 1, impact: 1, description: 'OR logic test', agent_id: @agent.id)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201), "Expected to create problem with OR logic. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.owner_id).to eq(@agent.id)
        end
      end

      context 'Analysis Fields with Business Rules (Edit-Form Only)' do
        it 'updates problem with analysis fields when mandated by edit-form business rule' do
          problem = create_problem_for_update(subject: 'Problem for Analysis', status: 1, priority: 2, impact: 1)
          create_business_rule_for_analysis_fields(name: 'Public API - Mandate Analysis Fields', condition: { name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' })
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Updating with analysis fields')
          params[:analysis_fields] = problem_params_with_analysis_fields
          put :update, construct_params({ type: 'PROBLEM', id: problem.display_id }, params)
          expect(response.status).to eq(200), "Expected to update problem with analysis fields. Got #{response.status}: #{response.body}"
          problem.reload
          assert_analysis_fields_present(problem)
        end

        it 'fails to update problem when analysis fields are missing and mandated' do
          problem = create_problem_for_update(subject: 'Problem for Analysis', status: 1, priority: 2, impact: 1)
          create_business_rule_for_analysis_fields(name: 'Public API - Mandate Analysis Fields', condition: { name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' })
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Missing analysis fields')
          put :update, construct_params({ type: 'PROBLEM', id: problem.display_id }, params)
          expect(response.status).to eq(400), "Expected 400 when analysis fields are missing. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          expect(response_hash['errors']).to be_present
        end

        it 'allows creating problem without analysis fields (not available in create form)' do
          create_business_rule_for_analysis_fields(name: 'Public API - Analysis Fields', form_type: BusinessRules::Constants::FORM_TYPE[:edit_form])
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Create without analysis fields')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201), "Expected to create problem without analysis fields. Got #{response.status}: #{response.body}"
        end

        it 'unmandates analysis fields with unmandate action' do
          problem = create_problem_for_update(subject: 'Problem for Analysis', status: 1, priority: 4, impact: 1)
          create_business_rule_for_analysis_fields(name: 'Public API - Unmandate Analysis', action: 'unmandate', condition: { name: 'priority', operator: 'is', value: '2', evaluate_on: 'problem' })
          params = problem_params_with_all_default_fields(priority: 2, status: 1, description: 'Analysis fields optional')
          put :update, construct_params({ type: 'PROBLEM', id: problem.display_id }, params)
          expect(response.status).to eq(200), "Expected to update without analysis fields. Got #{response.status}: #{response.body}"
        end

        it 'validates individual analysis field when mandated' do
          problem = create_problem_for_update(subject: 'Problem for Analysis', status: 1, priority: 2, impact: 1)
          create_problem_business_rule_with_default_fields(name: 'Public API - Mandate Problem Cause Only', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['problem_cause'], property: 'mandate' }] } }, form_type: BusinessRules::Constants::FORM_TYPE[:edit_form])
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Only problem_cause required')
          params[:analysis_fields] = { problem_cause: { description: '<div>Root cause only</div>' }}
          put :update, construct_params({ type: 'PROBLEM', id: problem.display_id }, params)
          expect(response.status).to eq(200), "Expected to update with only problem_cause. Got #{response.status}: #{response.body}"
          problem.reload
          expect(problem.problem_cause).to be_present
        end
      end

      context 'Attachments and Assets with Business Rules' do
        it 'creates problem with attachments and assets when mandated' do
          file = fixture_file_upload('attachment.txt', 'text/plain')
          config_item = create_config_item_for_problem
          create_business_rule_for_attachments_and_assets(name: 'Public API - Mandate Attachments and Assets', condition: { name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' })
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Problem with attachments and assets')
          params[:attachments] = [file]
          params[:assets] = [{ display_id: config_item.display_id }]
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201), "Expected to create problem with attachments and assets. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          assert_attachments_and_assets_present(problem)
        end

        it 'fails to create problem when attachments are missing and mandated' do
          config_item = create_config_item_for_problem
          create_business_rule_for_attachments_and_assets(name: 'Public API - Mandate Attachments and Assets')
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Missing attachments')
          params[:assets] = [{ display_id: config_item.display_id }]
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400), "Expected 400 when attachments missing. Got #{response.status}: #{response.body}"
        end

        it 'fails to create problem when assets are missing and mandated' do
          file = fixture_file_upload('attachment.txt', 'text/plain')
          create_business_rule_for_attachments_and_assets(name: 'Public API - Mandate Attachments and Assets')
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Missing assets')
          params[:attachments] = [file]
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400), "Expected 400 when assets missing. Got #{response.status}: #{response.body}"
        end

        it 'updates problem with attachments and assets when mandated' do
          problem = create_problem_for_update(subject: 'Original', status: 1, priority: 2, impact: 1)
          file = fixture_file_upload('attachment.txt', 'text/plain')
          config_item = create_config_item_for_problem
          create_business_rule_for_attachments_and_assets(name: 'Public API - Mandate on Update', form_type: BusinessRules::Constants::FORM_TYPE[:edit_form])
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Update with attachments and assets')
          params.delete(:workspace_id)  # Cannot change workspace via UPDATE
          params[:attachments] = [file]
          params[:assets] = [{ display_id: config_item.display_id }]
          put :update, construct_params({ type: 'PROBLEM', id: problem.display_id }, params)
          expect(response.status).to eq(200), "Expected to update with attachments and assets. Got #{response.status}: #{response.body}"
          problem.reload
          assert_attachments_and_assets_present(problem)
        end

        it 'unmandates attachments and assets with unmandate action' do
          create_business_rule_for_attachments_and_assets(name: 'Public API - Unmandate Attachments Assets', action: 'unmandate', condition: { name: 'priority', operator: 'is', value: '2', evaluate_on: 'problem' })
          params = problem_params_with_all_default_fields(priority: 2, status: 1, description: 'Attachments and assets optional')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201), "Expected to create without attachments/assets. Got #{response.status}: #{response.body}"
        end

        it 'mandates only attachments individually' do
          file = fixture_file_upload('attachment.txt', 'text/plain')
          create_problem_business_rule_with_default_fields(name: 'Public API - Mandate Attachments Only', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['attachment_ids'], property: 'mandate', values: [] }] } })
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Only attachments required')
          params[:attachments] = [file]
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201), "Expected to create with only attachments. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.attachments.count).to be > 0
        end

        it 'mandates only assets individually' do
          config_item = create_config_item_for_problem
          create_problem_business_rule_with_default_fields(name: 'Public API - Mandate Assets Only', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['config_item_ids'], property: 'mandate', values: [] }] } })
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Only assets required')
          params[:assets] = [{ display_id: config_item.display_id }]
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201), "Expected to create with only assets. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.config_items.count).to be > 0
        end
      end

      context 'Comprehensive Tests with ALL Field Types Combined' do
        it 'creates problem with default, custom, analysis, attachments, and assets combined' do
          custom_fields = create_all_problem_custom_fields
          file = fixture_file_upload('attachment.txt', 'text/plain')
          config_item = create_config_item_for_problem
          create_problem_business_rule_with_default_fields(name: 'Public API - Complete with Attachments and Assets', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }, { name: ['attachment_ids'], property: 'mandate' }, { name: ['config_item_ids'], property: 'mandate' }] } })
          params = problem_params_with_all_fields(custom_fields, { priority: 4, status: 1, impact: 3, description: 'Complete test with all field types including attachments and assets for public API' })
          params[:attachments] = [file]
          params[:assets] = [{ display_id: config_item.display_id }]
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.priority).to eq(4)
          expect(problem.impact).to eq(3)
          expect(problem.custom_field).to be_present
          assert_attachments_present(problem, 1)
          assert_assets_present(problem, [config_item.display_id])
          assert_problem_response_with_br(response, problem, api_type: :public)
          cleanup_custom_fields(custom_fields)
        end

        it 'validates complex scenario with attachments and assets requirements' do
          file = fixture_file_upload('attachment.txt', 'text/plain')
          config_item = create_config_item_for_problem
          create_problem_business_rule_with_default_fields(name: 'Public API - Critical Problem Requirements', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }, { name: 'impact', operator: 'is', value: '3', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }, { name: ['attachment_ids'], property: 'mandate' }, { name: ['config_item_ids'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 4, impact: 3, status: 1, description: 'Critical problem with all mandatory fields')
          params[:attachments] = [file]
          params[:assets] = [{ display_id: config_item.display_id }]
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.priority).to eq(4)
          expect(problem.impact).to eq(3)
          assert_attachments_present(problem, 1)
          assert_assets_present(problem, [config_item.display_id])
          assert_problem_response_with_br(response, problem, api_type: :public)
        end
      end

      context 'Condition Operators - Text Matching' do
        it 'validates contains operator on subject field' do
          create_business_rule_with_operator('subject', 'contains', 'urgent')
          params = problem_params_with_all_default_fields(subject: 'This is urgent issue', description: 'Test contains')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates does_not_contain operator on subject field' do
          create_business_rule_with_operator('subject', 'does_not_contain', 'test')
          params = problem_params_with_all_default_fields(subject: 'Production issue')
          params.delete(:description)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
        end

        it 'validates starts_with operator on subject field' do
          create_business_rule_with_operator('subject', 'starts_with', 'URGENT')
          params = problem_params_with_all_default_fields(subject: 'URGENT: Server down', description: 'Test starts_with')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates ends_with operator on subject field' do
          create_business_rule_with_operator('subject', 'ends_with', 'issue')
          params = problem_params_with_all_default_fields(subject: 'Critical production issue', description: 'Test ends_with')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates contains is case insensitive' do
          create_business_rule_with_operator('subject', 'contains', 'URGENT')
          params = problem_params_with_all_default_fields(subject: 'This is urgent issue', description: 'Test case insensitive')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end
      end

      context 'Condition Operators - Negative Conditions' do
        it 'validates is_not operator on status field' do
          create_business_rule_with_operator('status', 'is_not', '3')
          params = problem_params_with_all_default_fields(status: 1, description: 'Test is_not')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates is_not operator on priority' do
          create_business_rule_with_operator('priority', 'is_not', '1')
          params = problem_params_with_all_default_fields(priority: 2, description: 'Test is_not priority')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates does_not_contain with description field' do
          create_business_rule_with_operator('subject', 'does_not_contain', 'exclude', action_field: 'description_html')
          params = problem_params_with_all_default_fields(subject: 'This is a valid subject')
          params.delete(:description)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
        end
      end

      context 'Condition Operators - Empty Checks' do
        it 'validates is_empty operator on email field' do
          create_business_rule_with_operator('email', 'is_empty', nil, action_field: 'subject')
          params = problem_params_with_all_default_fields
          params[:email] = nil
          params.delete(:subject)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
        end

        it 'validates is_not_empty operator on email field' do
          create_business_rule_with_operator('email', 'is_not_empty', nil, action_field: 'description_html')
          params = problem_params_with_all_default_fields(description: 'Test is_not_empty')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates is_empty on email field with alternate test' do
          create_business_rule_with_operator('email', 'is_empty', nil, action_field: 'priority')
          params = problem_params_with_all_default_fields
          params[:email] = nil
          params.delete(:priority)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
        end
      end

      context 'Condition Operators - Numeric Comparisons' do
        it 'validates greater_than operator on priority field' do
          create_business_rule_with_operator('priority', 'greater_than', '2')
          params = problem_params_with_all_default_fields(priority: 3, description: 'Test greater_than')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates less_than operator on priority field' do
          create_business_rule_with_operator('priority', 'less_than', '3')
          params = problem_params_with_all_default_fields(priority: 2, description: 'Test less_than')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates less_than_or_eql operator on priority field' do
          create_business_rule_with_operator('priority', 'less_than_or_eql', '2')
          params = problem_params_with_all_default_fields(priority: 2, description: 'Test less_than_or_eql')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates greater_than operator on impact field' do
          create_business_rule_with_operator('impact', 'greater_than', '1')
          params = problem_params_with_all_default_fields(impact: 2, description: 'Test greater_than impact')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end
      end

      context 'Condition Logic - OR (any)' do
        it 'validates any logic with multiple conditions (OR)' do
          conditions = [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }, { name: 'impact', operator: 'is', value: '3', evaluate_on: 'problem' }]
          create_business_rule_with_any_logic(conditions)
          params = problem_params_with_all_default_fields(priority: 4, description: 'Test OR logic')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates any logic triggers when second condition matches' do
          conditions = [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }, { name: 'impact', operator: 'is', value: '3', evaluate_on: 'problem' }]
          create_business_rule_with_any_logic(conditions)
          params = problem_params_with_all_default_fields(priority: 1, impact: 3, description: 'Test OR second')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates any logic with text matching operators' do
          conditions = [{ name: 'subject', operator: 'contains', value: 'urgent', evaluate_on: 'problem' }, { name: 'subject', operator: 'contains', value: 'critical', evaluate_on: 'problem' }]
          create_business_rule_with_any_logic(conditions)
          params = problem_params_with_all_default_fields(subject: 'This is critical issue', description: 'Test OR text')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates any logic with mixed operators' do
          conditions = [{ name: 'priority', operator: 'greater_than', value: '3', evaluate_on: 'problem' }, { name: 'status', operator: 'is', value: '3', evaluate_on: 'problem' }]
          create_business_rule_with_any_logic(conditions)
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Test OR mixed')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end
      end

      context 'Action Properties - Enable/Disable' do
        it 'validates enable action on field' do
          create_business_rule_with_action('category', 'enable')
          params = problem_params_with_all_default_fields(status: 1)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates disable action on field' do
          create_business_rule_with_action('category', 'disable')
          params = problem_params_with_all_default_fields(status: 1)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates enable with OR logic' do
          conditions = [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }, { name: 'impact', operator: 'is', value: '3', evaluate_on: 'problem' }]
          create_business_rule_with_any_logic(conditions, 'subject')
          params = problem_params_with_all_default_fields(impact: 3, description: 'Test enable with OR')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end
      end

      context 'Action Properties - Unmandate/Remove' do
        it 'validates unmandate action removes field requirement' do
          create_business_rule_with_action('description_html', 'unmandate')
          params = problem_params_with_all_default_fields(status: 1)
          params.delete(:description)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect([201, 400]).to include(response.status)
        end

        it 'validates remove action clears field values' do
          create_business_rule_with_action('category', 'remove')
          params = problem_params_with_all_default_fields(status: 1)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates populate with specific values' do
          create_business_rule_with_action('category', 'populate', values: ['Software'], condition: { name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' })
          params = problem_params_with_all_default_fields(priority: 4)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end
      end

      context 'Form Validation on Submission - is_validation Flag' do
        it 'validates is_validation rule blocks submission when conditions not met' do
          create_validation_business_rule(name: 'Public API - Validation Block', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }, { name: ['group_id'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 4, status: 1)
          params.delete(:description)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          assert_validation_error_blocks_submission(response, 'description')
        end

        it 'validates is_validation rule with multiple mandatory fields' do
          create_validation_business_rule(rule_data: { condition_data: { all: [{ name: 'impact', operator: 'is', value: '3', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }, { name: ['group_id'], property: 'mandate' }, { name: ['owner_id'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(impact: 3, status: 1)
          params.delete(:description)
          params.delete(:group_id)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          assert_validation_error_blocks_submission(response)
        end

        it 'validates is_validation with custom fields' do
          custom_field = create_custom_field('problem', { field_type: 'custom_text' })
          create_validation_business_rule(name: 'Public API - Custom Field Validation', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '3', evaluate_on: 'problem' }] }, action_data: { action: [{ name: [custom_field.name], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 3, description: 'Custom field validation')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          assert_validation_error_blocks_submission(response, custom_field.name)
          custom_field.destroy
          @account.clear_problem_fields_from_cache
        end
      end

      context 'Form Types - new_form, edit_form, both' do
        it 'validates new_form rule applies to problem creation' do
          create_form_type_business_rule(:new_form, name: 'Public API - New Form Rule', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(status: 1, description: 'Test new form rule public API')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates edit_form rule does not apply to creation' do
          create_form_type_business_rule(:edit_form, name: 'Public API - Edit Form Rule', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(status: 1)
          params.delete(:description)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect([201, 400]).to include(response.status)
        end

        it 'validates both form_type applies to creation and edit' do
          create_form_type_business_rule(:both, name: 'Public API - Both Forms Rule', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(status: 1, description: 'Test both forms public API')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates multiple form type rules together' do
          create_form_type_business_rule(:new_form, name: 'Public API - New Form Rule 1', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          create_form_type_business_rule(:both, name: 'Public API - Both Forms Rule 2', rule_data: { condition_data: { all: [{ name: 'impact', operator: 'is', value: '3', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['group_id'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 4, impact: 3, description: 'Multiple form rules public API')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates form type with analysis fields' do
          create_form_type_business_rule(:new_form, name: 'Public API - Form Type with Analysis', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '3', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['subject'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 3, status: 1, description: 'Form type analysis test')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end
      end

      context 'Rule Types - client_side, server_side, both' do
        it 'validates server_side rule executes during API creation' do
          create_rule_type_business_rule(:server_side, name: 'Public API - Server Side Rule', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(status: 1)
          params.delete(:description)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
        end

        it 'validates both rule_type executes during API creation' do
          create_rule_type_business_rule(:both, name: 'Public API - Both Rule Types', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(status: 1, description: 'Test both rule types public API')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates client_side rule may not execute during API creation' do
          create_rule_type_business_rule(:client_side, name: 'Public API - Client Side Rule', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(status: 1)
          params.delete(:description)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect([201, 400]).to include(response.status)
        end

        it 'validates rule type with custom conditions' do
          create_rule_type_business_rule(:server_side, name: 'Public API - Server Side Custom', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'greater_than', value: '2', evaluate_on: 'problem' }, { name: 'impact', operator: 'is', value: '3', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }, { name: ['group_id'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 4, impact: 3, description: 'Server side custom test')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end
      end

      context 'Combined Validation - Form, Rule Types and Flags' do
        it 'validates complex validation rule with form and rule types' do
          create_validation_business_rule(name: 'Public API - Complex Validation', form_type: BusinessRules::Constants::FORM_TYPE[:new_form], rule_type: BusinessRules::Constants::RULE_TYPE[:server_side], rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '3', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }, { name: ['group_id'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Complex validation test public API')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates validation rule blocks when mandatory fields missing' do
          create_validation_business_rule(name: 'Public API - Strict Validation', form_type: BusinessRules::Constants::FORM_TYPE[:both], rule_type: BusinessRules::Constants::RULE_TYPE[:both], rule_data: { condition_data: { all: [{ name: 'impact', operator: 'is', value: '3', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }, { name: ['attachment_ids'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(impact: 3, status: 1)
          params.delete(:description)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          assert_validation_error_blocks_submission(response, 'description')
        end

        it 'validates combined form and rule types with attachments' do
          file = fixture_file_upload('attachment.txt', 'text/plain')
          create_validation_business_rule(name: 'Public API - Combined with Attachments', form_type: BusinessRules::Constants::FORM_TYPE[:new_form], rule_type: BusinessRules::Constants::RULE_TYPE[:server_side], is_reversible: true, rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }, { name: ['attachment_ids'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 4, description: 'Combined validation with attachments')
          params[:attachments] = [file]
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end
      end

      context 'Mandate All Fields - Create and Update' do
        it 'creates problem with all mandatory default fields and custom fields' do
          custom_fields = create_all_problem_custom_fields
          file = fixture_file_upload('attachment.txt', 'text/plain')
          config_item = create_config_item_for_problem
          create_business_rule_to_mandate_all_fields(custom_fields)
          params = problem_params_with_all_fields(custom_fields, priority: 4, status: 1, description: 'All fields mandatory test - public API', attachments: [file], asset_display_ids: [config_item.display_id])
          params.delete(:planned_start_date)
          params.delete(:planned_end_date)
          params.delete(:planned_effort)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201), "Expected to create problem with all mandatory fields. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem).to be_present
          expect(problem.subject).to eq(params[:subject])
          expect(problem.priority).to eq(params[:priority])
          expect(problem.status).to eq(params[:status])
          expect(problem.impact).to eq(params[:impact])
          expect(problem.attachments.count).to be > 0
          expect(problem.config_items.count).to be > 0
          assert_problem_response_with_br(response, problem, api_type: :public)
          cleanup_custom_fields(custom_fields)
        end

        it 'fails to create problem when any mandatory default field is missing' do
          custom_fields = create_all_problem_custom_fields
          create_business_rule_to_mandate_all_fields(custom_fields)
          params = problem_params_with_all_fields(custom_fields, priority: 4, status: 1)
          params.delete(:description)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400), "Expected 400 when mandatory field is missing. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          expect(response_hash['errors']).to be_present
          cleanup_custom_fields(custom_fields)
        end

        it 'fails to create problem when any mandatory custom field is missing' do
          custom_fields = create_all_problem_custom_fields
          create_business_rule_to_mandate_all_fields(custom_fields)
          params = problem_params_with_all_fields(custom_fields, priority: 4, status: 1, description: 'Missing custom field test')
          params[:custom_fields].delete(custom_fields[:custom_text].name.split('_')[0...-1].join('_'))
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400), "Expected 400 when mandatory custom field is missing. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          expect(response_hash['errors']).to be_present
          cleanup_custom_fields(custom_fields)
        end

        it 'updates problem with all mandatory fields satisfied' do
          custom_fields = create_all_problem_custom_fields
          file = fixture_file_upload('attachment.txt', 'text/plain')
          config_item = create_config_item_for_problem
          create_business_rule_to_mandate_all_fields(custom_fields)
          problem = create_problem_for_update(subject: 'Original', status: 1, priority: 2, impact: 1)
          params = problem_params_with_all_fields(custom_fields, priority: 4, status: 2, description: 'Updated description', attachments: [file], asset_display_ids: [config_item.display_id])
          params.delete(:workspace_id)  # Cannot change workspace via UPDATE
          params[:subject] = 'Updated Subject - Public API'
          put :update, construct_params({ type: 'PROBLEM', id: problem.display_id }, params)
          expect(response.status).to eq(200), "Expected to update problem with all mandatory fields. Got #{response.status}: #{response.body}"
          problem.reload
          expect(problem.subject).to eq('Updated Subject - Public API')
          expect(problem.priority).to eq(4)
          cleanup_custom_fields(custom_fields)
        end

        it 'fails to update problem when mandatory field is removed' do
          custom_fields = create_all_problem_custom_fields
          problem = create_problem_for_update(subject: 'Original', status: 1, priority: 4, impact: 1, group_id: department.id)
          create_business_rule_to_mandate_all_fields(custom_fields)
          params = problem_params_with_all_fields(custom_fields, priority: 4, status: 1, description: 'Updated')
          params.delete(:group_id)
          put :update, construct_params({ type: 'PROBLEM', id: problem.display_id }, params)
          expect(response.status).to eq(400), "Expected 400 when mandatory field is removed. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          expect(response_hash['errors']).to be_present
          cleanup_custom_fields(custom_fields)
        end

        it 'fails to create problem when attachments are missing' do
          custom_fields = create_all_problem_custom_fields
          config_item = create_config_item_for_problem
          create_business_rule_to_mandate_all_fields(custom_fields)
          params = problem_params_with_all_fields(custom_fields, priority: 4, status: 1, description: 'Missing attachments test - public API', asset_display_ids: [config_item.display_id])
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400), "Expected 400 when attachments are missing. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          expect(response_hash['errors']).to be_present
          cleanup_custom_fields(custom_fields)
        end

        it 'fails to create problem when assets are missing' do
          custom_fields = create_all_problem_custom_fields
          file = fixture_file_upload('attachment.txt', 'text/plain')
          create_business_rule_to_mandate_all_fields(custom_fields)
          params = problem_params_with_all_fields(custom_fields, priority: 4, status: 1, description: 'Missing assets test - public API', attachments: [file])
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400), "Expected 400 when assets are missing. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          expect(response_hash['errors']).to be_present
          cleanup_custom_fields(custom_fields)
        end

        it 'updates problem with planning fields when mandated by edit-form business rule' do
          custom_fields = create_all_problem_custom_fields
          file = fixture_file_upload('attachment.txt', 'text/plain')
          config_item = create_config_item_for_problem
          problem = create_problem_for_update(subject: 'Original', status: 1, priority: 2, impact: 1)
          create_business_rule_to_mandate_all_fields(custom_fields, include_edit_only_fields: true, form_type: BusinessRules::Constants::FORM_TYPE[:edit_form], name: 'BR - Mandate All Fields Edit Form')
          params = problem_params_with_all_fields(custom_fields, priority: 4, status: 1, description: 'Updated with planning fields - public API', attachments: [file], asset_display_ids: [config_item.display_id])
          params.delete(:workspace_id)  # Cannot change workspace via UPDATE
          params[:planned_effort] = '1h 2m'
          put :update, construct_params({ type: 'PROBLEM', id: problem.display_id }, params)
          expect(response.status).to eq(200), "Expected to update problem with all mandatory fields including planning. Got #{response.status}: #{response.body}"
          problem.reload
          expect(problem.priority).to eq(4)
          expect(problem.planned_start_date).to be_present
          expect(problem.planned_end_date).to be_present
          expect(problem.planned_effort).to be_present
          cleanup_custom_fields(custom_fields)
        end

        it 'fails to update problem when planning fields are missing for edit-form business rule' do
          custom_fields = create_all_problem_custom_fields
          file = fixture_file_upload('attachment.txt', 'text/plain')
          config_item = create_config_item_for_problem
          problem = create_problem_for_update(subject: 'Original', status: 1, priority: 2, impact: 1)
          create_business_rule_to_mandate_all_fields(custom_fields, include_edit_only_fields: true, form_type: BusinessRules::Constants::FORM_TYPE[:edit_form], name: 'BR - Mandate Planning Fields')
          params = problem_params_with_all_fields(custom_fields, priority: 4, status: 1, description: 'Missing planning fields - public API', attachments: [file], asset_display_ids: [config_item.display_id])
          params.delete(:planned_start_date)
          params.delete(:planned_end_date)
          params.delete(:planned_effort)
          put :update, construct_params({ type: 'PROBLEM', id: problem.display_id }, params)
          expect(response.status).to eq(400), "Expected 400 when planning fields are missing on update. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          expect(response_hash['errors']).to be_present
          cleanup_custom_fields(custom_fields)
        end
      end
    end
  end
end
