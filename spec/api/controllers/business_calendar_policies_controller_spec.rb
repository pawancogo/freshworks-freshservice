# frozen_string_literal: true
require 'spec_helper'
RSpec.describe BusinessCalendarPoliciesController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include WorkspaceTestHelper
  include BusinessCalendarsHelper
  include BusinessCalendarPolicyHelper
  include Cmdb::CmdbTestHelper

  before do
    setup
    stub_private_api
  end

  after do
    stub_public_api
  end

  context '#create' do

    describe 'ESM account' do

      before(:each) do
        esm_before
      end

      it 'should create with valid params for ticket module type' do
        post :create, params: construct_params(business_calendar_policy_param({ workspace_id: @primary_ws.display_id }))[:params]
        expect(response).to have_http_status(:created)
        expect(JSON.parse(response.body)['business_calendar_policy']['workspace_id']).to eq(@primary_ws.display_id)
      end

      it 'should create with valid params for change module type' do
        post :create, params: construct_params(business_calendar_policy_param({ module_type: 'change', workspace_id: @primary_ws.display_id }))[:params]
        expect(response).to have_http_status(:created)
        expect(JSON.parse(response.body)['business_calendar_policy']['module_type']).to eq('change')
        expect(JSON.parse(response.body)['business_calendar_policy']['workspace_id']).to eq(@primary_ws.display_id)
      end

      context 'service_item & service_category conditions' do
        it 'should create with service_items conditions' do
          post :create, params: construct_params(business_calendar_policy_param({ module_type: 'ticket', workspace_id: @primary_ws.display_id, conditions: { all: [{ name: 'requested_parent_catalog_item', value: '1', operator: 'is', evaluate_on: 'ticket' }] } }))[:params]
          expect(response).to have_http_status(:created)
          cond_data = parse_response(response.body)['business_calendar_policy']['data']['conditions']['all'][0]
          expect(cond_data['name']).to eq('requested_parent_catalog_item')
          expect(cond_data['value']).to eq('1')
          expect(cond_data['operator']).to eq('is')
        end

        it 'should create with servic_category conditions' do
          post :create, params: construct_params(business_calendar_policy_param({ module_type: 'ticket', workspace_id: @primary_ws.display_id, conditions: { all: [{ name: 'requested_parent_catalog_category', value: '1', operator: 'is', evaluate_on: 'ticket' }] } }))[:params]
          expect(response).to have_http_status(:created)
          cond_data = parse_response(response.body)['business_calendar_policy']['data']['conditions']['all'][0]
          expect(cond_data['name']).to eq('requested_parent_catalog_category')
          expect(cond_data['value']).to eq('1')
          expect(cond_data['operator']).to eq('is')
        end
      end
    end
  end

  context '#validation' do
    it 'should not create without module_type' do
      params = business_calendar_policy_param
      params[:module_type] = nil
      post :create, params: construct_params(params)[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('module_type')
    end

    it 'should not create with invalid module_type' do
      post :create, params: construct_params(business_calendar_policy_param({ module_type: Faker::Lorem.characters(number: 5) }))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('module_type')
    end

    it 'should not create with module_type with invalid data type' do
      post :create, params: construct_params(business_calendar_policy_param({ module_type: 123 }))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('module_type')
    end

    it 'should not create without name param' do
      params = business_calendar_policy_param
      params[:name] = nil
      post :create, params: construct_params(params)[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('name')
    end

    it 'should not create with name param with invalid data type' do
      post :create, params: construct_params(business_calendar_policy_param({ name: 123 }))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('name')
    end

    it 'should not create with name param with invalid length' do
      post :create, params: construct_params(business_calendar_policy_param({ name: Faker::Lorem.characters(number: 260) }))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('name')
    end

    it 'should create without description param' do
      params = business_calendar_policy_param
      params[:description] = nil
      post :create, params: construct_params(params)[:params]
      expect(response).to have_http_status(:created)
    end

    it 'should not create with description param with invalid data type' do
      post :create, params: construct_params(business_calendar_policy_param({ description: 123 }))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('description')
    end

    it 'should not create with description param with invalid length' do
      post :create, params: construct_params(business_calendar_policy_param({ description: Faker::Lorem.characters(number: 260) }))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('description')
    end

    it 'should not create without data param' do
      params = business_calendar_policy_param
      params[:data] = nil
      post :create, params: construct_params(params)[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('data')
    end

    it 'should not create with data param with invalid data type' do
      params = business_calendar_policy_param
      params[:data] = 123
      post :create, params: construct_params(params)[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('data')
    end

    it 'should not create without conditions param' do
      params = business_calendar_policy_param
      params[:data][:conditions] = nil
      post :create, params: construct_params(params)[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('conditions')
    end

    it 'should not create with conditions param with invalid data type' do
      post :create, params: construct_params(business_calendar_policy_param({ conditions: 123 }))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('conditions')
    end

    it 'should not create with conditions param with both any and all key' do
      post :create, params: construct_params(business_calendar_policy_param({ conditions: { any: [], all: [] } }))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('conditions')
    end

    it 'should not create with any key with invalid data type' do
      post :create, params: construct_params(business_calendar_policy_param({ conditions: { any: 123 } }))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('conditions')
      expect(JSON.parse(response.body)['errors'][0]['nested_field']).to eq('conditions.any')
    end

    it 'should not create with all key with invalid data type' do
      post :create, params: construct_params(business_calendar_policy_param({ conditions: { all: 123 } }))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('conditions')
      expect(JSON.parse(response.body)['errors'][0]['nested_field']).to eq('conditions.all')
    end

    it 'should create with any key with no condition' do
      post :create, params: construct_params(business_calendar_policy_param({ conditions: { any: [] } }))[:params]
      expect(response).to have_http_status(:created)
    end

    it 'should create with all key with valid no condition' do
      post :create, params: construct_params(business_calendar_policy_param({ conditions: { all: [] } }))[:params]
      expect(response).to have_http_status(:created)
    end
    
    it 'should not create with empty data' do
      post :create, params: construct_params(business_calendar_policy_param.merge({ data: {} }))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('data')
    end

    it 'should not create with any key with invalid max length' do
      post :create, params: construct_params(business_calendar_policy_param({ conditions: { any: [{}] * (BusinessCalendarPolicy::MAX_CONDITIONS + 1) } }))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('conditions')
      expect(JSON.parse(response.body)['errors'][0]['nested_field']).to eq('conditions.any')
    end

    it 'should not create with all key with invalid max length' do
      post :create, params: construct_params(business_calendar_policy_param({ conditions: { all: [{}] * (BusinessCalendarPolicy::MAX_CONDITIONS + 1) } }))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('conditions')
      expect(JSON.parse(response.body)['errors'][0]['nested_field']).to eq('conditions.all')
    end
  end

  context '#validate_object' do
    it 'should not create with different workspace with business_calendar' do
      esm_before
      business_calendar = create_business_calendar({ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
      post :create, params: construct_params(business_calendar_policy_param({ business_calendar_id: business_calendar.id, workspace_id: @primary_ws.display_id }))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('business_calendar_id')
    end

    it 'should not create more than 150 policies' do
      @account.business_calendar_policies.delete_all
      150.times do
        create_business_calendar_policy(business_calendar_policy_param)
      end
      post :create, params: construct_params(business_calendar_policy_param)[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['message']).to eq(I18n.t('activerecord.errors.models.business_calendar_policy.max_limit_reached',  module_type: I18n.t('modules.ticket') ))
    end

    it 'should not create with same name ' do
      policy = create_business_calendar_policy(business_calendar_policy_param)
      post :create, params: construct_params(business_calendar_policy_param({ name: policy.name }))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['message']).to eq(I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: policy.name.strip))
    end

    it 'should not create with invalid business_calendar_id' do
      post :create, params: construct_params(business_calendar_policy_param({ business_calendar_id: Faker::Number.number(digits: 10) }))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('business_calendar_id')
    end

    it 'should not create with deleted business_calendar_id' do
      business_calendar = create_business_calendar
      business_calendar.deleted = true
      business_calendar.save(validate: false)
      post :create, params: construct_params(business_calendar_policy_param({ business_calendar_id: business_calendar.id }))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('business_calendar_id')
    end
  end

  context '#update' do
    describe 'ESM' do
      before(:each) do
        esm_before
      end

      it 'should update with valid params' do
        policy = create_business_calendar_policy(business_calendar_policy_param({ workspace_id: @primary_ws.display_id }))
        put :update, params: construct_params(business_calendar_policy_param({ name: 'New Name', workspace_id: @primary_ws.display_id }).merge({ id: policy.id }))[:params]
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['business_calendar_policy']['name']).to eq('New Name')
      end

      it 'should not update with invalid id' do
        put :update, params: construct_params(business_calendar_policy_param({ name: 'New Name', workspace_id: @primary_ws.display_id }).merge({ id: Faker::Number.number(digits: 10) }))[:params]
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  context '#show' do

    describe 'ESM' do
      before(:each) do
        esm_before
      end

      it 'should show with valid id' do
        policy = create_business_calendar_policy(business_calendar_policy_param({ workspace_id: @primary_ws.display_id }))
        get :show, params: construct_params({ id: policy.id, workspace_id: @primary_ws.display_id })[:params]
        expect(response).to have_http_status(:ok)
        resp = JSON.parse(response.body)
        expect(resp['business_calendar_policy']['id']).to eq(policy.id)
        expect(resp['business_calendar_policy']['name']).to eq(policy.name)
        expect(resp['business_calendar_policy']['workspace_id']).to eq(@primary_ws.display_id)
      end

      it 'should not show with invalid id' do
        get :show, params: construct_params({ id: Faker::Number.number(digits: 10), workspace_id: @primary_ws.display_id })[:params]
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  context '#index' do

    describe 'ESM' do
      before(:each) do
        esm_before
        @account.business_calendar_policies.delete_all
        5.times do
          create_business_calendar_policy(business_calendar_policy_param({ workspace_id: @primary_ws.display_id }))
        end
        5.times do
          create_business_calendar_policy(business_calendar_policy_param({ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }))
        end
      end

      it 'should index with valid params' do
        get :index, params: controller_params({ workspace_id: @primary_ws.display_id })[:params]
        expect(response).to have_http_status(:ok)
        resp = JSON.parse(response.body)
        expect(resp['business_calendar_policies'].length).to eq(5)
        resp['business_calendar_policies'].each do |policy|
          expect(policy['workspace_id']).to eq(@primary_ws.display_id)
        end
      end

      it 'should return with valid params for global workspace' do
        get :index, params: controller_params({ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })[:params]
        expect(response).to have_http_status(:ok)
        resp = JSON.parse(response.body)
        expect(resp['business_calendar_policies'].length).to eq(5)
        resp['business_calendar_policies'].each do |policy|
          expect(policy['workspace_id']).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        end
      end

      it 'should return global ws bh policies when view is passed as global and no ws id is passed' do
        get :index, params: controller_params({ view: :global })[:params]
        expect(response).to have_http_status(:ok)
        resp = JSON.parse(response.body)
        expect(resp['business_calendar_policies'].length).to eq(5)
        resp['business_calendar_policies'].each do |policy|
          expect(policy['workspace_id']).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        end
      end

      it 'should return global ws bh policies when view is passed as global and no ws id is passed for ws admin' do
        new_ws = create_workspace(primary: false)
        new_ws.make_current
        ws_admin_role = Account.current.roles.find_by(name: 'Workspace Admin')
        priv_agent = add_test_agent(@account, { user_roles_attributes: [{role_id: ws_admin_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}], role: ws_admin_role.id })
        priv_agent.workspace_privileges.where(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).first.destroy
        create_session(priv_agent)
        get :index, params: controller_params({ view: :global })[:params]
        expect(response).to have_http_status(:ok)
        resp = JSON.parse(response.body)
        expect(resp['business_calendar_policies'].length).to eq(5)
        resp['business_calendar_policies'].each do |policy|
          expect(policy['workspace_id']).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        end
      end

      it 'should return access denied for invalid workspace' do
        get :index, params: controller_params({ workspace_id: Faker::Number.number(digits: 10) })[:params]
        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  context '#reorder' do

    describe 'ESM' do
      before do
        esm_before
        @account.business_calendar_policies.delete_all
        @policies = []
        5.times do
          @policies << create_business_calendar_policy(business_calendar_policy_param({ workspace_id: @primary_ws.display_id }))
        end
      end

      it 'should reorder with valid params' do
        put :reorder, params: construct_params({ reorderlist: invert_position(@policies), workspace_id: @primary_ws.display_id })[:params]
        expect(response).to have_http_status(:no_content)
        invert_position(@policies).each do |k, v|
          expect(BusinessCalendarPolicy.find_by(id: k).position).to eq(v)
        end
      end
    end
  end

  context '#destroy' do

    describe 'ESM' do
      before do
        esm_before
      end
      it 'should destroy with valid id' do
        policy = create_business_calendar_policy(business_calendar_policy_param({ workspace_id: @primary_ws.display_id }))
        delete :destroy, params: controller_params({ id: policy.id, workspace_id: @primary_ws.display_id })[:params]
        expect(response).to have_http_status(:no_content)
        expect(BusinessCalendarPolicy.find_by(id: policy.id)).to eq(nil)
      end

      it 'should not destroy with invalid id' do
        delete :destroy, params: controller_params({ id: Faker::Number.number(digits: 10), workspace_id: @primary_ws.display_id })[:params]
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  context '#filter_component_source_data' do
    it 'should return filter component source data for ticket module' do
      get :filter_component_source_data, params: construct_params({ modules: ['ticket'] })[:params]
      expect(response).to have_http_status(:ok)
      resp = JSON.parse(response.body)
      expect(resp[0]['name']).to eq('ticket')
    end

    it 'should return filter component source data for change module' do
      get :filter_component_source_data, params: construct_params({ modules: ['change'] })[:params]
      expect(response).to have_http_status(:ok)
      resp = JSON.parse(response.body)
      expect(resp[0]['name']).to eq('change')
    end

    it 'should return filter component source data for problem module' do
      get :filter_component_source_data, params: construct_params({ modules: ['problem'] })[:params]
      expect(response).to have_http_status(:ok)
      resp = JSON.parse(response.body)
      expect(resp[0]['name']).to eq('problem')
    end
  end

  context '#MSP filter_component_source_data' , account_mode: :msp do
    include WorkspaceFormHelper

    let(:workspace) { Account.current.workspaces.primary_workspace }

    before_all do
      @account = Account.fetch_by_id(@account.id)
      @account.make_current
      workspace = @account.workspaces.primary_workspace || @account.workspaces.first
      workspace.make_current
      create_workspace_form(build_sample_custom_fields)
      create_multiple_contact_fields
    end

    before(:each) do
      log_in(@agent)
    end

    it 'returns source data for ticket and requester modules' do
      get :filter_component_source_data, params: construct_params({ modules: ['ticket'] })[:params].merge(workspace_id: workspace.display_id)
      expect(response).to have_http_status(:ok)
      resp = JSON.parse(response.body)
      expected_names = %w[ticket requester]
      actual_names = resp.map { |r| r['name'] }
      expect(actual_names).to match_array(expected_names)
      requester_fields = resp[1]['choices']
      requester_field_names = requester_fields.map { |field| field['name'] }
      requester_field_list = BusinessRules::Constants::MSP_CONTACT_FIELDS + %w[custom_text_1 custom_dropdown_1 custom_checkbox_1]
      requester_field_list.each do |f_name|
        expect(requester_field_names).to include(f_name)
      end
    end

    it 'includes workspace module when current workspace is global' do
      allow_any_instance_of(Workspace).to(receive(:global_workspace?).and_return(true))

      get :filter_component_source_data, params: construct_params({ modules: ['ticket'] })[:params].merge(workspace_id: workspace.display_id)
      expect(response).to have_http_status(:ok)

      resp = JSON.parse(response.body)
      expected_names = %w[ticket requester workspace]
      actual_names = resp.map { |r| r['name'] }
      expect(actual_names).to match_array(expected_names)

      requester_fields = resp[1]['choices']
      requester_field_names = requester_fields.map { |field| field['name'] }
      requester_field_list = BusinessRules::Constants::MSP_CONTACT_FIELDS + %w[custom_text_1 custom_dropdown_1 custom_checkbox_1]

      requester_field_list.each do |f_name|
        expect(requester_field_names).to include(f_name)
      end

      workspace_data = resp.find { |r| r['name'] == 'workspace' }
      workspace_field_names = workspace_data['choices'].map { |field| field['name'] }
      expect(workspace_field_names).to include('custom_checkbox', 'custom_number', 'custom_dropdown', 'email_domain')
    end

    it 'handles nil choices for dropdown fields in global workspace gracefully' do
      allow_any_instance_of(Workspace).to(receive(:global_workspace?).and_return(true))

      dropdown_field = @workspace_form.fields.first.fields.find { |field| field.name == 'custom_dropdown' }

      allow(dropdown_field).to receive(:choices_hash).with(true).and_return(dropdown_field.choices_hash(false))
      allow(controller).to receive(:choice_with_id).with(any_args).and_return([{ id: 1, label: 'Mocked Choice' }])
      allow_any_instance_of(WorkspaceFormField).to(receive(:choices).and_return(nil))

      get :filter_component_source_data, params: construct_params({ modules: ['ticket'] })[:params].merge(workspace_id: workspace.display_id)
      expect(response).to have_http_status(:ok)

      resp = JSON.parse(response.body)
      expected_names = %w[ticket requester workspace]
      actual_names = resp.map { |r| r['name'] }
      expect(actual_names).to match_array(expected_names)

      workspace_data = resp.find { |r| r['name'] == 'workspace' }
      workspace_field_names = workspace_data['choices'].map { |field| field['name'] }
      expect(workspace_field_names).to include('custom_checkbox', 'custom_number', 'custom_dropdown', 'email_domain')

      workspace_dropdown = workspace_data['choices'].find { |f| f['name'] == 'custom_dropdown' }
      expect(workspace_dropdown).not_to be_nil
      expect(workspace_dropdown['choices']).to eq({}).or be_nil
    end

    it 'includes requester group data' do
      Account.current.features.msp_plugin.create
      get :filter_component_source_data, params: construct_params({ modules: ['ticket'] })[:params].merge(workspace_id: workspace.display_id)
      expect(response).to have_http_status(:ok)
      resp = JSON.parse(response.body)
      expected_names = %w[ticket requester]
      actual_names = resp.map { |r| r['name'] }
      expect(actual_names).to match_array(expected_names)
      Account.current.features.msp_plugin.destroy
    end
  end

  context '#get_fields_by_module' do
    it 'should return ticket fields' do
      @controller.send(:get_fields_by_module, 'ticket').each do |field|
        expect(field).to be_a(Helpdesk::TicketField)
      end
    end

    it 'should return change fields' do
      @controller.send(:get_fields_by_module, 'change').each do |field|
        expect(field).to be_a(Itil::ChangeField)
      end
    end

    it 'should return problem fields' do
      @controller.send(:get_fields_by_module, 'problem').each do |field|
        expect(field).to be_a(Itil::ProblemField)
      end
    end

    it 'should raise exception for invalid module' do
      expect { @controller.send(:get_fields_by_module, 'invalid') }.to raise_error(ArgumentError, 'Invalid module name invalid')
    end
  end

  context '#flter_comp_scope' do
    it 'should return active_ticket_fields_from_cache for ticket module' do
      expect(@controller.send(:filter_comp_scope, 'ticket')).to eq(:active_ticket_fields_from_cache)
    end

    it 'should return change_fields_from_cache for change module' do
      expect(@controller.send(:filter_comp_scope, 'change')).to eq(:change_fields_from_cache)
    end

    it 'should raise exception for invalid module' do
      expect { @controller.send(:filter_comp_scope, 'invalid') }.to raise_error(ArgumentError, 'Invalid module name invalid')
    end
  end
end
