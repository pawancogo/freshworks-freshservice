# frozen_string_literal: true
require_relative '../../spec_helper'

describe Workato::TenantsController, type: :controller do
  include Workato::Api
  routes { Workato::Engine.routes }

  before { setup }

  def setup
    super
    allow_any_instance_of(Workato::Client).to(receive(:make_rest_call).and_return({json_data: {id: 1} }))
    allow_any_instance_of(Workato::Client).to(receive(:fetch_jwt_token).with(1).and_return('wqzcertyu3456'))
    request.headers['HTTP_APP_NAME'] = 'BambooHR'
    @account.reload
    @account.clear_account_features_cache
  end

  describe 'when feature is enabled' do

    before_all do
      @account.add_feature :connector_apps
    end

    it 'should show tenant' do
      get :show, format: 'json'
      expect(parsed_response).not_to be_empty
    end

    it 'should create tenant' do
      post :create, format: 'json'
      expect(response.status).to be(204)
    end

    it 'should send the tenant name ignoring the final component of the full domain for accounts having custom domains during tenant create' do
      full_domain = 'test.customdomain.com'
      expected_tenant_name = "FS Tenant #{account.id} test.customdomain"
      allow_any_instance_of(Account).to receive(:full_domain).and_return(full_domain)
      result = Workato::Client.new.send(:tenant_name)
      expect(result).to eq(expected_tenant_name)
    end

    it 'should get api endpoints' do
      allow_any_instance_of(ApiApplicationController).to receive(:render_errors).and_return(nil)
      get :api_endpoints, params: {customer_id: 1}, format: 'json'
      expect(response.status).to be(204)
    end

    it 'should return tenant not found' do
      allow_any_instance_of(Workato::Client).to(receive(:make_rest_call).and_return({json_data: {}}))
      get :show, format: 'json'
      expect(response).to have_http_status(:not_found)
    end

    it 'should show tenant with created folder' do
      allow_any_instance_of(Workato::Client).to(receive(:fetch_folders).and_return([{id: 1, name: 'BambooHR Integration'}]))
      get :show, format: 'json'
      parsed_response = JSON.parse(response.body)
      expect(parsed_response).not_to be_empty
    end

    it 'should fetch token when tenant is present in Workato' do
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return({ id: 1 }))
      allow_any_instance_of(Workato::Client).to(receive(:fetch_jwt_token).with('1').and_return('wqzcertyu3456'))
      get :jwt_token, format: 'json'
      expect(parsed_response['token']).not_to be_empty
    end

    it 'should return 404 on fetch token when tenant is not present in Workato' do
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return({ }))
      get :jwt_token, format: 'json'
      expect(response.status).to be(404)
    end

    it 'should execute fetch_jwt_token with system user found in members' do
      members_data = [
        { id: 456, external_id: @account.id.to_s, name: 'System User' },
        { id: 457, external_id: 'different_account', name: 'Other User' }
      ]

      allow_any_instance_of(Workato::Client).to receive(:fetch_jwt_token).and_call_original

      # Mock process_request to return different responses based on the call
      call_count = 0
      allow_any_instance_of(Workato::Client).to receive(:process_request) do |_client, _http_param|
        call_count += 1
        if call_count == 1
          # First call is from fetch_tenant
          { id: 1 }
        else
          # Subsequent calls are from fetch_members
          members_data
        end
      end

      # Mock OpenSSL and JWT operations to avoid actual crypto operations
      mock_rsa_key = double('RSA Key')
      allow(OpenSSL::PKey::RSA).to receive(:new).and_return(mock_rsa_key)

      allow(JWT).to receive(:encode) do |payload, _secret, _algorithm|
        expect(payload[:sub]).to include('1:456') # Verify system user is included
        'actual_jwt_token_with_user'
      end

      get :jwt_token, format: 'json'

      expect(response).to be_successful
      expect(parsed_response['token']).to eq('actual_jwt_token_with_user')
    end

    it 'should execute fetch_jwt_token without system user in members' do
      members_data = [
        { id: 124, external_id: 'other_account', name: 'Other User' },
        { id: 125, external_id: 'another_account', name: 'Another User' }
      ]

      allow_any_instance_of(Workato::Client).to receive(:fetch_jwt_token).and_call_original

      call_count = 0
      allow_any_instance_of(Workato::Client).to receive(:process_request) do |_client, _http_param|
        call_count += 1
        if call_count == 1
          { id: 1 }
        else
          members_data
        end
      end

      mock_rsa_key = double('RSA Key')
      allow(OpenSSL::PKey::RSA).to receive(:new).and_return(mock_rsa_key)

      allow(JWT).to receive(:encode) do |payload, _secret, _algorithm|
        expect(payload[:sub]).to match(/#{Workato::WORKATO_CONFIG[:vendor_api_key]}:1$/) # Only customer ID
        'actual_jwt_token_customer_only'
      end

      get :jwt_token, format: 'json'

      expect(response).to be_successful
      expect(parsed_response['token']).to eq('actual_jwt_token_customer_only')
    end

    it 'should execute fetch_jwt_token with empty members array' do
      allow_any_instance_of(Workato::Client).to receive(:fetch_jwt_token).and_call_original

      call_count = 0
      allow_any_instance_of(Workato::Client).to receive(:process_request) do |_client, _http_param|
        call_count += 1
        if call_count == 1
          { id: 1 }
        else
          []
        end
      end

      mock_rsa_key = double('RSA Key')
      allow(OpenSSL::PKey::RSA).to receive(:new).and_return(mock_rsa_key)

      allow(JWT).to receive(:encode) do |payload, _secret, _algorithm|
        expect(payload[:sub]).to match(/#{Workato::WORKATO_CONFIG[:vendor_api_key]}:1$/)
        'actual_jwt_token_empty_members'
      end

      get :jwt_token, format: 'json'

      expect(response).to be_successful
      expect(parsed_response['token']).to eq('actual_jwt_token_empty_members')
    end

    it 'should execute fetch_jwt_token with nil members response' do
      allow_any_instance_of(Workato::Client).to receive(:fetch_jwt_token).and_call_original

      call_count = 0
      allow_any_instance_of(Workato::Client).to receive(:process_request) do |_client, _http_param|
        call_count += 1
        if call_count == 1
          { id: 1 }
        else
          nil
        end
      end

      mock_rsa_key = double('RSA Key')
      allow(OpenSSL::PKey::RSA).to receive(:new).and_return(mock_rsa_key)

      allow(JWT).to receive(:encode) do |payload, _secret, _algorithm|
        expect(payload[:sub]).to match(/#{Workato::WORKATO_CONFIG[:vendor_api_key]}:1$/)
        'actual_jwt_token_nil_members'
      end

      get :jwt_token, format: 'json'

      expect(response).to be_successful
      expect(parsed_response['token']).to eq('actual_jwt_token_nil_members')
    end

    it 'should execute fetch_jwt_token in show action with system user' do
      members_data = [
        { id: 789, external_id: @account.id.to_s, name: 'System User' },
        { id: 790, external_id: 'other_account', name: 'Other User' }
      ]

      allow_any_instance_of(Workato::Client).to receive(:fetch_jwt_token).and_call_original

      allow_any_instance_of(Workato::Client).to receive(:fetch_folders).and_return([{ id: 1, name: 'BambooHR Integration' }])
      allow_any_instance_of(Workato::Client).to receive(:fetch_connections).and_return([])

      call_count = 0
      allow_any_instance_of(Workato::Client).to receive(:process_request) do |_client, _http_param|
        call_count += 1
        if call_count == 1
          { id: 1 }
        else
          members_data
        end
      end

      mock_rsa_key = double('RSA Key')
      allow(OpenSSL::PKey::RSA).to receive(:new).and_return(mock_rsa_key)

      allow(JWT).to receive(:encode) do |payload, _secret, _algorithm|
        expect(payload[:sub]).to include('1:789') # Verify system user is included
        'actual_show_jwt_token'
      end

      get :show, format: 'json'
      parsed_response = JSON.parse(response.body)

      expect(parsed_response['token']).to eq('actual_show_jwt_token')
      expect(parsed_response['id']).to eq(1)
    end

    it 'should fetch endpoints by customer id' do
      client = Workato::Client.new()
      client.fetch_endpoints(1)
      expect(response).to be_successful
    end

    it 'should fetch access profile' do
      allow_any_instance_of(Workato::Client).to(receive(:list_access_profiles).and_return([ {id: 2, api_collection_ids: [1]} ]))
      client = Workato::Client.new()
      client.fetch_access_profile(1, [1])
      expect(response).to be_successful
    end

    it 'should fetch task-usage' do
      allow_any_instance_of(Account).to(receive(:current_instance).and_return(true))
      allow_any_instance_of(Account).to receive_message_chain(:current_instance, :cloned?).and_return(false)
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return({id: 1, task_limit: 5000}))
      get :task_usage, format: 'json'
      expect(response).to be_successful
    end

    it 'should not fetch task-usage if current_tenant is empty' do
      allow_any_instance_of(Account).to(receive(:current_instance).and_return(true))
      allow_any_instance_of(Account).to receive_message_chain(:current_instance, :cloned?).and_return(false)
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return(nil))
      get :task_usage, format: 'json'
      expect(response.status).to eq(404)
    end

    it 'should task-usage even if current_instance is not present' do
      allow_any_instance_of(Account).to(receive(:current_instance).and_return(false))
      get :task_usage, format: 'json'
      expect(response).to be_successful
    end

    it 'should fetch the billing end date of parent account when the tenant is sandbox account' do
      allow_any_instance_of(Account).to(receive(:current_instance).and_return(true))
      allow_any_instance_of(Account).to receive_message_chain(:current_instance, :cloned?).and_return(true)
      allow_any_instance_of(Account).to receive_message_chain(:current_instance, :source_account_id).and_return(@account.id)
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return({id: 1, task_limit: 5000}))
      get :task_usage, format: 'json'
      expect(response).to be_successful
    end

    it 'should not initialize the external_id if account is not present' do
      allow(Account).to receive(:current).and_return(nil)
      client = Workato::Client.new()
      expect(client.instance_variable_get(:@external_id)).to be_nil
    end

    it 'should fetch tenants' do
      client = Workato::Client.new()
      client.fetch_tenants({page: 1})
      expect(response).to be_successful
    end

    it 'should delete the tenant' do
      client = Workato::Client.new()
      client.delete_tenant({id: 1})
      expect(response).to be_successful
    end

    it 'should update tenant' do
      client = Workato::Client.new()
      client.update_tenant({plan_id: 14, custom_task_limit: 5000, billing_start_date: Time.now.to_i.to_s})
      expect(response).to be_successful
    end

    it 'should call visible folders with array' do
      client = Workato::Client.new()
      client.visible_folder([{id: 1, name: 'Editable Recipes'}])
      expect(response).to be_successful
    end

    it 'should call visible folders' do
      client = Workato::Client.new()
      client.visible_folder({id: 1, name: 'Editable Recipes'})
      expect(response).to be_successful
    end

    it 'should fetch list-access-profiles' do
      client = Workato::Client.new()
      client.send(:list_access_profiles, 1)
      expect(response).to be_successful
    end

    it 'should call domain' do
      client = Workato::Client.new()
      client.send(:domain)
      expect(response).to be_successful
    end

    it 'should find tenant' do
      client = Workato::Client.new()
      client.send(:fetch_tenant)
      expect(response).to be_successful
    end

    it 'should find tenant without fetch tenants' do
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenants).and_return(nil))
      client = Workato::Client.new()
      client.send(:fetch_tenant)
      expect(response).to be_successful
    end

    it 'should update plam' do
      client = Workato::Client.new()
      client.plan_update({action: 'plan_update'})
      expect(response).to be_successful
    end

    it 'should configure api endpoints when folder is present for the tenant in Workato' do
      allow_any_instance_of(Workato::Client).to(receive(:fetch_folders).and_return([{id: 1, name: 'BambooHR Integration'}]))
      put :configure_api_endpoints, body: { folder_id: 1 }.to_json, format: 'json'
      expect(response).to be_successful
    end

    it 'should return 404 on configure api endpoints when folder is not present for the tenant in Workato' do
      allow_any_instance_of(Workato::Client).to(receive(:fetch_folders).and_return([{id: 1, name: 'BambooHR Integration'}]))
      put :configure_api_endpoints, body: { folder_id: 2 }.to_json, format: 'json'
      expect(response.status).to be(404)
    end

    it 'should not fetch task-usage' do
      allow_any_instance_of(Workato::Client).to receive(:task_usage).and_return(nil)
      get :task_usage, format: 'json'
      expect(response).not_to be_successful
    end

    it 'should fetch tenant alerts config' do
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return(nil))
      allow_any_instance_of(Workato::Client).to(receive(:make_rest_call).and_return({json_data: {result: [{data: {AlertEnabled: 'true', AgentIDs: '1, 2, 3'}}]} }))
      get :fetch_tenant_alert_config, params: { customer_id: 1 }, format: 'json'
      expect(parsed_response).not_to be_empty
      response.should be_successful
    end

    it 'should fetch tenant alerts config when there is only one user email configured' do
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return(nil))
      allow_any_instance_of(Workato::Client).to(receive(:make_rest_call).and_return({json_data: {result: [{data: {AlertEnabled: 'true', AgentIDs: '1'}}]} }))
      get :fetch_tenant_alert_config, params: { customer_id: 1 }, format: 'json'
      expect(parsed_response).not_to be_empty
      response.should be_successful
    end

    it 'should fetch tenant alerts config' do
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return(nil))
      allow_any_instance_of(Workato::Client).to(receive(:make_rest_call).and_return({json_data: {result: []} }))
      get :fetch_tenant_alert_config, params: { customer_id: 1 }, format: 'json'
      expect(parsed_response).to be_empty
      response.should be_successful
    end

    it 'should update tenant alerts config when alert pref is true' do
      error_alert_recipe = { id: 123, folder_id: 12, name: 'Error Alert', running: false }
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return(nil))
      allow_any_instance_of(Workato::Client).to(receive(:fetch_recipes).with({folder_id: 12}).and_return([error_alert_recipe]))
      allow_any_instance_of(Workato::Client).to(receive(:make_rest_call).and_return({json_data: {result: [{data: {AlertEnabled: true, AgentIDs: '1, 2, 3'}}]} }))
      put :configure_tenant_alerts, params: { 'users': [1, 2, 3], 'pref': true, 'connections': [{'id': 1, 'folder_id': 12, 'provider': 'rest'}], 'folder_id': 12 }, format: 'json'
      expect(parsed_response).not_to be_empty
      response.should be_successful
    end

    it 'should update tenant alerts config when alert pref is false' do
      error_alert_recipe = { id: 123, folder_id: 12, name: 'Error Alert', running: true }
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return(nil))
      allow_any_instance_of(Workato::Client).to(receive(:fetch_recipes).with({folder_id: 12}).and_return([error_alert_recipe]))
      allow_any_instance_of(Workato::Client).to(receive(:make_rest_call).and_return({json_data: {result: [{data: {AlertEnabled: true, AgentIDs: '1, 2, 3'}}]} }))
      put :configure_tenant_alerts, params: { 'users': [1, 2, 3], 'pref': false, 'connections': [{'id': 1, 'folder_id': 12, 'provider': 'rest'}], 'folder_id': 12, 'format': 'json', 'controller': 'workato/tenants', 'action': 'configure_tenant_alerts', 'tenant': {'users': [1, 2, 3], 'pref': false, 'connections': [{'id': 1, 'folder_id': 12, 'provider': 'rest'}], 'folder_id': 12}}, format: 'json'
      expect(parsed_response).not_to be_empty
      response.should be_successful
    end

    it 'should update tenant alerts config when there are no lookup data' do
      error_alert_recipe = { id: 123, folder_id: 12, name: 'Error Alert', running: true }
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return(nil))
      allow_any_instance_of(Workato::Client).to(receive(:fetch_recipes).with({folder_id: 12}).and_return([error_alert_recipe]))
      allow_any_instance_of(Workato::Client).to(receive(:make_rest_call).and_return({json_data: {result: []} }))
      put :configure_tenant_alerts, params: { 'users': [1, 2, 3], 'pref': false, 'connections': [{'id': 1, 'folder_id': 12, 'provider': 'rest'}], 'folder_id': 12, 'format': 'json', 'controller': 'workato/tenants', 'action': 'configure_tenant_alerts', 'tenant': {'users': [1, 2, 3], 'pref': false, 'connections': [{'id': 1, 'folder_id': 12, 'provider': 'rest'}], 'folder_id': 12}}, format: 'json'
      expect(parsed_response).not_to be_empty
      response.should be_successful
    end

    it 'should update tenant alerts config when there are lookup data' do
      error_alert_recipe = { id: 123, folder_id: 12, name: 'Error Alert', running: true }
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return({id: Account.current.id}))
      allow_any_instance_of(Workato::Client).to(receive(:fetch_recipes).with({folder_id: 12}).and_return([error_alert_recipe]))
      allow_any_instance_of(Workato::Client).to(receive(:make_rest_call).and_return({json_data: {result: [{name: 'Alert Preferences', id: 124}]} }))
      put :configure_tenant_alerts, params: { 'users': [1, 2, 3], 'pref': false, 'connections': [{'id': 1, 'folder_id': 12, 'provider': 'rest'}], 'folder_id': 12, 'format': 'json', 'controller': 'workato/tenants', 'action': 'configure_tenant_alerts', 'tenant': {'users': [1, 2, 3], 'pref': false, 'connections': [{'id': 1, 'folder_id': 12, 'provider': 'rest'}], 'folder_id': 12}}, format: 'json'
      expect(parsed_response).not_to be_empty
      response.should be_successful
    end

    it 'should update tenant alerts config when there are no lookup table' do
      error_alert_recipe = { id: 123, folder_id: 12, name: 'Error Alert', running: true }
      allow_any_instance_of(Workato::Client).to(receive(:configure_alerts).and_return(nil))
      allow_any_instance_of(ApiApplicationController).to receive(:render_errors).and_return('It should be a valid request', code: :invalid_request)
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return({id: Account.current.id}))
      allow_any_instance_of(Workato::Client).to(receive(:fetch_recipes).with({folder_id: 12}).and_return([error_alert_recipe]))
      allow_any_instance_of(Workato::Client).to(receive(:make_rest_call).and_return({json_data: {result: [{name: 'Config Api', id: 124}]} }))
      put :configure_tenant_alerts, params: { 'users': [1, 2, 3], 'pref': false, 'connections': [{'id': 1, 'folder_id': 12, 'provider': 'rest'}], 'folder_id': 12, 'format': 'json', 'controller': 'workato/tenants', 'action': 'configure_tenant_alerts', 'tenant': {'users': [1, 2, 3], 'pref': false, 'connections': [{'id': 1, 'folder_id': 12, 'provider': 'rest'}], 'folder_id': 12}}, format: 'json'
      expect(parsed_response).to be_nil
    end

    describe 'app_type parameter handling' do
      context 'when app_type is ATS' do
        it 'should create tenant when onboarding feature is enabled' do
          @account.add_feature :employee_onboarding unless @account.features_included?(:employee_onboarding)
          post :create, params: { app_type: 'ats' }, format: 'json'
          expect(response.status).to be(204)
        end

        it 'should handle uppercase ATS app_type' do
          @account.add_feature :employee_onboarding unless @account.features_included?(:employee_onboarding)
          post :create, params: { app_type: 'ATS' }, format: 'json'
          expect(response.status).to be(204)
        end

        it 'should accept valid app_type with extra whitespace' do
          @account.add_feature :employee_onboarding unless @account.features_included?(:employee_onboarding)
          post :create, params: { app_type: '  ATS  ' }, format: 'json'
          expect(response.status).to be(204)
        end

        it 'should return 403 error when onboarding feature is not enabled' do
          @account.remove_feature :employee_onboarding
          post :create, params: { app_type: 'ats' }, format: 'json'
          expect(response.status).to be(403)
          expect(response.body).to include('This account does not have Employee onboarding feature enabled.')
        end
      end

      context 'when app_type is invalid' do
        it 'should return 400 error for invalid app_type' do
          post :create, params: { app_type: 'invalid_app_type' }, format: 'json'
          expect(response.status).to be(400)
          expect(response.body).to include('Invalid app type received')
          expect(response.body).to include('ats')
        end

        it 'should return 400 error for malicious script injection' do
          post :create, params: { app_type: '<script>alert("xss")</script>' }, format: 'json'
          expect(response.status).to be(400)
          expect(response.body).to include('Invalid app type received')
        end

        it 'should return 400 error for SQL injection attempt' do
          post :create, params: { app_type: "'; DROP TABLE users; --" }, format: 'json'
          expect(response.status).to be(400)
          expect(response.body).to include('Invalid app type received')
        end

        it 'should return 400 error for XSS attempt with img tag' do
          post :create, params: { app_type: '<img src=x onerror=alert(1)>' }, format: 'json'
          expect(response.status).to be(400)
          expect(response.body).to include('Invalid app type received')
        end

        it 'should return 400 error for command injection attempt' do
          post :create, params: { app_type: '$(rm -rf /)' }, format: 'json'
          expect(response.status).to be(400)
          expect(response.body).to include('Invalid app type received')
        end
      end

      context 'edge cases' do
        it 'should handle integer input by converting to string' do
          post :create, params: { app_type: 123 }, format: 'json'
          expect(response.status).to be(400)
          expect(response.body).to include('Invalid app type received')
        end

        it 'should handle boolean input by converting to string' do
          post :create, params: { app_type: true }, format: 'json'
          expect(response.status).to be(400)
          expect(response.body).to include('Invalid app type received')
        end

        it 'should handle array input by converting to string' do
          post :create, params: { app_type: ['ats'] }, format: 'json'
          expect(response.status).to be(400)
          expect(response.body).to include('Invalid app type received')
        end

        it 'should handle hash input by converting to string' do
          post :create, params: { app_type: { value: 'ats' } }, format: 'json'
          expect(response.status).to be(400)
          expect(response.body).to include('Invalid app type received')
        end
      end
    end
  end

  describe '#api_endpoints' do
    it 'should fetch api_endpoints when tenant is present in Workato' do
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return({ id: 1 }))
      allow_any_instance_of(Workato::Client).to(receive(:make_rest_call).and_return({json_data: {result: [ {id: 1, api_collection_id: 1} ]} }))
      allow_any_instance_of(Workato::Client).to(receive(:list_access_profiles).and_return([ {id: 2, api_collection_ids: [1]} ]))
      get :api_endpoints, format: 'json'
      expect(parsed_response).not_to be_empty
    end

    it 'should return 404 on fetch api_endpoints when tenant is not present in Workato' do
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return({ }))
      get :api_endpoints, format: 'json'
      expect(response.status).to be(404)
    end
  end
end
