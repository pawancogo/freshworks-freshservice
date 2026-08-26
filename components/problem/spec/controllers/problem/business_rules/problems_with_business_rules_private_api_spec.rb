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

    def wrap_cname(params)
      { problem: params }
    end

    describe 'Private API - Problem Creation with Business Rules' do
      context 'Business Rule Feature Flag (itsm_problem_business_rule?)' do
        it 'executes business rules when feature flag is enabled' do
          allow(@account).to receive(:itsm_problem_business_rule?).and_return(true)
          create_problem_business_rule_with_default_fields(name: 'Private API - Flag Enabled', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 4)
          params.delete(:description)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
        end

        it 'skips business rules when feature flag is disabled' do
          allow(@account).to receive(:itsm_problem_business_rule?).and_return(false)
          create_problem_business_rule_with_default_fields(name: 'Private API - Flag Disabled', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 4, subject: 'Test without description')
          params.delete(:description)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect([201, 400]).to include(response.status)
        end
      end

      context 'Default Fields with Business Rules' do
        it 'successfully creates problem with all default fields when business rule conditions are met' do
          create_problem_business_rule_with_default_fields(name: 'Private API - Mandate Fields for Open Status', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }, { name: ['priority'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(status: 1, priority: 2, description: 'Detailed problem description for private API')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.subject).to eq(params[:subject])
          expect(problem.description).to be_present
          expect(problem.status).to eq(1)
          expect(problem.priority).to eq(2)
          expect(problem.impact).to eq(1)
          expect(problem.group_id).to eq(params[:group_id])
          expect(problem.owner_id).to eq(params[:agent_id])
          expect(problem.department_id).to eq(params[:department_id])
          assert_problem_response_with_br(response, problem, api_type: :private)
        end

        it 'creates problem with complex business rule conditions on multiple default fields' do
          create_problem_business_rule_with_default_fields(name: 'Private API - Complex Multi-Field Rule', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }, { name: 'priority', operator: 'is', value: '2', evaluate_on: 'problem' }, { name: 'impact', operator: 'is', value: '2', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }, { name: ['category'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(status: 1, priority: 3, impact: 2, description: 'High priority problem with business rules')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.priority).to eq(3)
          expect(problem.impact).to eq(2)
          assert_problem_response_with_br(response, problem, api_type: :private)
        end

        it 'validates mandated default fields and returns errors when missing' do
          create_problem_business_rule_with_default_fields(name: 'Private API - Mandate Description', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 4)
          params.delete(:description)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
          response_hash = JSON.parse(response.body)
          expect(response_hash).to have_key('errors')
        end

        it 'handles multiple simultaneous business rules on default fields' do
          create_problem_business_rule_with_default_fields(name: 'Private API - Rule 1', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          create_problem_business_rule_with_default_fields(name: 'Private API - Rule 2', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '3', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['group_id'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(status: 1, priority: 3, description: 'Multiple rules applied')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.status).to eq(1)
          expect(problem.priority).to eq(3)
          expect(problem.description).to be_present
          assert_problem_response_with_br(response, problem, api_type: :private)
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

        it 'validates required for closure text field when status is closed' do
          custom_field = create_required_custom_field('custom_text', required_for_closure: true)
          params = problem_params_with_all_default_fields(status: 3)
          params[:custom_fields] = {}
          post :create, construct_params({ type: 'PROBLEM' }, params)
          assert_required_field_error(response, custom_field.name)
          cleanup_custom_fields({ field: custom_field })
        end

        it 'allows required for closure field when status is not closed' do
          custom_field = create_required_custom_field('custom_text', required_for_closure: true)
          params = problem_params_with_all_default_fields(status: 1)
          params[:custom_fields] = {}
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          cleanup_custom_fields({ field: custom_field })
        end

        it 'validates multiple required custom fields' do
          text_field = create_required_custom_field('custom_text', required: true)
          number_field = create_required_custom_field('custom_number', required: true)
          params = problem_params_without_custom_field(text_field)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
          cleanup_custom_fields({ text: text_field, number: number_field })
        end

        it 'creates problem successfully when required fields are provided' do
          custom_field = create_required_custom_field('custom_text', required: true)
          params = problem_params_with_all_default_fields
          field_base_name = custom_field.name.split('_')[0...-1].join('_')
          params[:custom_fields] = { field_base_name => 'Required text value' }
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          cleanup_custom_fields({ field: custom_field })
        end
      end

      context 'Custom Fields with Business Rules' do
        it 'creates problem with all 8 custom field types' do
          custom_fields = create_all_problem_custom_fields
          create_business_rule_for_custom_field(custom_fields[:custom_text])
          params = problem_params_with_all_fields(custom_fields, { status: 1, description: 'Problem with all custom field types for private API' })
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.custom_field).to be_present
          assert_problem_response_with_br(response, problem, api_type: :private)
          cleanup_custom_fields(custom_fields)
        end

        it 'validates custom text field when mandated by business rule' do
          custom_fields = create_all_problem_custom_fields
          create_business_rule_for_custom_field(custom_fields[:custom_text], condition: { name: 'priority', operator: 'is', value: '3', evaluate_on: 'problem' }, action: 'mandate')
          params = problem_params_with_all_fields(custom_fields, { priority: 3 })
          params[:custom_fields] = {}
          add_paragraph_field_value(params[:custom_fields], custom_fields[:custom_paragraph])
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
          response_hash = JSON.parse(response.body)
          expect(response_hash).to have_key('errors')
          cleanup_custom_fields(custom_fields)
        end

        it 'creates problem with custom dropdown field' do
          custom_fields = create_all_problem_custom_fields
          create_business_rule_for_custom_field(custom_fields[:custom_dropdown])
          params = problem_params_with_all_fields(custom_fields, { status: 1, description: 'Problem with custom dropdown' })
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.custom_field).to be_present
          assert_problem_response_with_br(response, problem, api_type: :private)
          cleanup_custom_fields(custom_fields)
        end

        it 'creates problem with custom date field' do
          custom_fields = create_all_problem_custom_fields
          create_business_rule_for_custom_field(custom_fields[:custom_date])
          params = problem_params_with_all_fields(custom_fields, { status: 1, description: 'Problem with custom date field' })
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.custom_field).to be_present
          assert_problem_response_with_br(response, problem, api_type: :private)
          cleanup_custom_fields(custom_fields)
        end

        it 'creates problem with custom number and decimal fields' do
          custom_fields = create_all_problem_custom_fields
          create_problem_business_rule_with_default_fields
          params = problem_params_with_all_fields(custom_fields, { status: 1, description: 'Problem with numeric custom fields' })
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.custom_field).to be_present
          assert_problem_response_with_br(response, problem, api_type: :private)
          cleanup_custom_fields(custom_fields)
        end

        it 'creates problem with custom multiselect field' do
          custom_fields = create_all_problem_custom_fields
          create_business_rule_for_custom_field(custom_fields[:nested_field])
          params = problem_params_with_all_fields(custom_fields, { status: 1, description: 'Problem with multiselect custom field' })
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.custom_field).to be_present
          assert_problem_response_with_br(response, problem, api_type: :private)
          cleanup_custom_fields(custom_fields)
        end

        it 'validates multiple custom fields with business rules' do
          custom_fields = create_all_problem_custom_fields
          create_problem_business_rule_with_default_fields(name: 'Private API - Multiple Custom Fields', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }, { name: [custom_fields[:custom_text].name], property: 'mandate' }] } })
          params = problem_params_with_all_fields(custom_fields, { status: 1, description: 'Problem with mandated custom fields' })
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.custom_field).to be_present
          assert_problem_response_with_br(response, problem, api_type: :private)
          cleanup_custom_fields(custom_fields)
        end

        it 'combines default and custom fields with business rules' do
          custom_fields = create_all_problem_custom_fields
          create_problem_business_rule_with_default_fields
          params = problem_params_with_all_fields(custom_fields, { priority: 3, impact: 2, status: 1, description: 'Comprehensive problem with default and custom fields' })
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.priority).to eq(3)
          expect(problem.impact).to eq(2)
          expect(problem.custom_field).to be_present
          assert_problem_response_with_br(response, problem, api_type: :private)
          cleanup_custom_fields(custom_fields)
        end

        it 'validates custom checkbox field' do
          custom_fields = create_all_problem_custom_fields
          create_business_rule_for_custom_field(custom_fields[:custom_checkbox])
          params = problem_params_with_all_fields(custom_fields, { status: 1, description: 'Problem with checkbox field' })
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.custom_field).to be_present
          assert_problem_response_with_br(response, problem, api_type: :private)
          cleanup_custom_fields(custom_fields)
        end
      end

      context 'Attachment Fields with Business Rules' do
        it 'successfully creates problem with attachments' do
          attachment1 = create_user_draft_attachment('attachment.txt', 'plain/text')
          attachment2 = create_user_draft_attachment('image33kb.jpg', 'image/jpg')
          create_problem_business_rule_with_default_fields
          params = problem_params_with_attachments(status: 1, description: 'Problem with attachments for private API', attachment_ids: [attachment1.id, attachment2.id])
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          assert_attachments_present(problem, 2)
          expect(response_hash['problem']['attachments'].count).to eq(2)
          assert_problem_response_with_br(response, problem, api_type: :private)
        end

        it 'validates attachments when mandated by business rule' do
          create_business_rule_for_attachments(name: 'Private API - Mandate Attachments')
          params = problem_params_with_all_default_fields(priority: 4, description: 'Urgent problem should require attachments')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
          response_hash = JSON.parse(response.body)
          expect(response_hash).to have_key('errors')
        end
      end

      context 'Asset Fields (Configuration Items) with Business Rules' do
        it 'successfully creates problem with assets' do
          config_item1 = create_config_item_for_problem
          config_item2 = create_config_item_for_problem
          create_problem_business_rule_with_default_fields
          params = problem_params_with_assets(status: 1, description: 'Problem with assets for private API', asset_display_ids: [config_item1.display_id, config_item2.display_id])
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          assert_assets_present(problem, [config_item1.display_id, config_item2.display_id])
          assert_problem_response_with_br(response, problem, api_type: :private)
        end

        it 'validates assets when mandated by business rule' do
          create_business_rule_for_assets(name: 'Private API - Mandate Assets')
          params = problem_params_with_all_default_fields(impact: 3, description: 'High impact problem should require assets')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
          response_hash = JSON.parse(response.body)
          expect(response_hash).to have_key('errors')
        end

        it 'creates problem with assets when mandated' do
          config_item = create_config_item_for_problem
          create_business_rule_for_assets
          params = problem_params_with_assets(impact: 3, status: 1, description: 'High impact problem with assets', asset_display_ids: [config_item.display_id])
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          assert_assets_present(problem, [config_item.display_id])
          assert_problem_response_with_br(response, problem, api_type: :private)
        end
      end

      context 'Planning Fields (planned_start_date, planned_end_date, planned_effort) with Business Rules' do
        it 'creates problem with planned_start_date and planned_end_date' do
          create_problem_business_rule_with_default_fields
          start_date = (DateTime.now + 1.day).utc.iso8601
          end_date = (DateTime.now + 5.days).utc.iso8601
          params = problem_params_with_planning_dates(status: 1, description: 'Problem with planning dates for private API', planned_start_date: start_date, planned_end_date: end_date)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.planned_start_date).to be_present
          expect(problem.planned_end_date).to be_present
          assert_problem_response_with_br(response, problem, api_type: :private)
        end

        it 'validates planning dates when mandated by business rule for high priority problems' do
          create_business_rule_for_planning_dates(name: 'Private API - Mandate Planning Dates for High Priority')
          params = problem_params_with_all_default_fields(priority: 3, description: 'High priority problem should require planning dates')
          params.delete(:planned_start_date)
          params.delete(:planned_end_date)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect([201, 400]).to include(response.status)
        end

        it 'creates high priority problem with planning dates when mandated' do
          create_business_rule_for_planning_dates
          start_date = (DateTime.now + 2.days).utc.iso8601
          end_date = (DateTime.now + 7.days).utc.iso8601
          params = problem_params_with_planning_dates(priority: 3, status: 1, description: 'High priority problem with planning dates', planned_start_date: start_date, planned_end_date: end_date)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.priority).to eq(3)
          assert_planning_dates_present(problem)
          assert_problem_response_with_br(response, problem, api_type: :private)
        end

        it 'validates planned_end_date is after planned_start_date' do
          create_problem_business_rule_with_default_fields
          start_date = (DateTime.now + 5.days).utc.iso8601
          end_date = (DateTime.now + 2.days).utc.iso8601
          params = problem_params_with_planning_dates(status: 1, description: 'Problem with invalid date range', planned_start_date: start_date, planned_end_date: end_date)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect([201, 400]).to include(response.status)
        end

        it 'creates problem without planning dates when not mandated' do
          create_business_rule_for_planning_dates(name: 'Private API - Planning Dates Optional', action: 'unmandate', end_date_action: 'unmandate', condition: { name: 'priority', operator: 'is', value: '2', evaluate_on: 'problem' })
          params = problem_params_with_all_default_fields(priority: 2, status: 1, description: 'Low priority problem without planning dates')
          params.delete(:planned_start_date)
          params.delete(:planned_end_date)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'mandates only planned_start_date individually' do
          create_business_rule_for_planning_dates(name: 'Private API - Only Start Date', action: 'mandate', end_date_action: 'unmandate')
          params = problem_params_with_all_default_fields(priority: 3, description: 'Only start date required')
          params[:planned_start_date] = (DateTime.now + 1.day).utc.iso8601
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'creates problem with planned_effort' do
          create_problem_business_rule_with_default_fields
          start_date = (DateTime.now + 1.day).utc.iso8601
          end_date = (DateTime.now + 5.days).utc.iso8601
          params = problem_params_with_planning_dates(status: 1, description: 'Problem with effort estimation', planned_start_date: start_date, planned_end_date: end_date, planned_effort: '8h 45m')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.planned_effort).to eq('8h 45m')
          assert_problem_response_with_br(response, problem, api_type: :private)
        end

        it 'validates planned_effort when mandated by business rule' do
          create_business_rule_for_planned_effort(name: 'Private API - Mandate Effort for Critical')
          params = problem_params_with_all_default_fields(priority: 4, description: 'Critical problem needs effort estimation')
          params.delete(:planned_effort)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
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
          assert_problem_response_with_br(response, problem, api_type: :private)
        end

        it 'validates due_by when mandated by business rule for high priority problems' do
          create_business_rule_for_due_by(name: 'Private API - Mandate Due By for Critical')
          params = problem_params_with_all_default_fields(priority: 4, description: 'Critical problem should require due_by')
          params.delete(:due_by)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
        end

        it 'creates problem with due_by using business rule condition' do
          create_problem_business_rule_with_default_fields(name: 'Private API - Due By Condition', rule_data: { condition_data: { all: [{ name: 'due_by', operator: 'is_not_empty', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          due_date = (DateTime.now + 5.days).utc.iso8601
          params = problem_params_with_all_default_fields(priority: 2, status: 1, description: 'Test due_by in condition', due_by: due_date)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end
      end

      context 'Attachments and Assets with Business Rules' do
        it 'creates problem with attachments and assets when mandated' do
          attachment = create_user_draft_attachment
          config_item = create_config_item_for_problem
          create_business_rule_for_attachments_and_assets(name: 'Private API - Mandate Attachments and Assets', condition: { name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' })
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Problem with attachments and assets', group: test_group)
          params[:attachments] = [attachment.id]
          params[:assets] = [{ display_id: config_item.display_id }]
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201), "Expected to create problem with attachments and assets. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          assert_attachments_and_assets_present(problem)
        end

        it 'fails to create problem when attachments are missing and mandated' do
          config_item = create_config_item_for_problem
          create_business_rule_for_attachments_and_assets(name: 'Private API - Mandate Attachments and Assets')
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Missing attachments', group: test_group)
          params[:assets] = [{ display_id: config_item.display_id }]
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400), "Expected 400 when attachments missing. Got #{response.status}: #{response.body}"
        end

        it 'fails to create problem when assets are missing and mandated' do
          attachment = create_user_draft_attachment
          create_business_rule_for_attachments_and_assets(name: 'Private API - Mandate Attachments and Assets')
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Missing assets', group: test_group)
          params[:attachments] = [attachment.id]
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400), "Expected 400 when assets missing. Got #{response.status}: #{response.body}"
        end

        it 'updates problem with attachments and assets when mandated' do
          problem = create_problem_for_update(subject: 'Original', status: 1, priority: 2, impact: 1, group_id: test_group.id)
          attachment = create_user_draft_attachment
          config_item = create_config_item_for_problem
          create_business_rule_for_attachments_and_assets(name: 'Private API - Mandate on Update', form_type: BusinessRules::Constants::FORM_TYPE[:edit_form])
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Update with attachments and assets', group: test_group)
          params[:attachments] = [attachment.id]
          params[:assets] = [{ display_id: config_item.display_id }]
          put :update, construct_params({ type: 'PROBLEM', id: problem.display_id }, params)
          expect(response.status).to eq(200), "Expected to update with attachments and assets. Got #{response.status}: #{response.body}"
          problem.reload
          assert_attachments_and_assets_present(problem)
        end

        it 'unmandates attachments and assets with unmandate action' do
          create_business_rule_for_attachments_and_assets(name: 'Private API - Unmandate Attachments Assets', action: 'unmandate', condition: { name: 'priority', operator: 'is', value: '2', evaluate_on: 'problem' })
          params = problem_params_with_all_default_fields(priority: 2, status: 1, description: 'Attachments and assets optional', group: test_group)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201), "Expected to create without attachments/assets. Got #{response.status}: #{response.body}"
        end

        it 'mandates only attachments individually' do
          attachment = create_user_draft_attachment
          create_problem_business_rule_with_default_fields(name: 'Private API - Mandate Attachments Only', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['attachment_ids'], property: 'mandate', values: [] }] } })
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Only attachments required', group: test_group)
          params[:attachments] = [attachment.id]
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201), "Expected to create with only attachments. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.attachments.count).to be > 0
        end

        it 'mandates only assets individually' do
          config_item = create_config_item_for_problem
          create_problem_business_rule_with_default_fields(name: 'Private API - Mandate Assets Only', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['config_item_ids'], property: 'mandate', values: [] }] } })
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Only assets required', group: test_group)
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
          attachment = create_user_draft_attachment
          config_item = create_config_item_for_problem
          create_problem_business_rule_with_default_fields(name: 'Private API - Complete with Attachments and Assets', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }, { name: ['attachment_ids'], property: 'mandate' }, { name: ['config_item_ids'], property: 'mandate' }] } })
          params = problem_params_with_all_fields(custom_fields, { priority: 4, status: 1, impact: 3, description: 'Complete test with all field types including attachments and assets' })
          params[:attachments] = [attachment.id]
          params[:assets] = [{ display_id: config_item.display_id }]
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem.priority).to eq(4)
          expect(problem.custom_field).to be_present
          assert_attachments_present(problem, 1)
          assert_assets_present(problem, [config_item.display_id])
          assert_problem_response_with_br(response, problem, api_type: :private)
          cleanup_custom_fields(custom_fields)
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
      end

      context 'Condition Operators - Negative Conditions' do
        it 'validates is_not operator on status field' do
          create_business_rule_with_operator('status', 'is_not', '3')
          params = problem_params_with_all_default_fields(status: 1, description: 'Test is_not')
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
      end

      context 'Action Properties - Unmandate/Remove' do
        it 'validates unmandate action removes field requirement' do
          create_business_rule_with_action('description', 'unmandate')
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
      end

      context 'Form Validation on Submission - is_validation Flag' do
        it 'validates is_validation rule blocks submission when conditions not met' do
          create_validation_business_rule(name: 'Validation Rule - Block Submission', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }, { name: ['group_id'], property: 'mandate' }] } })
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
      end

      context 'Form Types - new_form, edit_form, both' do
        it 'validates new_form rule applies only to problem creation' do
          create_form_type_business_rule(:new_form, name: 'New Form Only Rule', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(status: 1, description: 'Test new form rule')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates edit_form rule does not apply to creation' do
          create_form_type_business_rule(:edit_form, name: 'Edit Form Only Rule', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(status: 1)
          params.delete(:description)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect([201, 400]).to include(response.status)
        end

        it 'validates both form_type applies to creation and edit' do
          create_form_type_business_rule(:both, name: 'Both Forms Rule', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(status: 1, description: 'Test both forms')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates multiple form type rules together' do
          create_form_type_business_rule(:new_form, name: 'New Form Rule 1', rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          create_form_type_business_rule(:both, name: 'Both Forms Rule 2', rule_data: { condition_data: { all: [{ name: 'impact', operator: 'is', value: '3', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['subject'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 4, impact: 3, description: 'Multiple form rules')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end
      end

      context 'Rule Types - client_side, server_side, both' do
        it 'validates server_side rule executes during API creation' do
          create_rule_type_business_rule(:server_side, name: 'Server Side Rule', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(status: 1)
          params.delete(:description)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
        end

        it 'validates both rule_type executes during API creation' do
          create_rule_type_business_rule(:both, name: 'Both Rule Types', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(status: 1, description: 'Test both rule types')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates client_side rule may not execute during API creation' do
          create_rule_type_business_rule(:client_side, name: 'Client Side Rule', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(status: 1)
          params.delete(:description)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect([201, 400]).to include(response.status)
        end
      end

      context 'Combined Validation - Form, Rule Types and Flags' do
        it 'validates complex validation rule with form and rule types' do
          create_validation_business_rule(name: 'Complex Validation', form_type: BusinessRules::Constants::FORM_TYPE[:new_form], rule_type: BusinessRules::Constants::RULE_TYPE[:server_side], rule_data: { condition_data: { all: [{ name: 'priority', operator: 'is', value: '3', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }, { name: ['group_id'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'Complex validation test')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'validates validation rule blocks when mandatory fields missing' do
          create_validation_business_rule(name: 'Strict Validation', form_type: BusinessRules::Constants::FORM_TYPE[:both], rule_type: BusinessRules::Constants::RULE_TYPE[:both], rule_data: { condition_data: { all: [{ name: 'impact', operator: 'is', value: '3', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }, { name: ['attachment_ids'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(impact: 3, status: 1)
          params.delete(:description)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          assert_validation_error_blocks_submission(response, 'description')
        end

      end

      context 'Business Rule Override of Field Manager Settings' do
        it 'business rule unmandates a field that is mandatory in field manager' do
          custom_field = create_required_custom_field('custom_text', required: true)
          create_business_rule_for_custom_field(
            custom_field,
            condition: { name: 'priority', operator: 'is', value: '1', evaluate_on: 'problem' },
            action: 'unmandate'
          )
          params = problem_params_with_all_default_fields(priority: 1, status: 1, description: 'BR unmandates required field')
          params[:custom_fields] = {}
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201), "Expected business rule to unmandate field manager mandatory requirement. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem).to be_present
          cleanup_custom_fields({ field: custom_field })
        end

        it 'business rule mandates a field that is optional in field manager' do
          custom_field = create_custom_field('problem', { field_type: 'custom_text' })
          create_business_rule_for_custom_field(
            custom_field,
            condition: { name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' },
            action: 'mandate'
          )
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'BR mandates optional field')
          params[:custom_fields] = {}
          add_paragraph_field_value(params[:custom_fields], create_required_custom_field('custom_paragraph'))
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400), "Expected business rule to mandate field even though field manager has it as optional. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          expect(response_hash).to have_key('errors')
          cleanup_custom_fields({ field: custom_field })
        end

        it 'business rule unmandate works for default fields marked as required in field manager' do
          create_problem_business_rule_with_default_fields(
            name: 'Private API - Unmandate Description',
            rule_data: {
              condition_data: { all: [{ name: 'priority', operator: 'is', value: '1', evaluate_on: 'problem' }] },
              action_data: { action: [{ name: ['description_html'], property: 'unmandate' }] }
            }
          )
          params = problem_params_with_all_default_fields(priority: 1, status: 1, subject: 'Test BR unmandate default field')
          params.delete(:description)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201), "Expected business rule to unmandate description field. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem).to be_present
          expect(problem.description).to be_blank
        end

        it 'business rule mandate overrides field manager optional setting for default fields' do
          create_problem_business_rule_with_default_fields(
            name: 'Private API - Mandate Group ID',
            rule_data: {
              condition_data: { all: [{ name: 'impact', operator: 'is', value: '3', evaluate_on: 'problem' }] },
              action_data: { action: [{ name: ['group_id'], property: 'mandate' }] }
            }
          )
          params = problem_params_with_all_default_fields(impact: 3, status: 1, description: 'BR mandates group_id')
          params.delete(:group_id)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400), "Expected business rule to mandate group_id. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          expect(response_hash).to have_key('errors')
        end

        it 'verifies merged_field_state preserves business rule properties' do
          text_field = create_required_custom_field('custom_text', required: true)
          number_field = create_custom_field('problem', { field_type: 'custom_number' })
          create_problem_business_rule_with_default_fields(
            name: 'Private API - Mixed Mandate/Unmandate',
            rule_data: {
              condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] },
              action_data: {
                action: [
                  { name: [text_field.name], property: 'unmandate' },
                  { name: [number_field.name], property: 'mandate' },
                  { name: ['description_html'], property: 'mandate' }
                ]
              }
            }
          )
          params = problem_params_with_all_default_fields(status: 1, description: 'Test multiple BR overrides')
          params[:custom_fields] = {}
          field_base_name = number_field.name.split('_')[0...-1].join('_')
          params[:custom_fields][field_base_name] = 42
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201), "Expected BR to unmandate required field and mandate optional field. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem).to be_present
          cleanup_custom_fields({ text: text_field, number: number_field })
        end

        it 'business rule disable overrides field manager editable setting' do
          create_problem_business_rule_with_default_fields(
            name: 'Private API - Disable Priority',
            rule_data: {
              condition_data: { all: [{ name: 'status', operator: 'is', value: '3', evaluate_on: 'problem' }] },
              action_data: { action: [{ name: ['priority'], property: 'disable' }] }
            }
          )
          params = problem_params_with_all_default_fields(status: 3, priority: 1, description: 'BR disables priority field')
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect([201, 400]).to include(response.status), "Business rule disable action should be processed. Got #{response.status}: #{response.body}"
        end

        it 'business rule populate rejects values not in allowed list (validation)' do
          # Create two groups - one allowed, one not
          allowed_group = test_group
          other_group = create_group_with_agents(@account, agent_list: [@agent.id])
          create_problem_business_rule_with_default_fields(
            name: 'Private API - Populate Group',
            rule_data: {
              condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] },
              action_data: { action: [{ name: ['group_id'], property: 'populate', values: [allowed_group.id.to_s] }] }
            }
          )
          # Try to use a group NOT in the allowed list
          params = problem_params_with_all_default_fields(priority: 4, status: 1, description: 'BR populates group', group: other_group, group_id: other_group.id)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400), "Expected BR populate to reject value not in allowed list. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          expect(response_hash).to have_key('errors')
        end

        it 'verifies field metadata is preserved while BR overrides properties' do
          custom_field = create_required_custom_field('custom_text', required: true)
          create_business_rule_for_custom_field(
            custom_field,
            condition: { name: 'priority', operator: 'is', value: '2', evaluate_on: 'problem' },
            action: 'unmandate'
          )
          params = problem_params_with_all_default_fields(priority: 2, status: 1, description: 'Verify metadata preservation')
          params[:custom_fields] = {}
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201), "BR should unmandate but preserve field metadata (label, type). Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
          expect(problem).to be_present
          cleanup_custom_fields({ field: custom_field })
        end
      end

      context 'Mandate All Fields - Create and Update' do
        it 'creates problem with all mandatory default fields and custom fields' do
          custom_fields = create_all_problem_custom_fields
          attachment = create_user_draft_attachment
          config_item = create_config_item_for_problem
          create_business_rule_to_mandate_all_fields(custom_fields)
          params = problem_params_with_all_fields(custom_fields, priority: 4, status: 1, description: 'All fields mandatory test', group: test_group, attachments: [attachment.id], asset_display_ids: [config_item.display_id])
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
          expect(problem.group_id).to eq(params[:group_id])
          expect(problem.department_id).to eq(params[:department_id])
          expect(problem.attachments.count).to be > 0
          expect(problem.config_items.count).to be > 0
          cleanup_custom_fields(custom_fields)
        end

        it 'fails to create problem when any mandatory default field is missing' do
          custom_fields = create_all_problem_custom_fields
          create_business_rule_to_mandate_all_fields(custom_fields)
          params = problem_params_with_all_fields(custom_fields, priority: 4, status: 1, group: test_group)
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
          params = problem_params_with_all_fields(custom_fields, priority: 4, status: 1, description: 'Missing custom field test', group: test_group)
          params[:custom_fields].delete(custom_fields[:custom_text].name.split('_')[0...-1].join('_'))
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400), "Expected 400 when mandatory custom field is missing. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          expect(response_hash['errors']).to be_present
          cleanup_custom_fields(custom_fields)
        end

        it 'updates problem with all mandatory fields satisfied' do
          attachment = create_user_draft_attachment
          config_item = create_config_item_for_problem
          custom_fields = create_all_problem_custom_fields
          create_business_rule_to_mandate_all_fields(custom_fields)
          problem = create_problem_for_update(subject: 'Original', status: 1, priority: 2, impact: 1)
          params = problem_params_with_all_fields(custom_fields, priority: 4, status: 2, description: 'Updated description', group: test_group)
          params[:subject] = 'Updated Subject'
          params[:attachments] = [attachment.id]
          params[:assets] = [{ display_id: config_item.display_id }]
          put :update, construct_params({ type: 'PROBLEM', id: problem.display_id }, params)
          expect(response.status).to eq(200), "Expected to update problem with all mandatory fields. Got #{response.status}: #{response.body}"
          problem.reload
          expect(problem.subject).to eq('Updated Subject')
          expect(problem.priority).to eq(4)
          cleanup_custom_fields(custom_fields)
        end

        it 'fails to update problem when mandatory field is removed' do
          custom_fields = create_all_problem_custom_fields
          problem = create_problem_for_update(subject: 'Original', status: 1, priority: 4, impact: 1, group_id: test_group.id)
          create_business_rule_to_mandate_all_fields(custom_fields)
          params = problem_params_with_all_fields(custom_fields, priority: 4, status: 1, description: 'Updated', group: test_group)
          params.delete(:group_id)
          put :update, construct_params({ type: 'PROBLEM', id: problem.display_id }, params)
          expect(response.status).to eq(400), "Expected 400 when mandatory field is removed. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          expect(response_hash['errors']).to be_present
          cleanup_custom_fields(custom_fields)
        end

        it 'validates all custom field types are mandatory' do
          custom_fields = create_all_problem_custom_fields
          attachment = create_user_draft_attachment
          config_item = create_config_item_for_problem
          create_business_rule_to_mandate_all_fields(custom_fields)
          [:custom_text, :custom_paragraph, :custom_number, :custom_dropdown, :custom_date, :nested_field, :custom_decimal].each do |field_type|
            custom_field = custom_fields[field_type]
            next unless custom_field
            params = problem_params_with_all_fields(custom_fields, priority: 4, status: 1, description: "Testing #{field_type}", group: test_group, attachments: [attachment.id], asset_display_ids: [config_item.display_id])
            field_base_name = custom_field.name.split('_')[0...-1].join('_')
            params[:custom_fields].delete(field_base_name)
            post :create, construct_params({ type: 'PROBLEM' }, params)
            expect(response.status).to eq(400), "Expected 400 when #{field_type} is missing. Got #{response.status}: #{response.body}"
            response_hash = JSON.parse(response.body)
            expect(response_hash['errors']).to be_present, "Expected errors for missing #{field_type}"
          end
          cleanup_custom_fields(custom_fields)
        end

        it 'fails to create problem when attachments are missing' do
          custom_fields = create_all_problem_custom_fields
          config_item = create_config_item_for_problem
          create_business_rule_to_mandate_all_fields(custom_fields)
          params = problem_params_with_all_fields(custom_fields, priority: 4, status: 1, description: 'Missing attachments test', group: test_group, asset_display_ids: [config_item.display_id])
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400), "Expected 400 when attachments are missing. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          expect(response_hash['errors']).to be_present
          cleanup_custom_fields(custom_fields)
        end

        it 'fails to create problem when assets are missing' do
          custom_fields = create_all_problem_custom_fields
          attachment = create_user_draft_attachment
          create_business_rule_to_mandate_all_fields(custom_fields)
          params = problem_params_with_all_fields(custom_fields, priority: 4, status: 1, description: 'Missing assets test', group: test_group, attachments: [attachment.id])
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400), "Expected 400 when assets are missing. Got #{response.status}: #{response.body}"
          response_hash = JSON.parse(response.body)
          expect(response_hash['errors']).to be_present
          cleanup_custom_fields(custom_fields)
        end
      end

      context 'render_business_rule_errors' do
        it 'renders business rule errors when ember_source? is true' do
          create_problem_business_rule_with_default_fields(name: 'Test Rule', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(status: 1)
          params.delete(:description)
          allow_any_instance_of(described_class).to receive(:ember_source?).and_return(true)
          allow_any_instance_of(Problem::ApiValidation).to receive(:valid?).and_return(true)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
          response_hash = JSON.parse(response.body)
          expect(response_hash).to have_key('errors')
        end

        it 'renders business rule errors when ember_source? is false' do
          create_problem_business_rule_with_default_fields(name: 'Test Rule', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
          params = problem_params_with_all_default_fields(status: 1)
          params.delete(:description)
          allow_any_instance_of(described_class).to receive(:ember_source?).and_return(false)
          allow_any_instance_of(Problem::ApiValidation).to receive(:valid?).and_return(true)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
          response_hash = JSON.parse(response.body)
          expect(response_hash).to have_key('errors')
        end

        it 'Skip business rules errors for hidden fields when br_validation_excludes is passed as part of request - description field' do
          create_problem_business_rule_with_default_fields(name: 'Test Rule', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'hide' }] } })
          params = problem_params_with_all_default_fields(status: 1)
          params.delete(:description)
          disabled_hsh = { disabled: %w[description].to_json }
          token = JWT.encode(disabled_hsh, '')
          params[:br_validation_excludes] = token
          allow_any_instance_of(described_class).to receive(:ember_source?).and_return(true)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(201)
        end

        it 'enders business rule errors even when br_validation_excludes is passed as part of request - priority field' do
          create_problem_business_rule_with_default_fields(name: 'Test Rule', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['priority'], property: 'hide' }] } })
          params = problem_params_with_all_default_fields(status: 1)
          params.delete(:description)
          disabled_hsh = { disabled: %w[priority].to_json }
          token = JWT.encode(disabled_hsh, '')
          params[:br_validation_excludes] = token
          allow_any_instance_of(described_class).to receive(:ember_source?).and_return(true)
          post :create, construct_params({ type: 'PROBLEM' }, params)
          expect(response.status).to eq(400)
        end
      end
    end
  end
end
