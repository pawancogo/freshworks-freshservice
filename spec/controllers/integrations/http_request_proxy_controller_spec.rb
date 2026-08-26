# frozen_string_literal: true

require 'spec_helper'

describe HttpRequestProxyController do
  include IntegrationsHelper
  include HashUtil

  setup :activate_authlogic

  before do
    @user = add_test_agent(@account)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
  end

  describe 'Harvest :: HttpRequestProxyController' do

    before(:each) do
      log_in(@user)
    end

    it 'should fetch data for harvest with user_credentials' do
      create_user_credentials({ user_id: @user.id, auth_info: { username: 'dummy@example.com',
        password: 'dummypassword' }, account_id: @account.id, application_name: 'harvest', configs: { inputs: { title: 'Harvest',
        domain: 'sathishharvest.harvestapp.com', harvest_note: 'Freshdesk Ticket # {{ticket.id}}' } } })
      post :fetch, params: { rest_url: 'daily', content_type: 'application/xml', domain: 'sathishharvest.harvestapp.com',
                    ssl_enabled: 'true', accept_type: 'application/xml', method: 'get', username: 'dummy@example.com',
                    use_server_password: 'true', app_name: 'harvest', controller: 'http_request_proxy', action: 'fetch',
                    password: 'dummypassword' }
      response.body.should_not be_nil
    end
  end

  describe 'Survey Monkey :: HttpRequestProxyController' do
    let(:survey_monkey_app) do
      FactoryBot.create(:installed_application, {
        application_id: Integrations::Application.find_by(name: 'surveymonkey').id,
        account_id: @account.id,
        configs: {
          inputs: {
            'refresh_token' => '',
            'oauth_token' => 'dummytoken',
            'survey_text' => 'Would be awesome to hear back.',
            'survey_link' => '',
            'survey_id' => '53833928',
            'collector_id' => '55458745',
            'send_while' => '1',
            'groups' => { '0' => { 'survey_id' => '53833928', 'collector_id' => '55458745' } }
          }
        }
      })
    end

    let(:expected_survey_response) do
      {
        'data' => [
          { 'id' => '53833928', 'title' => 'Customer Feedback Survey' },
          { 'id' => '53833929', 'title' => 'Product Satisfaction Survey' }
        ]
      }
    end

    let(:survey_monkey_params) do
      {
        body: '{"fields": ["title", "survey_id"]}',
        method: 'post',
        rest_url: 'v3/surveys',
        domain: 'api.surveymonkey.net',
        ssl_enabled: 'true',
        accept_type: nil,
        username: '',
        use_server_password: 'true',
        app_name: 'surveymonkey',
        resource: 'v3/surveys'
      }
    end

    before do
      survey_monkey_app # Trigger creation
      log_in(@user)
      allow_any_instance_of(HttpRequestProxyController).to receive(:verify_domain).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?)
    end

    context 'when fetching survey data' do
      before do
        allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(true)
        allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({
          text: expected_survey_response.to_json,
          content_type: 'application/json',
          status: 200,
          'x-headers' => {}
        })
      end

      it 'returns survey data with proper response structure and populates custom_auth_header with Bearer token when use_server_password is true' do
        expect(controller).to receive(:populate_server_password) do
          expect(controller.params[:custom_auth_header]).to eq({
            'Authorization' => "Bearer #{survey_monkey_app.configs[:inputs]['oauth_token']}"
          })
        end.and_call_original

        post :fetch, params: survey_monkey_params

        expect(response).to be_successful
        expect(response.status).to eq(200)
        expect(response.content_type).to include('application/json')

        response_body = JSON.parse(response.body)
        expect(response_body['data']).to be_an(Array)
        expect(response_body['data'].first['id']).to eq('53833928')
        expect(response_body['data'].first['title']).to eq('Customer Feedback Survey')
      end
    end

    context 'when user lacks admin_tasks privilege' do
      before do
        allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(false)
      end

      it 'returns unauthorized status' do
        post :fetch, params: survey_monkey_params
        expect(response.status).to eq(401)
      end
    end
  end

  describe 'JIRA :: HttpRequestProxyController' do

    before do
      @jira_application = create_installed_application('jira', @account, jira_configs)
      allow_any_instance_of(HttpRequestProxyController).to receive(:verify_domain).and_return(true)
    end

    before(:each) do
      log_in(@user)
      stub_request(:get, %r{https://freshbugs\.atlassian\.net/rest/api/2/(?:project/AIS|latest/FS)})
        .to_return(status: 200, body: '{}', headers: { 'Content-Type' => 'application/json' })
      stub_request(:get, %r{https://id\.atlassian\.com/})
        .to_return(status: 200, body: '{}', headers: { 'Content-Type' => 'application/json' })
    end

    it 'should fetch the data even without rest_url passed in params' do
      required_params = jira_request_params
      required_params['request_type'] = 'fetch_projects'
      required_params['required_keys'] = { 'project_key' => 'AIS' }
      post :fetch, params: required_params
      expect(response.status).to eq(200)
    end

    it 'should fetch the data even with rest_url when request is coming from legacy UI' do
      required_params = jira_request_params
      required_params['rest_url'] = 'rest/api/2/latest/FS'
      required_params['method'] = 'get'
      required_params['legacy_ui'] = true
      post :fetch, params: required_params
      expect(response.status).to eq(200)
    end

    it 'should not fetch the data when rest_url is passed in params for jira and return 422' do
      required_params = jira_request_params
      required_params['request_type'] = 'fetch_projects'
      required_params['required_keys'] = { 'project_key' => 'AIS' }
      required_params['rest_url'] = 'rest/api/2/latest/FS'
      post :fetch, params: required_params
      expect(response.status).to eq(422)
    end

    it 'should throw 400 when the required_keys passed are not part of permitted_keys' do
      required_params = jira_request_params
      required_params['request_type'] = 'fetch_projects'
      required_params['required_keys'] = { 'project_key' => 'AIS', 'issue_id': '1234' }
      post :fetch, params: required_params
      expect(response.status).to eq(400)
    end

    it 'should throw 400 when the request_type passed is not a expected one' do
      required_params = jira_request_params
      required_params['request_type'] = 'delete_project'
      required_params['required_keys'] = { 'project_key' => 'AIS' }
      post :fetch, params: required_params
      expect(response.status).to eq(400)
    end

    it 'should throw 422 when the required_keys is not passed' do
      required_params = jira_request_params
      required_params['request_type'] = 'fetch_projects'
      post :fetch, params: required_params
      expect(response.status).to eq(422)
    end

    it 'should throw 422 when the request_type is not passed' do
      required_params = jira_request_params
      required_params['required_keys'] = { 'project_key' => 'AIS' }
      post :fetch, params: required_params
      expect(response.status).to eq(422)
    end
  end

  describe 'Salesforce :: HttpRequestProxyController' do

    before do
      @salesforce_application = create_installed_application('salesforce', @account, salesforce_configs)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    end

    before(:each) do
      log_in(@user)
      allow_any_instance_of(HttpRequestProxyController).to receive(:verify_domain).and_return(true)
    end

    it 'should make the fetch call for salesforce' do
      access_token = OAuth2::AccessToken.new(OAuth2::Client.new('token_aaa', 'secret_aaa'), 'token_aaa')
      allow_any_instance_of(HttpRequestProxyController).to receive(:get_oauth2_access_token)
        .with('salesforce', @salesforce_application[:configs][:inputs]["refresh_token"], 'salesforce')
        .and_return(access_token)
      stub_request(:get, %r{https://d28000000wycxeao-dev-ed.my.salesforce.com/*}).with(headers: {'Accept' => /.*/, 'Accept-Encoding' => /.*/, 'Authorization' => /.*/, 'Content-Type' => /.*/, 'User-Agent' => /.*/ }).
      to_return(status: 200, body: '', headers: {})
      required_params = salesforce_request_params
      post :fetch, params: required_params
      expect(response.status).to eq(200)
    end

    it 'should make the fetch call for salesforce' do
      access_token = OAuth2::AccessToken.new(OAuth2::Client.new('token_aaa', 'secret_aaa'), nil)
      allow_any_instance_of(HttpRequestProxyController).to receive(:get_oauth2_access_token)
        .with('salesforce', @salesforce_application[:configs][:inputs]["refresh_token"], 'salesforce')
        .and_return(access_token)
      stub_request(:get, %r{https://d28000000wycxeao-dev-ed.my.salesforce.com/*}).with(headers: {'Accept' => /.*/, 'Accept-Encoding' => /.*/, 'Authorization' => /.*/, 'Content-Type' => /.*/, 'User-Agent' => /.*/ }).
      to_return(status: 200, body: '', headers: {})
      required_params = salesforce_request_params
      post :fetch, params: required_params
      expect(response.status).to eq(200)
    end

    it 'should get the access token when its nil' do
      modified_salesforce_configs = salesforce_configs
      modified_salesforce_configs[:inputs]['oauth_token'] = 'token_aaa'
      modified_salesforce_configs[:inputs]['refresh_token'] = nil
      salesforce_application = create_installed_application('salesforce', @account, modified_salesforce_configs)
      access_token = OAuth2::AccessToken.new(OAuth2::Client.new('token_aaa', 'secret_aaa'), 'token_aaa')
      allow_any_instance_of(HttpRequestProxyController).to receive(:get_oauth2_access_token)
        .with('salesforce', salesforce_application[:configs][:inputs]["refresh_token"], 'salesforce')
        .and_return(access_token)
      stub_request(:get, %r{https://d28000000wycxeao-dev-ed.my.salesforce.com/*}).with(headers: {'Accept' => /.*/, 'Accept-Encoding' => /.*/, 'Authorization' => /.*/, 'Content-Type' => /.*/, 'User-Agent' => /.*/ }).
      to_return(status: 200, body: '', headers: {})
      required_params = salesforce_request_params
      post :fetch, params: required_params
      expect(response.status).to eq(200)
    end

    it 'should raise exception when the auth token is not fetched and it should make the call using the access_token in db' do
      allow_any_instance_of(HttpRequestProxyController).to receive(:get_oauth2_access_token).and_raise(OAuth2::Error)
      stub_request(:get, %r{https://d28000000wycxeao-dev-ed.my.salesforce.com/*}).with(headers: {'Accept' => /.*/, 'Accept-Encoding' => /.*/, 'Authorization' => /.*/, 'Content-Type' => /.*/, 'User-Agent' => /.*/ }).
      to_return(status: 200, body: '', headers: {})
      required_params = salesforce_request_params
      post :fetch, params: required_params
    end
  end

  describe 'SugarCRM :: HttpRequestProxyController' do
    let(:sugarcrm_app) { create_installed_application('sugarcrm', @account, sugarcrm_configs) }

    let(:expected_sugarcrm_response) do
      {
        'result_count' => 1,
        'entry_list' => [
          {
            'id' => '12345',
            'module_name' => 'Accounts',
            'name_value_list' => {
              'id' => { 'name' => 'id', 'value' => '12345' },
              'name' => { 'name' => 'name', 'value' => 'Acme Corporation' }
            }
          }
        ]
      }
    end

    let(:sugarcrm_params) do
      {
        use_server_password: true,
        app_name: 'sugarcrm',
        domain: sugarcrm_configs[:inputs]['domain'],
        body: '{"method":"get_entry_list","input_type":"JSON","response_type":"JSON","rest_data":{"session":"%{SESSION_ID}","module_name":"Accounts","query":"","order_by":"","offset":0,"select_fields":["id","name"],"link_name_to_fields_array":[],"max_results":1,"deleted":0}}'
      }
    end

    before do
      log_in(@user)
      sugarcrm_app
      allow_any_instance_of(HttpRequestProxyController).to receive(:verify_domain).and_return(true)

      allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({
        text: expected_sugarcrm_response.to_json,
        content_type: 'application/json',
        status: 200,
        'x-headers' => {}
      })
    end

    context 'when fetching account data' do
      it 'returns SugarCRM account data with proper structure, substitutes session_id in request body, and sets domain_verified flag through populate_server_password' do
        expect(controller).to receive(:populate_server_password) do
          # Verify that session_id gets substituted in the body
          expect(controller.params[:body]).to include(sugarcrm_configs[:inputs]['session_id'])
          # Verify that domain_verified flag is set to true
          expect(controller.instance_variable_get(:@domain_verified)).to be_truthy
        end.and_call_original

        post :fetch, params: sugarcrm_params

        expect(response).to be_successful
        expect(response.status).to eq(200)
        expect(response.content_type).to include('application/json')

        response_body = JSON.parse(response.body)
        expect(response_body['result_count']).to eq(1)
        expect(response_body['entry_list']).to be_an(Array)
        expect(response_body['entry_list'].first['id']).to eq('12345')
        expect(response_body['entry_list'].first['name_value_list']['name']['value']).to eq('Acme Corporation')
      end
    end
  end

  describe 'Bomgar :: HttpRequestProxyController' do
    let(:bomgar_app) { create_installed_application('bomgar', @account, bomgar_configs) }

    let(:expected_bomgar_response) do
      {
        'sessions' => [
          {
            'session_id' => 'BOM12345',
            'customer_name' => 'John Doe',
            'status' => 'active',
            'start_time' => '2023-12-01T10:00:00Z'
          }
        ]
      }
    end

    let(:bomgar_params) do
      {
        use_server_password: true,
        app_name: 'bomgar',
        domain: bomgar_configs[:inputs]['bomgar_url'],
        user_name: bomgar_configs[:inputs]['user_name']
      }
    end

    before do
      log_in(@user)
      bomgar_app
      allow(bomgar_app).to receive(:configsdecrypt_password).and_return('decrypted_password')
      allow_any_instance_of(HttpRequestProxyController).to receive(:verify_domain).and_return(true)
    end

    context 'when fetching session data' do
      before do
        allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({
          text: expected_bomgar_response.to_json,
          content_type: 'application/json',
          status: 200,
          'x-headers' => {}
        })
      end

      it 'returns Bomgar session data with proper structure and populates password from installed application' do
        expect(controller).to receive(:populate_server_password) do
          expect(controller.params[:password]).to eq('decrypted_password')
          expect(controller.instance_variable_get(:@domain_verified)).to be_truthy
        end.and_call_original

        post :fetch, params: bomgar_params

        expect(response).to be_successful
        expect(response.status).to eq(200)
        expect(response.content_type).to include('application/json')

        response_body = JSON.parse(response.body)
        expect(response_body['sessions']).to be_an(Array)
        expect(response_body['sessions'].first['session_id']).to eq('BOM12345')
        expect(response_body['sessions'].first['customer_name']).to eq('John Doe')
        expect(response_body['sessions'].first['status']).to eq('active')
      end
    end

    context 'when populating custom auth headers' do
      let(:custom_headers_params) do
        bomgar_params.merge({
          additional_custom_header: '{"Authorization": "Bearer token123", "X-API-Key": "secret"}',
          custom_auth_header: { 'X-Existing' => 'value' }
        })
      end

      before do
        allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({
          text: expected_bomgar_response.to_json,
          content_type: 'application/json',
          status: 200,
          'x-headers' => {}
        })
      end

      it 'merges additional custom headers with existing auth headers' do
        expect(controller).to receive(:populate_additional_headers) do
          expected_merged_headers = {
            'X-Existing' => 'value',
            'Authorization' => 'Bearer token123',
            'X-API-Key' => 'secret'
          }
          expect(controller.params[:custom_auth_header]).to eq(expected_merged_headers)
        end.and_call_original

        post :fetch, params: custom_headers_params
        expect(response).to be_successful
      end
    end

    context 'when JSON parsing fails in populate_additional_headers' do
      let(:invalid_json_params) do
        bomgar_params.merge(additional_custom_header: '{invalid_json}')
      end

      it 'rescues JSON parse error and reports to NewRelic' do
        expect(NewRelic::Agent).to receive(:notice_error).at_least(:once)

        allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({
          text: '{}',
          content_type: 'application/json',
          status: 200,
          'x-headers' => {}
        })

        post :fetch, params: invalid_json_params

        # Should still succeed despite JSON parsing error in headers
        expect(response).to be_successful
      end
    end
  end

  describe 'Workflow Max :: HttpRequestProxyController' do
    let(:workflow_max_app) { create_installed_application('workflow_max', @account, workflow_max_configs) }

    let(:expected_workflow_response) do
      {
        'jobs' => [
          {
            'id' => 'WF12345',
            'name' => 'Support Ticket Resolution',
            'status' => 'In Progress',
            'client_name' => 'Acme Corp',
            'created_date' => '2023-12-01T10:00:00Z'
          }
        ]
      }
    end

    let(:workflow_max_params) do
      {
        use_server_password: true,
        app_name: 'workflow_max',
        api_key: workflow_max_configs[:inputs]['api_key'],
        account_key: workflow_max_configs[:inputs]['account_key']
      }
    end

    before do
      log_in(@user)
      workflow_max_app
      allow_any_instance_of(HttpRequestProxyController).to receive(:verify_domain).and_return(true)

      allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({
        text: expected_workflow_response.to_json,
        content_type: 'application/json',
        status: 200,
        'x-headers' => {}
      })
    end

    context 'when fetching job data' do
      it 'returns Workflow Max job data with proper structure' do
        allow_any_instance_of(HttpRequestProxyController).to receive(:validate_and_reset_oauth_token).with(workflow_max_app)
        allow_any_instance_of(HttpRequestProxyController).to receive(:build_request_for_workflow_max).with(workflow_max_app)

        post :fetch, params: workflow_max_params

        expect(response).to be_successful
        expect(response.status).to eq(200)
        expect(response.content_type).to include('application/json')

        response_body = JSON.parse(response.body)
        expect(response_body['jobs']).to be_an(Array)
        expect(response_body['jobs'].first['id']).to eq('WF12345')
        expect(response_body['jobs'].first['name']).to eq('Support Ticket Resolution')
        expect(response_body['jobs'].first['status']).to eq('In Progress')
        expect(response_body['jobs'].first['client_name']).to eq('Acme Corp')
      end
    end
  end

  describe 'Manage Dispatch Rules Privilege :: HttpRequestProxyController' do
    let(:webhook_params_with_credential_id_present) do
      {
        check_status_code: true,
        method: 'get',
        domain: 'https://freshbugs.atlassian.net',
        rest_url: '/rest/api/latest/project',
        test_workflow_webhook: true,
        credential_id: '13'
      }
    end

    let(:webhook_params_with_credential_id_empty) do
      {
        check_status_code: true,
        method: 'get',
        domain: 'https://freshbugs.atlassian.net',
        rest_url: '/rest/api/latest/project',
        test_workflow_webhook: true,
        credential_id: ''
      }
    end

    let(:params_with_credential_id_not_present) do
      {
        method: 'get',
        domain: 'https://freshbugs.atlassian.net',
        rest_url: '/rest/api/latest/project',
      }
    end

    let(:mock_response) do
      { text: '{}', content_type: 'application/json', status: 200, 'x-headers' => {} }
    end

    before do
      log_in(@user)
      allow_any_instance_of(User).to receive(:privilege?)
      allow_any_instance_of(HttpRequestProxyController).to receive(:fetch_credentials).and_return({})
      allow_any_instance_of(HttpRequestProxyForWf).to receive(:fetch).and_return(mock_response)
      allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return(mock_response)
    end

    context 'when credential_id is present' do
      it 'fetches the credentials and allows the request when user has manage_dispatch_rules privilege' do
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_dispatch_rules).and_return(true)
        expect(controller).to receive(:fetch_credentials)
        post :fetch, params: webhook_params_with_credential_id_present
        expect(response.status).to eq(200)
      end

      it 'returns unauthorized and does not fetch credentials when user lacks manage_dispatch_rules privilege' do
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_dispatch_rules).and_return(false)
        expect(controller).not_to receive(:fetch_credentials)
        post :fetch, params: webhook_params_with_credential_id_present
        expect(response.status).to eq(401)
      end
    end

    context 'when credential_id is present but empty string' do
      it 'does not fetch credentials but allows the request when user has manage_dispatch_rules privilege' do
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_dispatch_rules).and_return(true)
        expect(controller).not_to receive(:fetch_credentials)
        post :fetch, params: webhook_params_with_credential_id_empty
        expect(response.status).to eq(200)
      end

      it 'returns unauthorized and does not fetch credentials when user lacks manage_dispatch_rules privilege' do
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_dispatch_rules).and_return(false)
        expect(controller).not_to receive(:fetch_credentials)
        post :fetch, params: webhook_params_with_credential_id_empty
        expect(response.status).to eq(401)
      end
    end

    context 'when credential_id is not present' do
      before do
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_dispatch_rules).and_return(false)
        allow_any_instance_of(HttpRequestProxyController).to receive(:verify_domain).and_return(true)
      end

      it 'does not fetch credentials and allows the request' do
        expect(controller).not_to receive(:check_manage_dispatch_rules_privilege)
        expect(controller).not_to receive(:fetch_credentials)
        post :fetch, params: params_with_credential_id_not_present
        expect(response.status).to eq(200)
      end
    end
  end

  describe 'Quickbooks :: HttpRequestProxyController' do
    let(:quickbooks_app) { create_installed_application('quickbooks', @account, quickbooks_configs) }

    let(:expected_quickbooks_response) do
      {
        'customers' => [
          {
            'id' => 'QB12345',
            'name' => 'Acme Corporation',
            'email' => 'contact@acme.com',
            'balance' => '2500.00',
            'status' => 'active'
          }
        ]
      }
    end

    let(:quickbooks_params) do
      {
        use_server_password: true,
        app_name: 'quickbooks',
        api_url: quickbooks_configs[:inputs]['api_url'],
        api_key: quickbooks_configs[:inputs]['api_key']
      }
    end

    before do
      log_in(@user)
      quickbooks_app
      allow(quickbooks_app).to receive(:configsdecrypt_password).and_return('decrypted_api_password')

      allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({
        text: expected_quickbooks_response.to_json,
        content_type: 'application/json',
        status: 200,
        'x-headers' => {}
      })
    end

    context 'when fetching customer data' do
      it 'returns Quickbooks customer data with proper structure and populates password from installed application' do
        allow_any_instance_of(HttpRequestProxyController).to receive(:verify_domain).and_return(true)
        expect(controller).to receive(:populate_server_password) do
          expect(controller.params[:password]).to eq('decrypted_api_password')
        end.and_call_original

        post :fetch, params: quickbooks_params

        expect(response).to be_successful
        expect(response.status).to eq(200)
        expect(response.content_type).to include('application/json')

        response_body = JSON.parse(response.body)
        expect(response_body['customers']).to be_an(Array)
        expect(response_body['customers'].first['id']).to eq('QB12345')
        expect(response_body['customers'].first['name']).to eq('Acme Corporation')
        expect(response_body['customers'].first['email']).to eq('contact@acme.com')
        expect(response_body['customers'].first['balance']).to eq('2500.00')
        expect(response_body['customers'].first['status']).to eq('active')
      end

      it 'rescues URI parse error and reports to NewRelic' do
        expect(NewRelic::Agent).to receive(:notice_error).at_least(:once)
        post :fetch, params: quickbooks_params.merge(domain: 'invalid url')
        expect(response.status).to eq(404)
      end
    end
  end
end

def jira_request_params
  {
    'domain' => 'https://freshbugs.atlassian.net',
    'ssl_enabled' => 'true',
    'use_server_password' => true,
    'app_name' => 'jira',
    'version' => 'private',
    'format' => 'json',
    'controller' => 'http_request_proxy',
    'action' => 'fetch',
    'http_request_proxy' => {
      'ssl_enabled' => 'true',
      'use_server_password' => true,
      'app_name' => 'jira',
    }
  }
end

def successfull_jira_response
  {
    "text": "[{\"attributes\":{\"type\":\"Contact\",\"url\":\"/services/data/v35.0/sobjects/Contact/0030K00001ldOdeQAE\"},\"Name\":\"r Karthik\",\"Id\":\"0030K00001ldOdeQAE\",\"MasterRecordId\":null,\"LastName\":\"Karthik\",\"FirstName\":\"r\",\"Email\":\"andrea@freshservice.com\"}]",
    "content_type": "application/json",
    "status": 200
  }
end

def salesforce_request_params
  {
    'rest_url': 'services/data/v35.0/search?q=FIND {andrea@freshservice.com} IN EMAIL FIELDS RETURNING Contact(Name,Id,MasterRecordId,LastName,FirstName,Email), Lead(Name,Id,IsDeleted,MasterRecordId)',
    'method': 'get',
    'domain': 'https://d28000000wycxeao-dev-ed.my.salesforce.com',
    'ssl_enabled': 'true',
    'use_server_password': true,
    'app_name': 'salesforce'
  }
end

def jira_configs
  {
    inputs: {
      'title' => 'Atlassian Jira',
      'domain': 'https://freshbugs.atlassian.net',
      'username': 'admin@freshbugs.com',
      'jira_note' => 'rspec Testing Ticket',
      'jira_status_sync' => 'pdate_status_in_fd',
      'status' => {
        'ticket_mapping': {
          '2': 'To Do',
          '3': 'Selected for Development',
          '4': 'Dev in progress',
          '5': 'Done'
        }
      },
      'password' => "cRwn3H9mARzJc7+DVqOwNGyCLIiK/z7I6L1KLkrqOlO1GpKzuXZH2NpY2ZJa\nSySk0Cgxsjim/Gv2ZIpGOcyiJddqBUFYKopOeAsDuFNuAoV6buFm+05+xh2k\n1SiTtkVtFFraR+lO+rgXEk0jdXpLO/2CqOLaK4O7xgcByaPNyFviaCkiigFi\nGlUkrgJ8raI4bRHbc2OCQvlb4Tn4BRGrJvgEV6SRQo79ay+BT7BOk24hjxiN\nWj3BRa3Mo+/k1Tsljphq5pMHWG8HWsD04jVyemsmzB8sKX9cWDKZzdjcEuft\ne38m9Jkpr8EdzHOgCyjvuM9Rcd4jiHkEuASheXR68g==\n",
      'auth_key' => digest_hash("https://freshbugs.atlassian.net#{Time.now.to_f}")
    }
  }
end

def salesforce_configs
  {
    inputs: {
      'app_name': 'salesforce',
      'oauth_token' => digest_hash('salesforce_dummy_oauth_token'),
      'instance_url': 'https://d28000000wycxeao-dev-ed.my.salesforce.com',
      'refresh_token' => digest_hash('salesforce_dummy_refresh_token'),
      'contact_fields': 'Name,Id,MasterRecordId,LastName,FirstName,Email',
      'lead_fields': 'Name,Id,IsDeleted,MasterRecordId',
      'account_fields': 'Name,IsDeleted,MasterRecordId,Type,BillingCity',
      'contact_labels': '',
      'lead_labels': '',
      'account_labels': ''
    }
  }

end

def sugarcrm_configs
  {
    inputs: {
      'domain' => 'https://freshdeskdemo01.demo.sugarcrm.com',
      'username' => 'admin',
      'password' => '839ba8d071c895fa34fee16d75c67634',
      'session_id' => 'g5fl5dikv2otme2hh3o05taee5'
    }
  }
end

def bomgar_configs
  {
    inputs:
    {
      'title' => 'bomgar',
      'bomgar_url' => 'freshdesk.bomgar.com',
      'user_name' => 'admin',
      'password' => 'ZZtB0O1qcHGmOMjz24ykC9dBxh/3S4g+kGu+c8SzcUIP9pEoThq4CNRqy9ZV
        bFQmX7q/+C8YdJWbeh/WTJ6zcRfGfgUgb4E+h4tOq5J41BRyGwA+gCPsn/Ob
        Cu8Zipqfq9imy3W2n1HZXGyR2lRkOwPdCRKVrBM8VegYN89XGX4wbYvssbRL
        sAx5TdOOn4rfFjqGU+esfxLQ40qa+inUfVcrjmwXYyS41hD/yW/EOf4umZ3y
        BOgd195UEsmUhUXXPLVeNSmAb5E5nLnzCHT3El1pDbAq/BLdmAJkjGrRzS6W
        fgOxfYwD6EFroRKOlx6MBDRB0aKtYDC/lm85U0fgPg=='
    }
  }
end

def workflow_max_configs
  {
    inputs: {
      'title' => 'Workflow MAX',
      'api_key' => '14C10292983D48CE86E1AA1FE0F8DDFE',
      'account_key' => 'F6B597FC29604DDE9A77A20BA9A2CE86',
             'workflow_max_note' => 'Freshdesk Ticket # {{ticket.id}}'
    }
  }
end

def quickbooks_configs
  {
    inputs: {
      'title' => 'quickbooks',
      'api_url' => 'https://fresh2027.quickbooks.com/api/2.1/xml-in',
      'api_key' => 'c9b9a1762bf31f12b3eb1ae1fb5bc90f',
             'quickbooks_note' => 'Freshdesk Ticket # {{ticket.id}}'
    }
  }
end

def create_installed_application(application_name, account, configs)
  application = Integrations::Application.find_by(name: application_name)
  installed_application = FactoryBot.build(:installed_application, 'application_id' => application.id, 'account_id' => account.id, 'configs' => configs)
  installed_application.save(validate: false)
  installed_application
end
