# frozen_string_literal: true

require 'spec_helper'
require_relative '../../support/routes_helper'

describe Admin::WorkflowsController, type: :controller do
  setup :activate_authlogic
  include RoutesHelper
  include TicketHelper
  include WorkflowsHelper
  include WorkspaceHelper
  include SendEmailTransformerHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include Itil::BoLegoHelper
  include ItamSpecHelper

  before(:each) do
    login_admin
  end

  before_all do
    @account.features.workflow.create
  end

  it "should post feedback" do
    post :orch_center_feedback, params: { feedback: 'test' }
    expect(response.status).to be(200)
    response.should render_template 'feedback_template'
  end

  context 'workflow filter' do

    it 'Should test wf_filter' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1,
                                   additional_config: { 1 => { c: '1', r: '1' }, 70_001 => { c: '2', r: '1' } } })
      filter_query = { "workflow_type": 0, "module": 1 }
      obj = Object.new.extend(Workflow::WorkflowFilters)
      allow(obj).to receive(:params).and_return({ 'search_term' => "test'".to_json })
      allow(obj).to receive(:workflow_list_from_es).and_return(workflow)
      obj.safe_send(:search_from_esv2, filter_query)
      allow(obj).to receive(:params).and_return({ 'search_term' => 'test\\'.to_json })
      response = obj.safe_send(:search_from_esv2, filter_query)
      expect(response.eql?(workflow)).to be_eql(true)
    end

    it 'Should test wf_filter' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1,
                                   additional_config: { 1 => { c: '1', r: '1' }, 70_001 => { c: '2', r: '1' } } })
      filter_query = { "workflow_type": 0, "module": 1 }
      obj = Object.new.extend(Workflow::WorkflowFilters)
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([workflow])
      response = obj.safe_send(:search_from_es, filter_query, 1, 100)
      expect(response.eql?([workflow])).to be_eql(true)
    end

    it 'Should test wf_filter' do
      obj = Object.new.extend(Workflow::WorkflowFilters)
      parameters = {}
      val = obj.safe_send(:filter_time_range, 'created_at', { months_ago: 6 }, 'db', parameters)
      expect((' created_at > :months_ago1 AND created_at < :months_ago2').eql?(val)).to be_eql(true)
      expect(parameters[:months_ago1]).to be_eql(Time.zone.now.ago(6.months).beginning_of_day.utc.iso8601)
      expect(parameters[:months_ago2]).to be_eql(Time.zone.now.utc.iso8601)
      val1 = obj.safe_send(:filter_time_range, 'created_at', { "test": 6 }, 'db')
      expect(val1.eql?(nil)).to be_eql(true)
    end

    it 'Should test wf_filter' do
      obj = Object.new.extend(Workflow::WorkflowFilters)
      workflow = create_workflow({ account_id: @account.id, module_id: 1,
                                   additional_config: { 1 => { c: '1', r: '1' }, 70_001 => { c: '2', r: '1' } } })
      workflow_ids = [workflow.id]
      parent_list = []
      child_hash = {}
      allow_any_instance_of(Workflow::WfBase).to receive(:parent_id).and_return(workflow.id)
      val = obj.safe_send(:add_child_wf, workflow, workflow_ids, parent_list, child_hash)
      expect(val.eql?(workflow)).to be_eql(true)
    end

    it 'Should test wf_filter' do
      obj = Object.new.extend(Workflow::WorkflowFilters)
      val = obj.safe_send(:filter_workflow_type, 1, 'db')
      expect(('workflow_type IS NOT NULL').eql?(val)).to be_eql(true)
      val1 = obj.safe_send(:filter_workflow_type, 2, 'db')
      expect(val1.eql?(nil)).to be_eql(true)
    end

    it 'should test wf_filter' do
      obj = Object.new.extend(Workflow::WorkflowFilters)
      allow(obj).to receive(:search_from_es).and_return(Search::V2::PaginationWrapper.new([], {total_entries: 0}))
      allow(obj).to receive(:params).and_return({ 'search_term' => 'test' })
      obj.safe_send(:workflow_list_from_es, 'test')
      allow(obj).to receive(:params).and_return({})
      response = obj.safe_send(:workflow_list_from_es, "test")
      expect(response.eql?([])).to be_eql(true)
    end

    it 'should list send_email_to_group in actions if quick_win flag enabled' do
      Workspace.primary_workspace
      obj = Object.new.extend(Va::WfAutomationDefinition)
      workflow = create_workflow({ account_id: @account.id, module_id: 1,
                                   additional_config: { 1 => { c: '1', r: '1' }, 70_001 => { c: '2', r: '1' } } })
      obj.instance_variable_set(:@workflow, workflow)
      result = obj.safe_send(:task_action_ws_choices, 'ticket')
      expect(result.flatten.first).to be_eql(0)
      workflow.module_id = 6
      workflow.save!
      obj.instance_variable_set(:@workflow, workflow.reload)
      result = obj.safe_send(:task_action_ws_choices, 'ittask')
      expect(result.flatten.first.eql?(0)).to be_eql(false)
    end

    it 'should test wf_filter' do
      obj = Object.new.extend(Workflow::WorkflowFilters)
      query = { "workflow_type": 0, "module": 1 }
      response = obj.safe_send(:construct_query, query, 'search')
      expect(response[:query].eql?('(workflow_type:null) AND (module_id: 1) AND (-status: 4)')).to be_eql(true)
    end
  end

  context 'collect placeholders' do
    it "should collect placeholders" do
      post :collect_placeholders, format: :json, params: { body: "{{ ticket.id | truncate: 10 }}"}
      resp_body = JSON.parse(response.body)
      resp_body["placeholders"].should eql ["ticket.id"]

      post :collect_placeholders, format: :json, params: { body: "{{ ticket.id | plus: 3 }}"}
      resp_body = JSON.parse(response.body)
      resp_body["placeholders"].should eql ["ticket.id"]

      post :collect_placeholders, format: :json, params: { body: "{% assign value = {{ticket.ri_84_cf_department}} | split: '|' %} {{value1}}"}
      resp_body = JSON.parse(response.body)
      resp_body["placeholders"].should eql %w[ticket.ri_84_cf_department value1]

      post :collect_placeholders, format: :json, params: {
        body: "{{ ticket.id | append: ticket.subject }}"
      }
      resp_body = JSON.parse(response.body)
      resp_body["placeholders"].should =~ %w[ticket.id ticket.subject]

      post :collect_placeholders, format: :json, params: {
        body: "{{ ticket.description | append: 'World' }} "
      }
      resp_body = JSON.parse(response.body)
      resp_body["placeholders"].should =~ %w[ticket.description]
    end

    it "should collect placeholders from Liquid::Variable with special patterns" do
      post :collect_placeholders, format: :json, params: {
        body: "{{ item[L1.counter] }}"
      }
      resp_body = JSON.parse(response.body)
      expect(resp_body["placeholders"]).to include("item[L1.counter]")

      post :collect_placeholders, format: :json, params: {
        body: "{{ items[0] }}"
      }
      resp_body = JSON.parse(response.body)
      expect(resp_body["placeholders"]).not_to include("items[0]")
    end
  end

  describe '#wf_placeholders' do
    let(:workflow) do
      create_workflow(
        account_id: @account.id,
        module_id: 1,
        additional_config: { 1 => { c: '1', r: '1' } }
      )
    end

    let(:obj) { Admin::WorkflowsController.new }

    before do
      obj.instance_variable_set(:@workflow, workflow)
      obj.instance_variable_set(:@request_host, @account.full_domain)
    end

    context 'when ITIL placeholders are enabled' do
      before do
        # Point directly to your ITSM BaseConfiguration module
        allow(WorkspaceStrategies::Helpers::Workflow::Itsm::BaseConfiguration)
          .to receive(:fetch).with('itil_placeholders?').and_return(true)
      end

      it 'merges ITIL-specific placeholders into the hash' do
        placeholders = obj.wf_placeholders
        expect(placeholders).to include(
                                  :change,
                                  :release,
                                  :problem,
                                  :parent_change_ticket,
                                  :parent_change_problem
                                )
      end
    end

    context 'when ITIL placeholders are disabled' do
      before do
        allow(WorkspaceStrategies::Helpers::Workflow::Itsm::BaseConfiguration)
          .to receive(:fetch).with('itil_placeholders?').and_return(false)
      end

      it 'does not merge ITIL-specific placeholders' do
        placeholders = obj.wf_placeholders
        expect(placeholders).not_to include(
                                      :change,
                                      :release,
                                      :problem,
                                      :parent_change_ticket,
                                      :parent_change_problem
                                    )
      end
    end
  end

  context 'scheduled workflow' do
    it "must remove event performer placeholders if workflow is scheduled" do
      allow_any_instance_of(Account).to receive(:wf_quick_wins?).and_return(true)
      Workspace.primary_workspace
      workflow = create_workflow({ account_id: @account.id, module_id: 1,
                                   additional_config: { 1 => { c: '1', r: '1' }, 70_001 => { c: '2', r: '1' } } })
      obj2 = Admin::WorkflowsController.new
      obj2.instance_variable_set(:@workflow, workflow)
      obj2.instance_variable_set(:@request_host, @account.full_domain)
      allow_any_instance_of(Workflow::WfBase).to receive(:scheduled?).and_return(true)
      expect(obj2).to receive(:remove_event_pf_placeholder).once
      obj2.wf_placeholders
    end

    it "does not remove event performer placeholders if workflow is not scheduled" do
      allow_any_instance_of(Account).to receive(:wf_quick_wins?).and_return(true)
      Workspace.primary_workspace
      workflow = create_workflow({ account_id: @account.id, module_id: 1,
                                   additional_config: { 1 => { c: '1', r: '1' }, 70_001 => { c: '2', r: '1' } } })
      obj2 = Admin::WorkflowsController.new
      obj2.instance_variable_set(:@workflow, workflow)
      obj2.instance_variable_set(:@request_host, @account.full_domain)
      allow_any_instance_of(Workflow::WfBase).to receive(:scheduled?).and_return(false)
      allow(obj2).to receive(:remove_event_pf_placeholder)
      expect(obj2).not_to receive(:remove_event_pf_placeholder)
      obj2.wf_placeholders
    end

    it "must call remove_actions_sch_wf if the workflow is scheduled" do
      actions_hash = [ { name: -1, value: "---------------------"}]
      workflow = create_workflow({ account_id: @account.id, module_id: 1,
                                   additional_config: { 1 => { c: '1', r: '1' }, 70_001 => { c: '2', r: '1' } } })
      obj2 = Admin::WorkflowsController.new
      obj2.instance_variable_set(:@workflow, workflow)
      obj2.instance_variable_set(:@request_host, @account.full_domain)
      allow(obj2).to receive(:child_ticket_actions).and_return(actions_hash)
      allow_any_instance_of(Workflow::WfBase).to receive(:scheduled?).and_return(true)
      expect(obj2).to receive(:remove_actions_sch_wf).with(actions_hash)
      obj2.send(:associated_ticket_actions)
    end

    it "does not call remove_actions_sch_wf if the workflow is not scheduled" do
      actions_hash = [ { name: -1, value: "---------------------"}]
      workflow = create_workflow({ account_id: @account.id, module_id: 1,
                                   additional_config: { 1 => { c: '1', r: '1' }, 70_001 => { c: '2', r: '1' } } })
      obj2 = Admin::WorkflowsController.new
      obj2.instance_variable_set(:@workflow, workflow)
      obj2.instance_variable_set(:@request_host, @account.full_domain)
      allow(obj2).to receive(:child_ticket_actions).and_return(actions_hash)
      allow_any_instance_of(Workflow::WfBase).to receive(:scheduled?).and_return(false)
      allow(obj2).to receive(:remove_actions_sch_wf)
      expect(obj2).not_to receive(:remove_actions_sch_wf)
      obj2.send(:associated_ticket_actions)
    end

    it 'must call remove_filters_sch_wf in filter_list if the workflow is scheduled' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1,
                                   additional_config: { 1 => { c: '1', r: '1' }, 70_001 => { c: '2', r: '1' } } })
      obj2 = Admin::WorkflowsController.new
      obj2.instance_variable_set(:@workflow, workflow)
      obj2.instance_variable_set(:@request_host, @account.full_domain)
      obj2.instance_variable_set(:@_url_options, {host: @account.full_domain})
      allow_any_instance_of(Workflow::WfBase).to receive(:scheduled?).and_return(true)
      allow(obj2).to receive(:ticket_filters_def).and_return(true)
      allow(obj2).to receive(:add_custom_filters).and_return(true)
      expect(obj2).to receive(:remove_filters_sch_wf)
      obj2.send(:filter_list)
    end

    it 'does not call remove_filters_sch_wf in filter_list if the workflow is not scheduled' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1,
                                   additional_config: { 1 => { c: '1', r: '1' }, 70_001 => { c: '2', r: '1' } } })
      obj2 = Admin::WorkflowsController.new
      obj2.instance_variable_set(:@workflow, workflow)
      obj2.instance_variable_set(:@request_host, @account.full_domain)
      obj2.instance_variable_set(:@_url_options, {host: @account.full_domain})
      allow_any_instance_of(Workflow::WfBase).to receive(:scheduled?).and_return(false)
      allow(obj2).to receive(:ticket_filters_def).and_return(true)
      allow(obj2).to receive(:add_custom_filters).and_return(true)
      expect(obj2).not_to receive(:remove_filters_sch_wf)
      obj2.send(:filter_list)
    end

    it 'must call remove_actions_sch_wf in actions_list if the workflow is scheduled' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1,
                                   additional_config: { 1 => { c: '1', r: '1' }, 70_001 => { c: '2', r: '1' } } })
      obj2 = Admin::WorkflowsController.new
      obj2.instance_variable_set(:@workflow, workflow)
      obj2.instance_variable_set(:@request_host, @account.full_domain)
      obj2.instance_variable_set(:@_url_options, {host: @account.full_domain})
      allow_any_instance_of(Workflow::WfBase).to receive(:scheduled?).and_return(true)
      allow(obj2).to receive(:ticket_actions_def).and_return([])
      allow(obj2).to receive(:add_custom_actions).and_return(true)
      allow(obj2).to receive(:add_fr_actions).and_return(true)
      expect(obj2).to receive(:remove_actions_sch_wf)
      obj2.send(:actions_list)
    end

    it 'does not call remove_actions_sch_wf in actions_list if the workflow is not scheduled' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1,
                                   additional_config: { 1 => { c: '1', r: '1' }, 70_001 => { c: '2', r: '1' } } })
      obj2 = Admin::WorkflowsController.new
      obj2.instance_variable_set(:@workflow, workflow)
      obj2.instance_variable_set(:@request_host, @account.full_domain)
      obj2.instance_variable_set(:@_url_options, {host: @account.full_domain})
      allow_any_instance_of(Workflow::WfBase).to receive(:scheduled?).and_return(false)
      allow(obj2).to receive(:ticket_actions_def).and_return([])
      allow(obj2).to receive(:add_custom_actions).and_return(true)
      allow(obj2).to receive(:add_fr_actions).and_return(true)
      expect(obj2).not_to receive(:remove_actions_sch_wf)
      obj2.send(:actions_list)
    end
  end

  it "should test validate v1 url" do
    allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(false)
    post :validate_v1_url, format: :json, params: {}
    result = JSON.parse(response.body)
    expect(result["access_denied"]).to be_eql(true)

    post :validate_v1_url, format: :json, params: { "type": "webrequest" , "data": { "url": "lighthouse.com/itil/problems"}}
    result = JSON.parse(response.body)
    expect(result["access_denied"]).to be_eql(true)

    allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(true)
    post :validate_v1_url, format: :json, params: { "type": "webrequest" , "data": { "url": "lighthouse.com/itil/problems"}}
    expect(response.status).to be(400)
    expect(JSON.parse(response.body)['status']).to be_eql(false)

    post :validate_v1_url, format: :json, params: { "data": { "actions": [{ "name": "trigger_webhook", "id":102, "url": "lighthouse.com/itil/problems"}, {"name": "priority"}]}}
    expect(response.status).to be(400)
    expect(JSON.parse(response.body)['status']).to be_eql(false)

    post :validate_v1_url, format: :json, params: { "type": "webrequest" , "data": { "url": "lighthouse.com/verion_check"}}
    expect(response.status).to be(200)
    expect(JSON.parse(response.body)['status']).to be_eql(true)

    post :validate_v1_url, format: :json, params: {}
    expect(response.status).to be(200)
    expect(JSON.parse(response.body)['status']).to be_eql(true)
  end

  context '#reorder list' do
    it "should redirect to workflow reorder page" do
      response = get :reorder, format: :html, params: { module_type: 'ticket', workspace_id: Workspace.primary_workspace.display_id }
      expect(response.status).to be(200)
      expect(response).to render_template "admin/workflows/reorder"
    end

    it "should not go to workflow reorder page with esm and improper query params" do
      response = get :reorder, format: :html, params: { module_type: 'ticket' }
      expect(response.status).to be(302)
    end
  end

  it "returns all functions and operators when er_wf_int_of_exp is true" do
    allow(Account.current).to receive(:er_wf_int_of_exp?).and_return(true)
    controller = Admin::WorkflowsController.new
    result = controller.send(:fetch_expression_operations)
    expect(result[:functions]).to eql(Va::Expression::Constants::EXPR_FUNCTIONS)
    expect(result[:operators]).to eql(Va::Expression::Constants::EXPR_OPERATIONS)
  end

  it "excludes :intOf from functions when er_wf_int_of_exp is false" do
    allow(Account.current).to receive(:er_wf_int_of_exp?).and_return(false)
    controller = Admin::WorkflowsController.new
    result = controller.send(:fetch_expression_operations)
    expect(result[:functions]).to eql(Va::Expression::Constants::EXPR_FUNCTIONS.except(:intOf))
    expect(result[:operators]).to eql(Va::Expression::Constants::EXPR_OPERATIONS)
  end

  context 'send email_to v3 cases' do
    it 'should get the send_email_to presentable data with feature enabled' do
      lookup_data = { id: Faker::Number.number(digits: 2), name: Faker::Name.name }
      act_hash = construct_act_hash(
        email_to: construct_email_hash(lookup_data: [lookup_data[:name]])
      )
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      allow(wf_automation_obj).to receive(:meta_lookup_actions).and_return(lookup_data[:id])
      result = wf_automation_obj.safe_send(:actionable_lookup_details, { name: 'send_email_to', actions: [act_hash]})
      expect(result.first[:email_to]['lookup_data']).to eql(lookup_data[:id])
    ensure
    end

    it 'should get the send_email_to presentable data with feature disabled' do
      lookup_data = { id: Faker::Number.number(digits: 2), name: Faker::Name.name }
      act_hash = construct_act_hash(
        email_to: construct_email_hash(lookup_data: [lookup_data[:name]])
      )
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      allow(wf_automation_obj).to receive(:meta_lookup_actions).and_return(lookup_data[:id])
      result = wf_automation_obj.safe_send(:actionable_lookup_details, { name: 'send_email_to', actions: [act_hash]})
      expect(result.first[:email_to]['lookup_data']).to eql(lookup_data[:id])
      wf_automation_obj.safe_send(:actionable_lookup_details, { name: Faker::Name.name }) # return nil
    end
  end

  context 'Activaton - Deactivation' do
    before(:each) do
      @obj = Object.new.extend(Workflow::SeedWfMethods)
      @obj.instance_variable_set(:@account, Account.current)
      @args = { name: 'seeded_workflow', status: 2, module_id: 1, workspace_id: 2 }
      @system_user = double('system_user',
        id: 0,
        name: 'System User',
        email: 'system@example.com',
        user_role: User::USER_TYPE_CODE[:system_user],
        account_id: Account.current.id,
        account: Account.current,
        deleted?: false,
        system_user?: true
      )
      allow(User).to receive(:current).and_return(@system_user)
    end

    it 'Should seed activation info' do
      result = @obj.safe_send(:create_workflow, @args, 0)
      expect(result.activated_at).to be_nil
      expect(result.deactivated_at.nil?).to eq(false)
      expect(result.activated_by).to be_nil
      expect(result.deactivated_by).to eq(Workflow::SeedWfMethods::SYSTEM_USER_ID)

      result.destroy
      @args[:status] = 1
      result = @obj.safe_send(:create_workflow, @args, 0)
      expect(result.activated_at.nil?).to eq(false)
      expect(result.activated_by).to eq(Workflow::SeedWfMethods::SYSTEM_USER_ID)
      expect(result.deactivated_at).to be_nil
      expect(result.deactivated_by).to be_nil
    ensure
      result.destroy if result
    end
  end

  describe '#reader_preview' do
    let(:workspace) { Workspace.primary_workspace }
    let(:workflow) { create_workflow({ account_id: @account.id, module_id: 1 }) }

    before do
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(controller).to receive(:current_account).and_return(@account)
      allow(controller).to receive(:current_user).and_return(User.current)
      controller.instance_variable_set(:@workflow, workflow)
      fake_routes do
        post 'reader_preview' => 'admin/workflows#reader_preview'
      end
    end

    it 'returns the correct error message if params[:all] is missing' do
      post :reader_preview, format: :json, params: {}
      expect(response.status).to eq(200)
      body = JSON.parse(response.body)
      expect(body.dig("errors")).to eq("Please select conditions to preview Reader result")
    end

    it 'handles valid order_by and sort_by params gracefully for assets' do
      hardware_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware])
      asset_names = ["mac book", "mac book pro", "air pods", "air pods pro", "samsung tab"]
      assets = []
      5.times do |i|
        (assets << create_config_item(name: asset_names[i], ci_type_id: hardware_type.id, level_field_attributes: ({ "serial_number_#{hardware_type.id}": ("HNS34435-#{i}") })))
      end
      post :reader_preview, format: :json, params: { all: { '0' => { name: 'name', value: 'air pods' } }, evaluate_type: 'assets', order_by: 'desc', sort_by: 'updated_at' }
      expect(response.status).to eq(200)
      body = JSON.parse(response.body)
      expect(body.dig("data").dig("Display Name")).to eq("air pods")
    end

    it 'handles valid order_by and sort_by params gracefully for custom objects' do
      test_bo, _local_entity = create_test_bo
      post :reader_preview, format: :json, params: { all: { '0' => { name: 'bo_display_id', operator: 'is', value: '1' } }, evaluate_on: test_bo.id, evaluate_type: 'custom_objects', order_by: 'desc', sort_by: 'bo_created_at' }
      expect(response.status).to eq(200)
    end

    it 'handles valid order_by but invalid sort_by params gracefully' do
      hardware_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware])
      asset_names = ["mac book", "mac book pro", "air pods", "air pods pro", "samsung tab"]
      assets = []
      5.times do |i|
        (assets << create_config_item(name: asset_names[i], ci_type_id: hardware_type.id, level_field_attributes: ({ "serial_number_#{hardware_type.id}": ("HNS34435-#{i}") })))
      end
      post :reader_preview, format: :json, params: { all: { '0' => { name: 'name', value: 'mac book' } }, evaluate_type: 'assets', order_by: 'invalid', sort_by: 'updated_at' }
      expect(response.status).to eq(200)
      body = JSON.parse(response.body)
      expect(body.dig("data").dig("Display Name")).to eq("mac book")
    end

    it 'handles invalid sort_by and order_by params gracefully' do
      hardware_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware])
      asset_names = ["mac book", "mac book pro", "air pods", "air pods pro", "samsung tab"]
      assets = []
      5.times do |i|
        (assets << create_config_item(name: asset_names[i], ci_type_id: hardware_type.id, level_field_attributes: ({ "serial_number_#{hardware_type.id}": ("HNS34435-#{i}") })))
      end
      post :reader_preview, format: :json, params: { all: { '0' => { name: 'name', value: 'mac book' } }, evaluate_type: 'assets', order_by: 'invalid', sort_by: 'invalid' }
      expect(response.status).to eq(200)
      body = JSON.parse(response.body)
      expect(body.dig("data").dig("Display Name")).to eq("mac book")
    end

    it 'handles param which is not present in the list' do
      hardware_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware])
      asset_names = ["mac book", "mac book pro", "air pods", "air pods pro", "samsung tab"]
      assets = []
      5.times do |i|
        (assets << create_config_item(name: asset_names[i], ci_type_id: hardware_type.id, level_field_attributes: ({ "serial_number_#{hardware_type.id}": ("HNS34435-#{i}") })))
      end
      post :reader_preview, format: :json, params: { all: { '0' => { name: 'name', value: 'iphone' } }, evaluate_type: 'assets', order_by: 'desc', sort_by: 'updated_at' }
      expect(response.status).to eq(200)
      body = JSON.parse(response.body)
      expect(body.dig("data")).to eq({})
    end

    it 'adds tag using ticket subject with the less than symbol' do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      workflow = create_workflow(account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'])
      create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'ticket is updated', node_label: 'Add tag', event: { name: 'ticket_action', value: 'update' }, action: { name: 'add_tag', value: '{{ticket.subject}}', field_type: 'placeholder_text' } }
      update_workflow(workflow, create_params)
      workflow.reload
      ticket_subject = "Quote < span"
      ticket = nil

      Sidekiq::Testing.inline! do
        ticket = create_ticket(subject: ticket_subject)
        ticket.update(status: ::Ticket::TicketField::TicketStatus::PENDING)
        ticket.save!
      end

      tag_names = ticket.tags.map(&:name)
      expect(tag_names).to include(RailsFullSanitizer.sanitize(ticket_subject.dup))
      workflow.destroy
      ticket.destroy
    end

    it 'adds multiple tags when value is already an array' do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      workflow = create_workflow(account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'])
      tag_array = ['support', 'urgent < issue', 'critical']
      create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'ticket is updated', node_label: 'Add tag', event: { name: 'ticket_action', value: 'update' }, action: { name: 'add_tag', value: tag_array, field_type: 'custom_array' } }
      update_workflow(workflow, create_params)
      workflow.reload
      ticket = nil

      Sidekiq::Testing.inline! do
        ticket = create_ticket(subject: 'Array test ticket')
        ticket.update(status: ::Ticket::TicketField::TicketStatus::PENDING)
        ticket.save!
      end

      tag_names = ticket.tags.map(&:name)
      sanitized_tags = tag_array.map { |tag| RailsFullSanitizer.sanitize(tag.dup) }
      expect(tag_names).to include(*sanitized_tags)
      workflow.destroy
      ticket.destroy
    end

    context 'advanced itam entities' do

      context 'when itam_powered_from_device42 flag is disabled' do
        before(:each) do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
        end

        it 'should return empty response for inventory asset when flag is not enabled' do
          post :reader_preview, format: :json, params: { all: { '0' => { name: 'id',  operator: 'is', value: '1' } }, evaluate_type: 'inventory_assets', order_by: 'c', sort_by: 'updated_at' }
          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body.dig('data')).to eq({})
        end
      end

      context 'when itam_powered_from_device42 flag is enabled' do

        before(:each) do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        end

        it 'should return reader preview for inventory asset record matching filters' do
          stub_reader_response('Itam::Services::Cmdb::AssetsReader', stubbed_inventory_assets_reader_response)
          stub_fields_response('asset', stubbed_asset_fields_from_itam)
          post :reader_preview, format: :json, params: { all: { '0' => { name: 'name', operator: 'is', value: 'test asset 1' }, '1' => { name: 'id', operator: 'is', value: '1' } }, evaluate_type: 'inventory_assets', order_by: 'DESC', sort_by: 'updated_at' }
          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body.dig('data')).to eq(expected_asset_preview_reader_result)
        end

        it 'should return reader preview for inventory device record  matching filters' do
          stub_reader_response('Itam::Services::Cmdb::DevicesReader', stubbed_inventory_devices_reader_response)
          stub_fields_response('device', stubbed_device_fields_from_itam)
          post :reader_preview, format: :json, params: { all: { '0' => { name: 'name', operator: 'is', value: 'test device 1' }, '1' => { name: 'id', operator: 'is', value: '1' } }, evaluate_type: 'inventory_devices', order_by: 'ASC', sort_by: 'created_at' }
          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body.dig('data')).to eq(expected_device_preview_reader_result)
        end

        it 'should return reader preview for inventory resource record  matching filters' do
          stub_reader_response('Itam::Services::Cmdb::ResourcesReader', stubbed_inventory_resources_reader_response)
          stub_fields_response('resource', stubbed_resource_fields_from_itam)
          post :reader_preview, format: :json, params: { all: { '0' => { name: 'name', operator: 'is', value: 'test resource 1' }, '1' => { name: 'id', operator: 'is', value: '1' } }, evaluate_type: 'inventory_resources', order_by: 'ASC', sort_by: 'created_at' }
          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body.dig('data')).to eq(expected_resource_preview_reader_result)
        end

        it 'should return empty response for reader preview when no record is returned matching filters' do
          stub_reader_response('Itam::Services::Cmdb::AssetsReader', { 'assets' => []})
          stub_fields_response('asset', stubbed_asset_fields_from_itam)
          post :reader_preview, format: :json, params: { all: { '0' => { name: 'name', operator: 'is', value: 'test invalid' }, '1' => { name: 'id', operator: 'is', value: '1994949' } }, evaluate_type: 'inventory_assets', order_by: 'DESC', sort_by: 'updated_at' }
          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body.dig('data')).to eq({})
        end
      end

    end

  end

  describe '#preview_co_data' do
    let(:user) { create(:user) }
    let(:account) { create(:account) }
    let(:workspace) { create(:workspace) }
    let(:bo_id) { 1 }
    let(:field_hash) do
      {
        'number_field' => 1,
        'date_field' => 2,
        'date_time_field' => 3,
        'string_field' => 4
      }
    end
    let(:lego_entity) { double('LegoEntity') }
    let(:lego_entity_data) { double('LegoEntityData') }
    let(:params_all) do
      {
        '0' => { name: 'number_field', value: '42' },
        '1' => { name: 'string_field', value: 'foo' }
      }
    end

    before do
      allow(controller).to receive(:params).and_return(
        sort_by: 'id',
        order_by: 'asc',
        evaluate_on: bo_id,
        all: params_all
      )
      allow(controller).to receive(:field_hash).with(bo_id)
                                               .and_return([{}, field_hash, lego_entity, lego_entity_data])
      allow(lego_entity).to receive(:present?).and_return(true)
      allow(controller).to receive(:change_reader_query)
      allow(Lego::LegoRecord).to receive(:where).and_return(double(data: [double(data: { number_field: 42, string_field: 'foo' })]))
      allow(controller).to receive(:field_value).and_return({ number_field: 42, string_field: 'foo' })
      allow(controller).to receive(:reader_fields).with(bo_id).and_return([[{ placeholder_value: 'number_field', placeholder_name: 'number_field' }, { placeholder_value: 'string_field', placeholder_name: 'string_field' }]])
    end

    it 'returns a hash with the correct field values' do
      result = controller.send(:preview_co_data)
      expect(result).to eq({ 'number_field' => 42, 'string_field' => 'foo' })
    end

    context 'Rspec for Workflow Filters' do
      it 'Should test add_child_wf when parent_id is not in workflow_ids' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        workflow = create_workflow({ account_id: @account.id, module_id: 1,
                                     additional_config: { 1 => { c: '1', r: '1' }, 70_001 => { c: '2', r: '1' } } })
        workflow_ids = [999]
        parent_list = []
        child_hash = {}
        workflow.parent_id = 888
        obj.safe_send(:add_child_wf, workflow, workflow_ids, parent_list, child_hash)
        expect(workflow.parent_id).to be_nil
        expect(parent_list).to include(workflow)
        expect(child_hash).to be_empty
      end

      it 'should test construct_wf_filter with successful search_from_esv2 without search_term' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        query = { "workflow_type": 0, "module": 1 }
        expected_result = double('es_result')
        allow(obj).to receive(:build_search_query_action).with(:workflow_type, 0).and_return("(workflow_type:null)")
        allow(obj).to receive(:build_search_query_action).with(:module, 1).and_return("(module_id: 1)")
        allow(obj).to receive(:build_db_query_action).and_return(nil)
        allow(obj).to receive(:workspace_display_ids).and_return([1, 2])
        allow(obj).to receive(:params).and_return({})
        allow(obj).to receive(:workflow_list_from_es).with('(workflow_type:null) AND (module_id: 1) AND (-status: 4) AND (workspace_id: 1 OR workspace_id: 2)').and_return(expected_result)
        result = obj.safe_send(:construct_wf_filter, query)
        expect(result).to eq(expected_result)
      end

      it 'should test construct_wf_filter with successful search_from_esv2 with search_term containing backslashes' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        query = { "workflow_type": 0, "module": 1 }
        expected_result = double('es_result')
        search_term_json = 'test\\search\\term'
        allow(obj).to receive(:build_search_query_action).with(:workflow_type, 0).and_return("(workflow_type:null)")
        allow(obj).to receive(:build_search_query_action).with(:module, 1).and_return("(module_id: 1)")
        allow(obj).to receive(:workspace_display_ids).and_return([1, 2])
        allow(obj).to receive(:params).and_return({ 'search_term' => search_term_json })
        allow(JSON).to receive(:parse).with(search_term_json).and_return('test\\search\\term')
        allow(obj).to receive(:workflow_list_from_es).with("~name,description: 'test\\\\search\\\\term' AND (workflow_type:null) AND (module_id: 1) AND (-status: 4) AND (workspace_id: 1 OR workspace_id: 2)").and_return(expected_result)
        result = obj.safe_send(:construct_wf_filter, query)
        expect(result).to eq(expected_result)
      end

      it 'should test construct_wf_filter with successful search_from_esv2 with search_term containing single quotes' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        query = { "workflow_type": 0, "module": 1 }
        expected_result = double('es_result')
        search_term_json = "test'search'term"
        allow(obj).to receive(:build_search_query_action).with(:workflow_type, 0).and_return("(workflow_type:null)")
        allow(obj).to receive(:build_search_query_action).with(:module, 1).and_return("(module_id: 1)")
        allow(obj).to receive(:workspace_display_ids).and_return([1, 2])
        allow(obj).to receive(:params).and_return({ 'search_term' => search_term_json })
        allow(JSON).to receive(:parse).with(search_term_json).and_return("test'search'term")
        # Single quotes are escaped with backslashes
        allow(obj).to receive(:workflow_list_from_es).with("~name,description: 'test\\'search\\'term' AND (workflow_type:null) AND (module_id: 1) AND (-status: 4) AND (workspace_id: 1 OR workspace_id: 2)").and_return(expected_result)
        result = obj.safe_send(:construct_wf_filter, query)
        expect(result).to eq(expected_result)
      end

      it 'should test construct_wf_filter with successful search_from_esv2 with search_term containing mixed backslashes and quotes' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        query = { "workflow_type": 0, "module": 1 }
        expected_result = double('es_result')
        search_term_json = 'test\\search\'term'
        allow(obj).to receive(:build_search_query_action).with(:workflow_type, 0).and_return("(workflow_type:null)")
        allow(obj).to receive(:build_search_query_action).with(:module, 1).and_return("(module_id: 1)")
        allow(obj).to receive(:workspace_display_ids).and_return([1, 2])
        allow(obj).to receive(:params).and_return({ 'search_term' => search_term_json })
        allow(JSON).to receive(:parse).with(search_term_json).and_return('test\\search\'term')
        # Both backslashes and single quotes are properly escaped
        allow(obj).to receive(:workflow_list_from_es).with("~name,description: 'test\\\\search\\'term' AND (workflow_type:null) AND (module_id: 1) AND (-status: 4) AND (workspace_id: 1 OR workspace_id: 2)").and_return(expected_result)
        result = obj.safe_send(:construct_wf_filter, query)
        expect(result).to eq(expected_result)
      end

      it 'should test construct_wf_filter with search_from_esv2 failure falling back to search_from_db without search_term' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        query = { "workflow_type": 0, "module": 1 }
        expected_result = double('db_result')
      allow(obj).to receive(:build_db_query_action) do |key, _val, params|
        case key
        when :workflow_type
          "workflow_type IS NULL"
        when :module
          params[:module_id_one] = 1
          "module_id IN (:module_id_one)"
        end
      end
        allow(obj).to receive(:workspace_display_ids).and_return([1, 2])
        allow(obj).to receive(:params).and_return({})
        allow(obj).to receive(:workflow_list_from_es).and_raise(StandardError.new('ES failure'))
        workflows_double = double('workflows')
        allow(Workspace).to receive(:current).and_return(double)
        allow(Workspace.current).to receive(:workflows).and_return(workflows_double)
        allow(workflows_double).to receive(:where).with('workflow_type IS NULL AND module_id IN (:module_id_one)', { module_id_one: 1 }).and_return(expected_result)
        result = obj.safe_send(:construct_wf_filter, query)
        expect(result).to eq(expected_result)
      end

      it 'should test construct_wf_filter with search_from_esv2 failure falling back to search_from_db with search_term' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        query = { "workflow_type": 0, "module": 1 }
        expected_result = double('db_result_with_search')
        search_term_json = 'test search term'
      allow(obj).to receive(:build_db_query_action) do |key, _val, params|
        case key
        when :workflow_type
          "workflow_type IS NULL"
        when :module
          params[:module_id_one] = 1
          "module_id IN (:module_id_one)"
        end
      end
        allow(obj).to receive(:workspace_display_ids).and_return([1, 2])
        allow(obj).to receive(:params).and_return({ 'search_term' => search_term_json })
        allow(JSON).to receive(:parse).with(search_term_json).and_return('test search term')
        allow(obj).to receive(:workflow_list_from_es).and_raise(StandardError.new('ES failure'))
        allow(ActiveRecord::Base).to receive(:sanitize_sql_like).with(search_term_json).and_return(search_term_json)
        workflows_double = double('workflows')
        where_result_double = double('where_result')
        includes_result_double = double('includes_result')
        allow(Workspace).to receive(:current).and_return(double)
        allow(Workspace.current).to receive(:workflows).and_return(workflows_double)
        allow(workflows_double).to receive(:where).with('(name LIKE :like1 OR description LIKE :like1) AND workflow_type IS NULL AND module_id IN (:module_id_one)', { like1: '%test search term%', module_id_one: 1 }).and_return(where_result_double)
        allow(where_result_double).to receive(:includes).with(:last_updated_user).and_return(includes_result_double)
        allow(includes_result_double).to receive(:order_by_position).and_return(expected_result)
        result = obj.safe_send(:construct_wf_filter, query)
        expect(result).to eq(expected_result)
      end

      # Test build_db_query_action and build_in_query methods
      it 'should test build_db_query_action for status query type' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        parameters = {}
        allow(obj).to receive(:build_in_query).with("status", "1,2,3", parameters).and_return(":status_1,:status_2,:status_3")
        allow(Workflow::STATES).to receive(:[]).with(:archive).and_return(4)
        result = obj.safe_send(:build_db_query_action, :status, "1,2,3", parameters)
        expect(result).to eq("status IN (:status_1,:status_2,:status_3) AND status <> :status_archive")
        expect(parameters[:status_archive]).to eq(4)
      end

      it 'should test build_db_query_action for module query type' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        parameters = {}
        allow(obj).to receive(:build_in_query).with("module_id", "1,6", parameters).and_return(":module_id_1,:module_id_6")
        result = obj.safe_send(:build_db_query_action, :module, "1,6", parameters)
        expect(result).to eq("module_id IN (:module_id_1,:module_id_6)")
      end

      it 'should test build_db_query_action for last_updated_user_id query type' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        parameters = {}
        allow(obj).to receive(:build_in_query).with("updated_user", "10,20", parameters).and_return(":updated_user_10,:updated_user_20")
        result = obj.safe_send(:build_db_query_action, :last_updated_user_id, "10,20", parameters)
        expect(result).to eq("last_updated_user_id IN (:updated_user_10,:updated_user_20)")
      end

      it 'should test build_db_query_action for workflow_type query type' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        parameters = {}
        allow(obj).to receive(:filter_workflow_type).with(0, Workflow::WorkflowFilters::SEARCH_KEY[:from_db]).and_return("workflow_type IS NULL")

        result = obj.safe_send(:build_db_query_action, :workflow_type, 0, parameters)

        expect(result).to eq("workflow_type IS NULL")
      end

      it 'should test build_db_query_action for created_at query type' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        parameters = {}
        freeze_time = Time.zone.parse('2024-01-15 12:00:00 UTC')
        allow(Time).to receive(:zone).and_return(double(now: freeze_time))
        result = obj.safe_send(:build_db_query_action, :created_at, { months_ago: 6 }, parameters)
        # This should call filter_time_range -> filter_months_ago with SEARCH_KEY[:from_db]
        expected_query = " created_at > :months_ago1 AND created_at < :months_ago2"
        expect(result).to eq(expected_query)
        expect(parameters[:months_ago1]).to eq(freeze_time.ago(6.months).beginning_of_day.utc.iso8601)
        expect(parameters[:months_ago2]).to eq(freeze_time.utc.iso8601)
      end

      it 'should test build_db_query_action for updated_at query type' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        parameters = {}
        result = obj.safe_send(:build_db_query_action, :updated_at, { time_range: '2023-01-01 - 2023-12-31' }, parameters)
        expected_query = " updated_at > :range1 AND updated_at < :range2"
        expect(result).to eq(expected_query)
        expect(parameters[:range1]).to eq(DateTime.parse('2023-01-01').beginning_of_day.strftime("%Y-%m-%dT%H:%M:%SZ"))
        expect(parameters[:range2]).to eq(DateTime.parse('2023-12-31').at_end_of_day.strftime("%Y-%m-%dT%H:%M:%SZ"))
      end

      # Test the else case (implicit nil return) for filter_months_ago and filter_range
      it 'should test filter_months_ago returns nil for invalid construct_from' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        parameters = {}
        result = obj.safe_send(:filter_months_ago, 'created_at', 6, 'invalid_construct_from', parameters)
        # When construct_from doesn't match any when clause, case returns nil
        expect(result).to be_nil
        expect(parameters).to be_empty
      end

      it 'should test filter_range returns nil for invalid construct_from' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        parameters = {}
        result = obj.safe_send(:filter_range, 'updated_at', %w[2023-01-01 2023-12-31], 'invalid_construct_from', parameters)
        # When construct_from doesn't match any when clause, case returns nil
        expect(result).to be_nil
        expect(parameters).to be_empty
      end

      it 'should test build_db_query_action for unsupported query type' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        parameters = {}
        result = obj.safe_send(:build_db_query_action, :unsupported_key, "value", parameters)
        expect(result).to be_nil
      end

      it 'should test build_in_query with empty value' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        parameters = {}
        result = obj.safe_send(:build_in_query, "field", "", parameters)
        expect(result).to eq("")
        expect(parameters).to eq({})
      end

      # Test build_search_query_action and all interconnected methods
      it 'should test build_search_query_action for status query type' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        result = obj.safe_send(:build_search_query_action, :status, "1,2,3")
        expect(result).to eq("(status: 1 OR status: 2 OR status: 3)")
      end

      it 'should test build_search_query_action for module query type' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        result = obj.safe_send(:build_search_query_action, :module, 5)
        expect(result).to eq("(module_id: 5)")
      end

      it 'should test build_search_query_action for last_updated_user_id query type' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        result = obj.safe_send(:build_search_query_action, :last_updated_user_id, "10,20")
        expect(result).to eq("(last_updated_user_id: 10 OR last_updated_user_id: 20)")
      end

      it 'should test build_search_query_action for workflow_type null' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        result = obj.safe_send(:build_search_query_action, :workflow_type, 0)
        expect(result).to eq("(workflow_type:null)")
      end

      it 'should test build_search_query_action for workflow_type not null' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        result = obj.safe_send(:build_search_query_action, :workflow_type, 1)
        expect(result).to eq("(-workflow_type:null)")
      end

      it 'should test build_search_query_action for created_at with months_ago' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        freeze_time = Time.zone.parse('2024-01-15 12:00:00 UTC')
        allow(Time).to receive(:zone).and_return(double(now: freeze_time))
        result = obj.safe_send(:build_search_query_action, :created_at, { months_ago: 6 })
        # Should generate query with dates 6 months ago from frozen time
        expected_start = (freeze_time.ago(6.months).beginning_of_day.utc.iso8601)
        expected_end = freeze_time.utc.iso8601
        expect(result).to eq("( created_at :> '#{expected_start}' AND created_at :< '#{expected_end}')")
      end

      it 'should test build_search_query_action for updated_at with time_range' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        result = obj.safe_send(:build_search_query_action, :updated_at, { time_range: '2023-01-01 - 2023-12-31' })
        # Should generate query with parsed date ranges
        expected_start = DateTime.parse('2023-01-01').beginning_of_day.strftime("%Y-%m-%dT%H:%M:%SZ")
        expected_end = DateTime.parse('2023-12-31').at_end_of_day.strftime("%Y-%m-%dT%H:%M:%SZ")
        expect(result).to eq("( updated_at :> '#{expected_start}' AND updated_at :< '#{expected_end}')")
      end

      it 'should test build_search_query_action for unsupported query type' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        result = obj.safe_send(:build_search_query_action, :unsupported_key, "value")
        expect(result).to be_nil
      end

      it 'returns workflow_type IS NULL when val is 0 and from_db' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        result = obj.safe_send(:filter_workflow_type, 0, Workflow::WorkflowFilters::SEARCH_KEY[:from_db])
        expect(result).to eq('workflow_type IS NULL')
      end

      it 'returns -workflow_type:null when val is 1 and from_search' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        result = obj.safe_send(:filter_workflow_type, 1, Workflow::WorkflowFilters::SEARCH_KEY[:from_search])
        expect(result).to eq('-workflow_type:null')
      end

      it 'should test parse_date_filter returns nil for invalid time parameter' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        result = obj.safe_send(:parse_date_filter, '2023-05-15', 'invalid_time')
        expect(result).to be_nil
      end

      it 'should test workspace_display_ids returns only global workspace ID when Workspace.current.global? is true' do
        obj = Object.new.extend(Workflow::WorkflowFilters)
        # Mock Workspace.current to be global
        global_workspace = double('global_workspace', global?: true)
        allow(Workspace).to receive(:current).and_return(global_workspace)
        result = obj.safe_send(:workspace_display_ids)
        # Should return early with just the global workspace ID (which is 1)
        expect(result).to eq([1])
        expect(result.length).to eq(1)
      end
    end
  end

  context 'mod_specific_nodes' do
    let(:controller) { Admin::WorkflowsController.new }
    let(:workflow) { create_workflow(account_id: Account.current.id, module_id: 1) }

    before do
      allow(Account).to receive(:current).and_return(Account.current)
      allow(User).to receive(:current).and_return(User.current)
      controller.instance_variable_set(:@workflow, workflow)
      controller.instance_variable_set(:@workflow_type, Workflow::Constants::EVENT_BASED_WF_TYPE)
      controller.instance_variable_set(:@wf_params_hash, {
        lookup_feature: false,
        bo_in_grace_period: false,
        orchestration_feature: false,
        subflows_in_grace_period: false
      })
    end

    describe 'base node types' do
      it 'always includes basic workflow node types' do
        allow(controller).to receive(:module_type).and_return(:ticket)

        result = controller.send(:mod_specific_nodes)

        expect(result).to include('event', 'condition', 'action', 'timer')
      end
    end

    describe 'reader node inclusion' do
      context 'when module type is in READER_NODE_MOD' do
        before do
          allow(controller).to receive(:module_type).and_return(:ticket)
          controller.instance_variable_set(:@wf_params_hash, {
            lookup_feature: true,
            bo_in_grace_period: false,
            orchestration_feature: false,
            subflows_in_grace_period: false
          })
        end

        it 'includes reader when lookup_feature is enabled and not in grace period' do
          result = controller.send(:mod_specific_nodes)
          expect(result).to include('reader')
        end

        it 'excludes reader when lookup_feature is disabled' do
          controller.instance_variable_set(:@wf_params_hash, {
            lookup_feature: false,
            bo_in_grace_period: false,
            orchestration_feature: false,
            subflows_in_grace_period: false
          })

          result = controller.send(:mod_specific_nodes)
          expect(result).not_to include('reader')
        end

        it 'excludes reader when in grace period' do
          controller.instance_variable_set(:@wf_params_hash, {
            lookup_feature: true,
            bo_in_grace_period: true,
            orchestration_feature: false,
            subflows_in_grace_period: false
          })

          result = controller.send(:mod_specific_nodes)
          expect(result).not_to include('reader')
        end
      end

      context 'when module type is not in READER_NODE_MOD' do
        it 'excludes reader even when conditions are met' do
          allow(controller).to receive(:module_type).and_return(:unknown_module)
          controller.instance_variable_set(:@wf_params_hash, {
            lookup_feature: true,
            bo_in_grace_period: false,
            orchestration_feature: false,
            subflows_in_grace_period: false
          })

          result = controller.send(:mod_specific_nodes)
          expect(result).not_to include('reader')
        end
      end

      Workflow::Constants::READER_NODE_MOD.each do |module_type|
        context "for #{module_type} module" do
          it 'includes reader when conditions are met' do
            allow(controller).to receive(:module_type).and_return(module_type)
            controller.instance_variable_set(:@wf_params_hash, {
              lookup_feature: true,
              bo_in_grace_period: false,
              orchestration_feature: false,
              subflows_in_grace_period: false
            })

            result = controller.send(:mod_specific_nodes)
            expect(result).to include('reader')
          end
        end
      end
    end

    describe 'orchestration and parser nodes' do
      context 'when module type is not in ORC_PARSER_NODE_MOD' do
        it 'returns only basic nodes without orchestration nodes' do
          allow(controller).to receive(:module_type).and_return(:unknown_module)

          result = controller.send(:mod_specific_nodes)

          expect(result).to eq(%w[event condition action timer])
          expect(result).not_to include('orchestration', 'parser', 'webrequest', 'expression', 'subflow')
        end
      end

      context 'when module type is in ORC_PARSER_NODE_MOD' do
        before do
          allow(controller).to receive(:module_type).and_return(:ticket)
        end

        it 'includes parser, webrequest, and expression nodes' do
          result = controller.send(:mod_specific_nodes)

          expect(result).to include('parser', 'webrequest', 'expression')
        end

        it 'includes orchestration node when orchestration_feature is enabled' do
          controller.instance_variable_set(:@wf_params_hash, {
            lookup_feature: false,
            bo_in_grace_period: false,
            orchestration_feature: true,
            subflows_in_grace_period: false
          })

          result = controller.send(:mod_specific_nodes)
          expect(result).to include('orchestration')
        end

        it 'excludes orchestration node when orchestration_feature is disabled' do
          controller.instance_variable_set(:@wf_params_hash, {
            lookup_feature: false,
            bo_in_grace_period: false,
            orchestration_feature: false,
            subflows_in_grace_period: false
          })

          result = controller.send(:mod_specific_nodes)
          expect(result).not_to include('orchestration')
        end

        Workflow::Constants::ORC_PARSER_NODE_MOD.each do |module_type|
          context "for #{module_type} module" do
            it 'includes orchestration and parser nodes when conditions are met' do
              allow(controller).to receive(:module_type).and_return(module_type)
              controller.instance_variable_set(:@wf_params_hash, {
                lookup_feature: false,
                bo_in_grace_period: false,
                orchestration_feature: true,
                subflows_in_grace_period: false
              })

              result = controller.send(:mod_specific_nodes)
              expect(result).to include('orchestration', 'parser', 'webrequest', 'expression')
            end
          end
        end
      end
    end

    describe 'subflow node inclusion' do
      context 'when subflows are enabled' do
        before do
          allow(controller).to receive(:module_type).and_return(:ticket)
          allow(account).to receive(:er_subflows?).and_return(true)
        end

        it 'includes subflow when workflow is not a subflow type and not in grace period' do
          controller.instance_variable_set(:@workflow_type, Workflow::Constants::EVENT_BASED_WF_TYPE)
          controller.instance_variable_set(:@wf_params_hash, {
            lookup_feature: false,
            bo_in_grace_period: false,
            orchestration_feature: false,
            subflows_in_grace_period: false
          })

          result = controller.send(:mod_specific_nodes)
          expect(result).to include('subflow')
        end

        it 'excludes subflow when workflow is a subflow type' do
          controller.instance_variable_set(:@workflow_type, Workflow::Constants::SUBFLOW_TYPE)
          controller.instance_variable_set(:@wf_params_hash, {
            lookup_feature: false,
            bo_in_grace_period: false,
            orchestration_feature: false,
            subflows_in_grace_period: false
          })

          result = controller.send(:mod_specific_nodes)
          expect(result).not_to include('subflow')
        end
      end

      context 'when subflows are disabled' do
        before do
          allow(controller).to receive(:module_type).and_return(:ticket)
          allow(account).to receive(:er_subflows?).and_return(false)
        end

        it 'excludes subflow even when other conditions are met' do
          controller.instance_variable_set(:@workflow_type, Workflow::Constants::EVENT_BASED_WF_TYPE)
          controller.instance_variable_set(:@wf_params_hash, {
            lookup_feature: false,
            bo_in_grace_period: false,
            orchestration_feature: false,
            subflows_in_grace_period: false
          })

          result = controller.send(:mod_specific_nodes)
          expect(result).not_to include('subflow')
        end
      end
    end

    describe 'complete node combinations' do
      context 'with all features enabled and conditions met' do
        before do
          allow(controller).to receive(:module_type).and_return(:ticket)
          allow(account).to receive(:er_subflows?).and_return(true)
          controller.instance_variable_set(:@workflow_type, Workflow::Constants::EVENT_BASED_WF_TYPE)
          controller.instance_variable_set(:@wf_params_hash, {
            lookup_feature: true,
            bo_in_grace_period: false,
            orchestration_feature: true,
            subflows_in_grace_period: false
          })
        end

        it 'includes all possible node types' do
          result = controller.send(:mod_specific_nodes)

          expected_nodes = %w[event condition action reader timer orchestration parser webrequest expression subflow]

          expect(result).to match_array(expected_nodes)
        end
      end

      context 'with minimal features (non-ORC_PARSER_NODE_MOD module)' do
        before do
          allow(controller).to receive(:module_type).and_return(:unknown_module)
          allow(account).to receive(:er_subflows?).and_return(false)
          controller.instance_variable_set(:@wf_params_hash, {
            lookup_feature: false,
            bo_in_grace_period: false,
            orchestration_feature: false,
            subflows_in_grace_period: false
          })
        end

        it 'includes only basic node types' do
          result = controller.send(:mod_specific_nodes)

          expected_nodes = %w[event condition action timer]

          expect(result).to match_array(expected_nodes)
        end
      end

      context 'with partial features enabled' do
        before do
          allow(controller).to receive(:module_type).and_return(:ticket)
          allow(account).to receive(:er_subflows?).and_return(true)
          controller.instance_variable_set(:@workflow_type, Workflow::Constants::EVENT_BASED_WF_TYPE)
          controller.instance_variable_set(:@wf_params_hash, {
            lookup_feature: false,
            bo_in_grace_period: false,
            orchestration_feature: false,
            subflows_in_grace_period: false
          })
        end

        it 'includes appropriate node types based on enabled features' do
          result = controller.send(:mod_specific_nodes)

          expected_nodes = %w[event condition action timer parser webrequest expression subflow]

          expect(result).to match_array(expected_nodes)
          expect(result).not_to include('reader', 'orchestration')
        end
      end
    end

    describe 'edge cases and error conditions' do
      context 'when @workflow_type is nil' do
        before do
          controller.instance_variable_set(:@workflow_type, nil)
          allow(controller).to receive(:module_type).and_return(:ticket)
          allow(account).to receive(:er_subflows?).and_return(true)
          controller.instance_variable_set(:@wf_params_hash, {
            lookup_feature: false,
            bo_in_grace_period: false,
            orchestration_feature: false,
            subflows_in_grace_period: false
          })
        end

        it 'handles nil workflow_type gracefully' do
          expect { controller.send(:mod_specific_nodes) }.not_to raise_error

          result = controller.send(:mod_specific_nodes)
          expect(result).to include('subflow') # Should include subflow since nil != SUBFLOW_TYPE
        end
      end
    end

    describe 'loop_block node inclusion' do
      context 'when er_wf_loop_node feature is enabled' do
        before do
          allow(Account.current).to receive(:er_wf_loop_node?).and_return(true)
        end

        it 'includes loop_block in mod_specific_nodes' do
          allow(controller).to receive(:module_type).and_return(:ticket)

          result = controller.send(:mod_specific_nodes)

          expect(result).to include('loop_block')
        end

        it 'includes loop_block along with other node types' do
          allow(controller).to receive(:module_type).and_return(:ticket)

          result = controller.send(:mod_specific_nodes)

          expect(result).to include('event', 'condition', 'action', 'timer', 'loop_block')
        end
      end

      context 'when er_wf_loop_node feature is disabled' do
        before do
          allow(Account.current).to receive(:er_wf_loop_node?).and_return(false)
        end

        it 'does not include loop_block in mod_specific_nodes' do
          allow(controller).to receive(:module_type).and_return(:ticket)

          result = controller.send(:mod_specific_nodes)

          expect(result).not_to include('loop_block')
        end

        it 'includes basic node types but not loop_block' do
          allow(controller).to receive(:module_type).and_return(:ticket)

          result = controller.send(:mod_specific_nodes)

          expect(result).to include('event', 'condition', 'action', 'timer')
          expect(result).not_to include('loop_block')
        end
      end
    end

    describe 'method behavior consistency' do
      it 'returns an array' do
        allow(controller).to receive(:module_type).and_return(:ticket)

        result = controller.send(:mod_specific_nodes)
        expect(result).to be_an(Array)
      end

      it 'returns unique node types' do
        allow(controller).to receive(:module_type).and_return(:ticket)

        result = controller.send(:mod_specific_nodes)
        expect(result).to eq(result.uniq)
      end

      it 'maintains consistent order for basic nodes' do
        allow(controller).to receive(:module_type).and_return(:ticket)

        result = controller.send(:mod_specific_nodes)
        basic_nodes = result & %w[event condition action]
        expect(basic_nodes).to eq(%w[event condition action])
      end
    end
  end

  describe '#test_expr_action' do
    before do
      allow(controller).to receive(:construct_render_hash).and_return({ 'ticket' => { 'id' => '123' } })
      allow(controller).to receive(:resolve_expression).and_return({ 'result' => 'test_result' })
      fake_routes do
        post 'test_expr_action' => 'admin/workflows#test_expr_action'
      end
    end

    it 'calls resolve_params when validate is not set' do
      expect(controller).to receive(:resolve_params).with(
        { 'ticket' => { 'id' => '123' } },
        an_instance_of(ActionController::Parameters)
      )

      post :test_expr_action, format: :json, params: { exp_body: '{{ticket.id}}' }

      expect(response.status).to eq(200)
      expect(JSON.parse(response.body)['success']).to be true
    end

    it 'handles Liquid exceptions gracefully' do
      allow(controller).to receive(:resolve_params).and_raise(Liquid::SyntaxError.new('Test error'))

      post :test_expr_action, format: :json, params: { exp_body: '{{invalid syntax}}' }

      expect(response.status).to eq(200)
      expect(JSON.parse(response.body)['success']).to be false
      expect(JSON.parse(response.body)['response']['code']).to eq(2001)
    end
  end

  describe '#wf_params_hash' do
    setup :activate_authlogic
    include TicketHelper
    include WorkflowsHelper
    include WorkspaceHelper

    let(:controller) { Admin::WorkflowsController.new }
    let(:workflow) { create_workflow(account_id: @account.id, module_id: 1) }
    let(:workspace) { Workspace.primary_workspace }

    before(:each) do
      login_admin
      @account.features.workflow.create
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(controller).to receive(:current_account).and_return(@account)
      allow(controller).to receive(:current_user).and_return(User.current)
      controller.instance_variable_set(:@workflow, workflow)
      controller.instance_variable_set(:@orch_apps_obj, { installed_apps: [], non_installed_apps: {} })
    end

    describe 'when options parameter is nil' do
      it 'builds default options hash with all required keys' do
        # Mock all the helper methods
        allow(controller).to receive(:wf_placeholders).and_return({ ticket: 'placeholder_data' })
        allow(controller).to receive(:target_actions).and_return({ ticket: [{ name: 'ticket', value: 'Ticket' }] })
        allow(controller).to receive(:associate_placeholders).and_return({ ticket: [{ name: 'ticket', value: 'Ticket' }] })
        allow(controller).to receive(:events_list).and_return([{ name: 'created', value: 'Created' }])
        allow(controller).to receive(:actions_list).and_return([{ name: 'update_status', value: 'Update Status' }])
        allow(controller).to receive(:filter_list).and_return({ ticket: [{ name: 'status', value: 'Status' }] })
        allow(controller).to receive(:wf_associated_actions).and_return([{ name: 'associated_action' }])
        allow(controller).to receive(:tickets_actions).and_return([{ name: 'ticket_action' }])
        allow(controller).to receive(:module_type).and_return(:ticket)
        allow(controller).to receive(:fetch_config).and_return('entity_meta_data')
        allow(controller).to receive(:all_agents_records).and_return([])
        allow(controller).to receive(:common_params_hsh).and_return({ op_types: 'test' })

        result = controller.send(:wf_params_hash)

        expect(result).to be_a(Hash)
        expect(result).to have_key(:placeholders)
        expect(result).to have_key(:associated_dropdown)
        expect(result).to have_key(:placeholder_dropdown)
        expect(result).to have_key(:events)
        expect(result).to have_key(:actions)
        expect(result).to have_key(:conditions)
        expect(result).to have_key(:associated_actions)
        expect(result).to have_key(:associated_ticket_actions)
        expect(result).to have_key(:entity_meta)
      end

      it 'sets associated_ticket_actions to nil when module_type is not :change' do
        allow(controller).to receive(:module_type).and_return(:ticket)
        allow(controller).to receive_messages(
                               wf_placeholders: {},
                               target_actions: {},
                               associate_placeholders: {},
                               events_list: [],
                               actions_list: [],
                               filter_list: {},
                               wf_associated_actions: [],
                               fetch_config: 'meta',
                               all_agents_records: [],
                               common_params_hsh: {}
                             )

        result = controller.send(:wf_params_hash)

        expect(result[:associated_ticket_actions]).to be_nil
      end

      it 'calls tickets_actions when module_type is :change' do
        allow(controller).to receive(:module_type).and_return(:change)
        allow(controller).to receive(:tickets_actions).and_return([{ name: 'change_ticket_action' }])
        allow(controller).to receive_messages(
                               wf_placeholders: {},
                               target_actions: {},
                               associate_placeholders: {},
                               events_list: [],
                               actions_list: [],
                               filter_list: {},
                               wf_associated_actions: [],
                               fetch_config: 'meta',
                               all_agents_records: [],
                               common_params_hsh: {}
                             )

        result = controller.send(:wf_params_hash)

        expect(result[:associated_ticket_actions]).to eq([{ name: 'change_ticket_action' }])
      end
    end

    describe 'when options parameter is provided' do
      it 'uses provided options instead of building default ones' do
        custom_options = {
          placeholders: { custom: 'placeholder' },
          events: [{ name: 'custom_event' }]
        }

        allow(controller).to receive_messages(
                               fetch_config: 'meta',
                               all_agents_records: [],
                               common_params_hsh: {}
                             )

        result = controller.send(:wf_params_hash, custom_options)

        expect(result[:placeholders]).to eq({ custom: 'placeholder' })
        expect(result[:events]).to eq([{ name: 'custom_event' }])
      end
    end

    describe 'entity_meta assignment' do
      it 'assigns entity_meta from fetch_config with agent_records' do
        agent_records = [{ id: 1, name: 'Agent 1' }]
        expected_meta = 'fetched_entity_meta'

        allow(controller).to receive(:all_agents_records).and_return(agent_records)
        allow(controller).to receive(:fetch_config).with('entity_meta_data', agent_records: agent_records).and_return(expected_meta)
        allow(controller).to receive(:fetch_config).with('can_populate_value?').and_return(true)
        allow(controller).to receive_messages(
                               wf_placeholders: {},
                               target_actions: {},
                               associate_placeholders: {},
                               events_list: [],
                               actions_list: [],
                               filter_list: {},
                               wf_associated_actions: [],
                               common_params_hsh: {}
                             )

        result = controller.send(:wf_params_hash)

        expect(result[:entity_meta]).to eq(expected_meta)
      end
    end

    describe 'common_params_hsh merge' do
      it 'merges common_params_hsh into options' do
        common_params = {
          op_types: 'operator_types',
          lookup_feature: true,
          orchestration_feature: false
        }

        allow(controller).to receive(:common_params_hsh).and_return(common_params)
        allow(controller).to receive_messages(
                               wf_placeholders: {},
                               target_actions: {},
                               associate_placeholders: {},
                               events_list: [],
                               actions_list: [],
                               filter_list: {},
                               wf_associated_actions: [],
                               fetch_config: 'meta',
                               all_agents_records: []
                             )

        result = controller.send(:wf_params_hash)

        expect(result[:op_types]).to eq('operator_types')
        expect(result[:lookup_feature]).to be true
        expect(result[:orchestration_feature]).to be false
      end
    end

    describe 'workflow apps feature conditional merge' do
      context 'when workflow_apps_feature is enabled' do
        before do
          allow(controller).to receive(:workflow_apps_feature).and_return(true)
          allow(controller).to receive(:orchestration_node_actions).and_return('orch_actions')
          allow(controller).to receive(:non_installed_used_apps).and_return(%w[app1 app2])
          controller.instance_variable_set(:@orch_apps_obj, {
            installed_apps: [{ name: 'installed_app' }],
            non_installed_apps: {}
          })
        end

        it 'merges orchestration data when workflow_apps_feature is enabled' do
          allow(controller).to receive_messages(
                                 wf_placeholders: {},
                                 target_actions: {},
                                 associate_placeholders: {},
                                 events_list: [],
                                 actions_list: [],
                                 filter_list: {},
                                 wf_associated_actions: [],
                                 fetch_config: 'meta',
                                 all_agents_records: [],
                                 common_params_hsh: {}
                               )

          result = controller.send(:wf_params_hash)

          expect(result).to have_key(:orchestration)
          expect(result).to have_key(:orch_apps)
          expect(result).to have_key(:non_installed_used_apps)
          expect(result[:orchestration]).to eq('orch_actions')
          expect(result[:orch_apps]).to eq([{ name: 'installed_app' }])
          expect(result[:non_installed_used_apps]).to eq(%w[app1 app2])
        end

        it 'sets orch_apps to empty array when @orch_apps_obj is not present' do
          controller.instance_variable_set(:@orch_apps_obj, nil)
          allow(controller).to receive_messages(
                                 wf_placeholders: {},
                                 target_actions: {},
                                 associate_placeholders: {},
                                 events_list: [],
                                 actions_list: [],
                                 filter_list: {},
                                 wf_associated_actions: [],
                                 fetch_config: 'meta',
                                 all_agents_records: [],
                                 common_params_hsh: {}
                               )

          result = controller.send(:wf_params_hash)

          expect(result[:orch_apps]).to eq([])
        end

        it 'sets orch_apps to empty array when installed_apps is not present' do
          controller.instance_variable_set(:@orch_apps_obj, { installed_apps: nil })
          allow(controller).to receive_messages(
                                 wf_placeholders: {},
                                 target_actions: {},
                                 associate_placeholders: {},
                                 events_list: [],
                                 actions_list: [],
                                 filter_list: {},
                                 wf_associated_actions: [],
                                 fetch_config: 'meta',
                                 all_agents_records: [],
                                 common_params_hsh: {}
                               )

          result = controller.send(:wf_params_hash)

          expect(result[:orch_apps]).to eq([])
        end
      end

      context 'when workflow_apps_feature is disabled' do
        it 'does not merge orchestration data when workflow_apps_feature is disabled' do
          allow(controller).to receive(:workflow_apps_feature).and_return(false)
          allow(controller).to receive_messages(
                                 wf_placeholders: {},
                                 target_actions: {},
                                 associate_placeholders: {},
                                 events_list: [],
                                 actions_list: [],
                                 filter_list: {},
                                 wf_associated_actions: [],
                                 fetch_config: 'meta',
                                 all_agents_records: [],
                                 common_params_hsh: {}
                               )

          result = controller.send(:wf_params_hash)

          expect(result).not_to have_key(:orchestration)
          expect(result).not_to have_key(:orch_apps)
          expect(result).not_to have_key(:non_installed_used_apps)
        end
      end
    end

    describe 'subflow choices conditional merge' do
      context 'when Account.current.er_wf_loop_node? is enabled' do
        before do
          allow(Account).to receive(:current).and_return(double('Account',
            er_wf_loop_node?: true,
            er_wf_loop_assoc_entities?: false,
            id: 1,
            workflow_apps?: false,
            workflow_orchestration?: false,
            old_sandbox?: false,
            er_wf_int_of_exp?: false,
            er_wf_qw_msp?: false,
            workflow_store_sideload?: false,
            workflow_store_reader_sideloaded?: false,
            features_included?: false,
            er_system_events?: false,
            ham_enabled?: false
          ))
          allow(Workspace).to receive(:current).and_return(double('Workspace',
            global_workspace?: false,
            business_objects: [],
            display_id: 1,
            business_calendar: [
              double('BusinessCalendar', id: 1, name: 'Calendar 1'),
              double('BusinessCalendar', id: 2, name: 'Calendar 2')
            ]
          ))
          allow(controller).to receive(:subflow_choices).and_return([{ name: 'subflow1' }])
          allow(controller).to receive(:reader_list).and_return({ ticket: [{ name: 'reader1' }] })
          allow(controller).to receive(:reader_choices).and_return([{ name: 'choice1' }])
        end

        it 'covers line 234 - merges subflow_choices when er_wf_loop_node? is true' do
          allow(controller).to receive_messages(
                                 wf_placeholders: {},
                                 target_actions: {},
                                 associate_placeholders: {},
                                 events_list: [],
                                 actions_list: [],
                                 filter_list: {},
                                 wf_associated_actions: [],
                                 fetch_config: 'meta',
                                 all_agents_records: [],
                                 common_params_hsh: {}
                               )

          result = controller.send(:wf_params_hash)

          expect(result).to have_key(:subflow_choices)
          expect(result).to have_key(:readers)
          expect(result[:subflow_choices]).to eq([{ name: 'subflow1' }])
          expect(result[:readers]).to eq({ ticket: [{ name: 'reader1' }] })
        end
      end

      context 'when Account.current.er_wf_loop_node? is disabled' do
        before do
          allow(Account).to receive(:current).and_return(double('Account',
            er_wf_loop_node?: false,
            er_wf_loop_assoc_entities?: false,
            id: 1,
            workflow_apps?: false,
            workflow_orchestration?: false,
            old_sandbox?: false,
            er_wf_int_of_exp?: false,
            er_wf_qw_msp?: false,
            workflow_store_sideload?: false,
            workflow_store_reader_sideloaded?: false,
            features_included?: false,
            er_system_events?: false
          ))
          allow(Workspace).to receive(:current).and_return(double('Workspace',
            global_workspace?: false,
            business_objects: [],
            display_id: 1,
            business_calendar: [
              double('BusinessCalendar', id: 1, name: 'Calendar 1'),
              double('BusinessCalendar', id: 2, name: 'Calendar 2')
            ]
          ))
          allow(controller).to receive(:subflow_choices).and_return([{ name: 'subflow1' }])
          allow(controller).to receive(:reader_list).and_return({ ticket: [{ name: 'reader1' }] })
          allow(controller).to receive(:reader_choices).and_return([{ name: 'choice1' }])
        end

        it 'covers line 234 - does not merge subflow_choices when er_wf_loop_node? is false' do
          allow(controller).to receive_messages(
                                 wf_placeholders: {},
                                 target_actions: {},
                                 associate_placeholders: {},
                                 events_list: [],
                                 actions_list: [],
                                 filter_list: {},
                                 wf_associated_actions: [],
                                 fetch_config: 'meta',
                                 all_agents_records: [],
                                 common_params_hsh: {}
                               )

          result = controller.send(:wf_params_hash)

          expect(result).not_to have_key(:subflow_choices)
          # readers should still be present from line 233
          expect(result).to have_key(:readers)
          expect(result[:readers]).to eq({ ticket: [{ name: 'reader1' }] })
        end
      end
    end

    describe 'reader data merge' do
      it 'merges reader_choices and readers' do
        reader_choices_data = [{ name: 'choice1' }]
        readers_data = { ticket: [{ name: 'reader1' }] }

        allow(controller).to receive(:reader_choices).and_return(reader_choices_data)
        allow(controller).to receive(:reader_list).and_return(readers_data)
        allow(controller).to receive_messages(
                               wf_placeholders: {},
                               target_actions: {},
                               associate_placeholders: {},
                               events_list: [],
                               actions_list: [],
                               filter_list: {},
                               wf_associated_actions: [],
                               fetch_config: 'meta',
                               all_agents_records: [],
                               common_params_hsh: {}
                             )

        result = controller.send(:wf_params_hash)

        expect(result[:reader_choices]).to eq(reader_choices_data)
        expect(result[:readers]).to eq(readers_data)
      end
    end

    describe 'expression operations merge' do
      it 'merges expr_operations from fetch_expression_operations' do
        expr_ops = {
          functions: { intOf: 'function' },
          operators: { plus: '+' }
        }

        allow(controller).to receive(:fetch_expression_operations).and_return(expr_ops)
        allow(controller).to receive_messages(
                               wf_placeholders: {},
                               target_actions: {},
                               associate_placeholders: {},
                               events_list: [],
                               actions_list: [],
                               filter_list: {},
                               wf_associated_actions: [],
                               fetch_config: 'meta',
                               all_agents_records: [],
                               common_params_hsh: {}
                             )

        result = controller.send(:wf_params_hash)

        expect(result[:expr_operations]).to eq(expr_ops)
      end
    end

    describe 'business hour choices merge' do
      it 'merges business_hour_choices from bh_choices' do
        bh_data = [{ name: 1, value: 'Business Hours 1' }]

        allow(controller).to receive(:bh_choices).and_return(bh_data)
        allow(controller).to receive_messages(
                               wf_placeholders: {},
                               target_actions: {},
                               associate_placeholders: {},
                               events_list: [],
                               actions_list: [],
                               filter_list: {},
                               wf_associated_actions: [],
                               fetch_config: 'meta',
                               all_agents_records: [],
                               common_params_hsh: {}
                             )

        result = controller.send(:wf_params_hash)

        expect(result[:business_hour_choices]).to eq(bh_data)
      end
    end

    describe 'time and date choices merge' do
      it 'merges time zone, days, and months choices with user timezone' do
        time_zones = [{ value: 'UTC', name: 'UTC' }]
        days = [{ name: 0, value: 'Sun' }]
        months = [{ name: 1, value: 'Jan' }]
        user_tz = 'America/New_York'

        allow(controller).to receive(:time_zone_choices).and_return(time_zones)
        allow(controller).to receive(:days_attr_choices).and_return(days)
        allow(controller).to receive(:months_attr_choices).and_return(months)
        allow(TimeZone).to receive(:find_time_zone).and_return(user_tz)
        allow(controller).to receive_messages(
                               wf_placeholders: {},
                               target_actions: {},
                               associate_placeholders: {},
                               events_list: [],
                               actions_list: [],
                               filter_list: {},
                               wf_associated_actions: [],
                               fetch_config: 'meta',
                               all_agents_records: [],
                               common_params_hsh: {}
                             )

        result = controller.send(:wf_params_hash)

        expect(result[:time_zone_choices]).to eq(time_zones)
        expect(result[:days_choices]).to eq(days)
        expect(result[:months_choices]).to eq(months)
        expect(result[:user_time_zone]).to eq(user_tz)
      end
    end

    describe 'workspace data merge' do
      context 'when workspace_data key is not present in options' do
        it 'merges workspace_data with current and global workspace IDs' do
          current_workspace_id = 123
          allow(workspace).to receive(:display_id).and_return(current_workspace_id)
          allow(controller).to receive_messages(
                                 wf_placeholders: {},
                                 target_actions: {},
                                 associate_placeholders: {},
                                 events_list: [],
                                 actions_list: [],
                                 filter_list: {},
                                 wf_associated_actions: [],
                                 fetch_config: 'meta',
                                 all_agents_records: [],
                                 common_params_hsh: {}
                               )

          result = controller.send(:wf_params_hash)

          expect(result[:workspace_data]).to eq({
                                                  current: current_workspace_id,
                                                  global: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                                                })
        end
      end

      context 'when workspace_data key is already present in options' do
        it 'does not override existing workspace_data' do
          existing_workspace_data = { current: 999, global: 888 }
          options = { workspace_data: existing_workspace_data }

          allow(controller).to receive_messages(
                                 fetch_config: 'meta',
                                 all_agents_records: [],
                                 common_params_hsh: {}
                               )

          result = controller.send(:wf_params_hash, options)

          expect(result[:workspace_data]).to eq(existing_workspace_data)
        end
      end
    end

    describe 'reader fields data conditional merge' do
      context 'when both workflow_store_sideload and workflow_store_reader_sideloaded are enabled' do
        it 'merges reader_fields_data' do
          reader_fields = { field1: 'data1' }

          allow(Account.current).to receive(:workflow_store_sideload?).and_return(true)
          allow(Account.current).to receive(:workflow_store_reader_sideloaded?).and_return(true)
          allow(controller).to receive(:reader_fields_data).and_return(reader_fields)
          allow(controller).to receive_messages(
                                 wf_placeholders: {},
                                 target_actions: {},
                                 associate_placeholders: {},
                                 events_list: [],
                                 actions_list: [],
                                 filter_list: {},
                                 wf_associated_actions: [],
                                 fetch_config: 'meta',
                                 all_agents_records: [],
                                 common_params_hsh: {}
                               )

          result = controller.send(:wf_params_hash)

          expect(result[:reader_fields_data]).to eq(reader_fields)
        end
      end

      context 'when workflow_store_sideload is disabled' do
        it 'does not merge reader_fields_data' do
          allow(Account.current).to receive(:workflow_store_sideload?).and_return(false)
          allow(Account.current).to receive(:workflow_store_reader_sideloaded?).and_return(true)
          allow(controller).to receive_messages(
                                 wf_placeholders: {},
                                 target_actions: {},
                                 associate_placeholders: {},
                                 events_list: [],
                                 actions_list: [],
                                 filter_list: {},
                                 wf_associated_actions: [],
                                 fetch_config: 'meta',
                                 all_agents_records: [],
                                 common_params_hsh: {}
                               )

          result = controller.send(:wf_params_hash)

          expect(result).not_to have_key(:reader_fields_data)
        end
      end

      context 'when workflow_store_reader_sideloaded is disabled' do
        it 'does not merge reader_fields_data' do
          allow(Account.current).to receive(:workflow_store_sideload?).and_return(true)
          allow(Account.current).to receive(:workflow_store_reader_sideloaded?).and_return(false)
          allow(controller).to receive_messages(
                                 wf_placeholders: {},
                                 target_actions: {},
                                 associate_placeholders: {},
                                 events_list: [],
                                 actions_list: [],
                                 filter_list: {},
                                 wf_associated_actions: [],
                                 fetch_config: 'meta',
                                 all_agents_records: [],
                                 common_params_hsh: {}
                               )

          result = controller.send(:wf_params_hash)

          expect(result).not_to have_key(:reader_fields_data)
        end
      end
    end

    describe 'return value' do
      it 'returns the merged options hash' do
        allow(controller).to receive_messages(
                               wf_placeholders: { test: 'placeholder' },
                               target_actions: { test: 'action' },
                               associate_placeholders: { test: 'assoc' },
                               events_list: [{ name: 'event' }],
                               actions_list: [{ name: 'action' }],
                               filter_list: { test: 'filter' },
                               wf_associated_actions: [{ name: 'wf_action' }],
                               fetch_config: 'meta',
                               all_agents_records: [],
                               common_params_hsh: { common: 'param' }
                             )

        result = controller.send(:wf_params_hash)

        expect(result).to be_a(Hash)
        expect(result[:placeholders]).to eq({ test: 'placeholder' })
        expect(result[:associated_dropdown]).to eq({ test: 'action' })
        expect(result[:common]).to eq('param')
        expect(result[:entity_meta]).to eq('meta')
      end
    end

    describe 'method call verification' do
      it 'calls all expected helper methods when building default options' do
        # Setup mocks for all helper methods
        expect(controller).to receive(:wf_placeholders).and_return({})
        expect(controller).to receive(:target_actions).and_return({})
        expect(controller).to receive(:associate_placeholders).and_return({})
        expect(controller).to receive(:events_list).and_return([])
        expect(controller).to receive(:actions_list).and_return([])
        expect(controller).to receive(:filter_list).and_return({})
        expect(controller).to receive(:wf_associated_actions).and_return([])
        expect(controller).to receive(:fetch_config).with('can_populate_value?').and_return(true)
        expect(controller).to receive(:fetch_config).with('entity_meta_data', agent_records: []).and_return('meta')
        expect(controller).to receive(:all_agents_records).and_return([])
        expect(controller).to receive(:common_params_hsh).and_return({})

        controller.send(:wf_params_hash)
      end

      it 'does not call default option builders when options are provided' do
        custom_options = { custom: 'option' }

        # These methods should NOT be called when options are provided
        expect(controller).not_to receive(:wf_placeholders)
        expect(controller).not_to receive(:target_actions)
        expect(controller).not_to receive(:associate_placeholders)
        expect(controller).not_to receive(:events_list)
        expect(controller).not_to receive(:actions_list)
        expect(controller).not_to receive(:filter_list)
        expect(controller).not_to receive(:wf_associated_actions)

        # These methods should still be called for merging
        allow(controller).to receive(:fetch_config).and_return('meta')
        allow(controller).to receive(:all_agents_records).and_return([])
        allow(controller).to receive(:common_params_hsh).and_return({})

        controller.send(:wf_params_hash, custom_options)
      end
    end

    describe 'edge cases' do
      it 'handles nil @orch_apps_obj gracefully' do
        controller.instance_variable_set(:@orch_apps_obj, nil)
        allow(controller).to receive(:workflow_apps_feature).and_return(true)
        allow(controller).to receive_messages(
                               wf_placeholders: {},
                               target_actions: {},
                               associate_placeholders: {},
                               events_list: [],
                               actions_list: [],
                               filter_list: {},
                               wf_associated_actions: [],
                               fetch_config: 'meta',
                               all_agents_records: [],
                               common_params_hsh: {},
                               orchestration_node_actions: 'actions',
                               non_installed_used_apps: []
                             )

        expect { controller.send(:wf_params_hash) }.not_to raise_error
        result = controller.send(:wf_params_hash)
        expect(result[:orch_apps]).to eq([])
      end
    end
  end

  describe '#mod_specific_nodes - expression node inclusion' do
    let(:controller) { Admin::WorkflowsController.new }

    before do
      allow(controller).to receive(:module_type).and_return(:ticket)
      allow(Workflow::Constants::ORC_PARSER_NODE_MOD).to receive(:include?).with(:ticket).and_return(true)
      controller.instance_variable_set(:@wf_params_hash, { orchestration_feature: false })
    end

    it 'includes expression node when module type supports ORC_PARSER_NODE_MOD' do
      result = controller.send(:mod_specific_nodes)
      expect(result).to include('expression')
    end
  end

  describe '#create_workflow - loop workflow validation branches' do
    let(:controller) { Admin::WorkflowsController.new }
    let(:scoper) { double('scoper') }
    let(:workflow_instance) { double('workflow') }

    before do
      allow(controller).to receive(:scoper).and_return(scoper)
      allow(scoper).to receive(:new).and_return(workflow_instance)
      allow(controller).to receive(:create_error) { throw :halt }
      allow(controller).to receive(:request).and_return(double(host: 'test.example.com'))
    end

    context 'when loop workflow type is requested' do
      it 'blocks loop workflow creation when er_wf_loop_node flag is disabled' do
        account = double('account')
        allow(account).to receive(:er_wf_loop_node?).and_return(false)
        allow(account).to receive(:loop_blocks_feature?).and_return(false)
        allow(Account).to receive(:current).and_return(account)
        allow(controller).to receive(:current_account).and_return(account)
        controller.params = { workflow_type: Workflow::TYPES[:loop_block].to_s }

        expect { controller.send(:create_workflow) }.to throw_symbol(:halt)
        expect(scoper).not_to have_received(:new)
      end

      it 'allows loop workflow creation when er_wf_loop_node flag is enabled' do
        account = double('account')
        allow(account).to receive(:er_wf_loop_node?).and_return(true)
        allow(Account).to receive(:current).and_return(account)
        controller.params = { workflow_type: Workflow::TYPES[:loop_block].to_s }
        allow(controller).to receive(:create_error).and_call_original

        controller.send(:create_workflow)

        expect(scoper).to have_received(:new)
        expect(controller.instance_variable_get(:@workflow)).to eq(workflow_instance)
      end

      it 'handles string workflow_type parameter correctly' do
        account = double('account')
        allow(account).to receive(:er_wf_loop_node?).and_return(false)
        allow(account).to receive(:loop_blocks_feature?).and_return(false)
        allow(Account).to receive(:current).and_return(account)
        allow(controller).to receive(:current_account).and_return(account)
        controller.params = { workflow_type: Workflow::TYPES[:loop_block].to_s }

        expect { controller.send(:create_workflow) }.to throw_symbol(:halt)
      end

      it 'handles integer workflow_type parameter correctly' do
        account = double('account')
        allow(account).to receive(:er_wf_loop_node?).and_return(false)
        allow(account).to receive(:loop_blocks_feature?).and_return(false)
        allow(Account).to receive(:current).and_return(account)
        allow(controller).to receive(:current_account).and_return(account)
        controller.params = { workflow_type: Workflow::TYPES[:loop_block] }

        expect { controller.send(:create_workflow) }.to throw_symbol(:halt)
      end

      it 'handles nil workflow_type parameter gracefully' do
        account = double('account')
        allow(account).to receive(:er_wf_loop_node?).and_return(true)
        allow(Account).to receive(:current).and_return(account)
        controller.params = { workflow_type: nil }

        controller.send(:create_workflow)

        expect(controller).not_to have_received(:create_error)
        expect(scoper).to have_received(:new)
      end
    end

    context 'when non-loop workflow type is requested' do
      it 'allows regular workflow creation regardless of loop flag' do
        account = double('account')
        allow(account).to receive(:er_wf_loop_node?).and_return(false)
        allow(Account).to receive(:current).and_return(account)
        controller.params = { workflow_type: Workflow::TYPES[:event_based].to_s }

        controller.send(:create_workflow)

        expect(controller).not_to have_received(:create_error)
        expect(scoper).to have_received(:new)
        expect(controller.instance_variable_get(:@workflow)).to eq(workflow_instance)
      end

      it 'allows scheduled workflow creation regardless of loop flag' do
        account = double('account')
        allow(account).to receive(:er_wf_loop_node?).and_return(false)
        allow(Account).to receive(:current).and_return(account)
        controller.params = { workflow_type: Workflow::TYPES[:scheduled].to_s }

        controller.send(:create_workflow)

        expect(controller).not_to have_received(:create_error)
        expect(scoper).to have_received(:new)
      end
    end

    context 'edge cases for loop workflow validation' do
      it 'handles empty workflow_type parameter' do
        account = double('account')
        allow(account).to receive(:er_wf_loop_node?).and_return(true)
        allow(Account).to receive(:current).and_return(account)
        controller.params = { workflow_type: '' }

        controller.send(:create_workflow)

        expect(controller).not_to have_received(:create_error)
        expect(scoper).to have_received(:new)
      end

      it 'handles invalid workflow_type parameter' do
        account = double('account')
        allow(account).to receive(:er_wf_loop_node?).and_return(true)
        allow(Account).to receive(:current).and_return(account)
        controller.params = { workflow_type: 'invalid_type' }

        controller.send(:create_workflow)

        expect(controller).not_to have_received(:create_error)
        expect(scoper).to have_received(:new)
      end

      it 'handles missing workflow_type parameter' do
        account = double('account')
        allow(account).to receive(:er_wf_loop_node?).and_return(true)
        allow(Account).to receive(:current).and_return(account)
        controller.params = {}

        controller.send(:create_workflow)

        expect(controller).not_to have_received(:create_error)
        expect(scoper).to have_received(:new)
      end
    end

    context 'integration with subflow validation' do
      it 'processes loop validation after subflow validation when both are present' do
        account = double('account')
        allow(account).to receive(:er_subflows?).and_return(true)
        allow(account).to receive(:subflows_feature?).and_return(true)
        allow(account).to receive(:er_wf_loop_node?).and_return(false)
        allow(account).to receive(:loop_blocks_feature?).and_return(false)
        allow(Account).to receive(:current).and_return(account)
        allow(controller).to receive(:current_account).and_return(account)
        controller.params = {
          workflow_type: Workflow::TYPES[:loop_block].to_s,
          asset_type_id: 123
        }

        expect { controller.send(:create_workflow) }.to throw_symbol(:halt)
        expect(scoper).not_to have_received(:new)
      end

      it 'allows loop workflow creation when subflow validation would fail but loop flag is enabled' do
        account = double('account')
        allow(account).to receive(:er_subflows?).and_return(false)
        allow(account).to receive(:subflows_feature?).and_return(false)
        allow(account).to receive(:er_wf_loop_node?).and_return(true)
        allow(Account).to receive(:current).and_return(account)
        controller.params = { workflow_type: Workflow::TYPES[:loop_block].to_s }

        controller.send(:create_workflow)

        expect(controller).not_to have_received(:create_error)
        expect(scoper).to have_received(:new)
      end
    end
  end

  describe 'Workflow::ModuleFactory.get_composite_workflow' do
    let(:workflow) { double('workflow') }

    it 'returns Workflow::Loop for loop_block workflow type' do
      allow(workflow).to receive(:workflow_type).and_return(Workflow::TYPES[:loop_block])

      result = Workflow::ModuleFactory.get_composite_workflow(workflow)

      expect(result).to be_a(Workflow::Loop)
    end

    it 'returns Workflow::Subflow for subflow workflow type' do
      allow(workflow).to receive(:workflow_type).and_return(Workflow::TYPES[:subflow])

      result = Workflow::ModuleFactory.get_composite_workflow(workflow)

      expect(result).to be_a(Workflow::Subflow)
    end

    it 'returns Workflow::EventWorkflow for other workflow types' do
      allow(workflow).to receive(:workflow_type).and_return(Workflow::TYPES[:event_based])

      result = Workflow::ModuleFactory.get_composite_workflow(workflow)

      expect(result).to be_a(Workflow::EventWorkflow)
    end
  end

  describe 'Workflow::ControllerMethods#create - loop block name generation' do
    let(:controller) { Admin::WorkflowsController.new }
    let(:workflow) { double('workflow') }

    before do
      allow(controller).to receive(:module_type).and_return(:ticket)
      controller.instance_variable_set(:@workflow, workflow)
      allow(workflow).to receive(:name).and_return('Test Loop Workflow')
      allow(workflow).to receive(:name=)
      allow(workflow).to receive(:description=)
      allow(workflow).to receive(:additional_config=)
      allow(workflow).to receive(:workflow_type=)
      allow(workflow).to receive(:workflow_type).and_return(nil)
      allow(workflow).to receive(:save).and_return(true)
      allow(workflow).to receive(:updated_at).and_return(Time.current)
      allow(controller).to receive(:post_persist)
      allow(controller).to receive(:get_loop_workflow_name).and_return('Test Loop Workflow - 12345')
    end

    it 'generates unique name with random number for loop block workflows' do
      allow(workflow).to receive(:workflow_type).and_return(Workflow::TYPES[:loop_block])
      allow(workflow).to receive(:name).and_return('Test Loop Workflow')
      allow(controller).to receive(:get_loop_workflow_name).with('Test Loop Workflow').and_return('Test Loop Workflow - 12345')

      controller.params = ActionController::Parameters.new({
        name: 'Test Loop Workflow',
        description: 'Test Description',
        workflow_type: Workflow::TYPES[:loop_block]
      })

      controller.send(:create)

      expect(workflow).to have_received(:workflow_type=).with(Workflow::TYPES[:loop_block])
      expect(workflow).to have_received(:name=).with('Test Loop Workflow - 12345')
      expect(controller).to have_received(:get_loop_workflow_name).with('Test Loop Workflow')
    end

    it 'does not modify name for non-loop block workflows' do
      allow(workflow).to receive(:workflow_type).and_return(1)
      allow(workflow).to receive(:name).and_return('Test Regular Workflow')

      controller.params = ActionController::Parameters.new({
        name: 'Test Regular Workflow',
        description: 'Test Description',
        workflow_type: 1
      })

      controller.send(:create)

      expect(workflow).to have_received(:workflow_type=).with(1)
      expect(workflow).to have_received(:name=).with('Test Regular Workflow')
    end
  end
end
