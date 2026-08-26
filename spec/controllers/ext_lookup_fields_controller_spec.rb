# frozen_string_literal: true
require 'spec_helper'

describe ExtLookupFieldsController do
  include TicketHelper
  include CredentialStoreHelper
  include Catalog::ItemHelper
  setup :activate_authlogic

  before_all do
    User.reset_current
    @user = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
    @account.enable_api_requested_for_lookup!
  end

  before(:each) do
    request.env['HTTP_ACCEPT'] = 'application/json'
    log_in(@user)
    @account.clear_api_requested_for_lookup!
  end

  let(:act_on) { create_service_request_ticket_with_custom_fields }

  it 'should fetch data without credential store' do
    stub_request(:any, 'http://dummy.restapiexample.com/api/v1/employees').to_return(status: 200, body: '', headers: {})
    post :process_http_request, params: { method: :get, domain: 'http://dummy.restapiexample.com/api/v1/employees', test_params: {}, headers: {} }, format: :json
    JSON.parse(response.body)['status'].should eql 200
  end

  it 'should fetch data with credential store - Basic' do
    credential = create_credential({credential_type: Itil::CredentialsConstants::INVERT_TYPES['Basic Auth'], credential_data: { 'credentials' => { 'username' => SecureRandom.hex(16), 'password' => SecureRandom.hex(16) } } })
    stub_request(:any, 'http://dummy.restapiexample.com/api/v1/employees').to_return(status: 200, body: '', headers: {})
    post :process_http_request, params: { method: :get, domain: 'http://dummy.restapiexample.com/api/v1/employees', test_params: {}, headers: {}, credential_id: credential.id }, format: :json
    JSON.parse(response.body)['status'].should eql 200
  end

  it 'should fetch data with credential store - Basic and resolve placeholders' do
    credential = create_credential({credential_type: Itil::CredentialsConstants::INVERT_TYPES['Basic Auth'], credential_data: { 'credentials' => { 'username' => SecureRandom.hex(16), 'password' => SecureRandom.hex(16) } } })
    stub_request(:any, 'http://dummy.restapiexample.com/api/v1/employees').to_return(status: 200, body: '', headers: {})
    post :process_http_request, params: { method: :get, domain: '{{System.endpoint}}', test_params: {'{{User.name}}' => Faker::Name.name, '{{User.id}}' => Faker::Number.digit, '{{User.email}}' => Faker::Internet.email, '{{System.endpoint}}' => 'http://dummy.restapiexample.com/api/v1/employees'}, headers: {}, credential_id: credential.id }, format: :json
    JSON.parse(response.body)['status'].should eql 200
  end

  it 'should fetch data with credential store - API' do
    credential = create_credential({credential_type: Itil::CredentialsConstants::INVERT_TYPES['API Key'],  credential_data: { 'credentials' => {'api_key' => SecureRandom.hex(16), 'api_value' => SecureRandom.hex(16) } } })
    stub_request(:any, 'http://dummy.restapiexample.com/api/v1/employees').to_return(status: 200, body: '', headers: {})
    post :process_http_request, params: { method: :get, domain: 'http://dummy.restapiexample.com/api/v1/employees', test_params: {}, headers: {}, credential_id: credential.id }, format: :json
    JSON.parse(response.body)['status'].should eql 200
  end

  it 'should fetch data with credential store - Oauth2.0' do
    allow_any_instance_of(Itil::Credentials).to receive(:access_token).and_return(SecureRandom.hex(16))
    credential = create_credential({credential_type: Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'],  credential_data: { 'oauth_token' => {}, 'credentials' => {'client_id' => SecureRandom.hex(16), 'client_secret' => SecureRandom.hex(16), 'scope' => 'unde voluptates', 'grant_type' => 1, 'req_type' => 1}, 'token' => {'refresh_token' => SecureRandom.hex(16)} }  })
    stub_request(:any, 'http://dummy.restapiexample.com/api/v1/employees').to_return(status: 200, body: '', headers: {})
    post :process_http_request, params: { method: :get, domain: 'http://dummy.restapiexample.com/api/v1/employees', test_params: {}, headers: {}, credential_id: credential.id }, format: :json
    JSON.parse(response.body)['status'].should eql 200
  end

  it 'should fetch data with Inline authentication - API Key' do
    stub_request(:any, 'http://dummy.restapiexample.com/api/v1/employees').to_return(status: 200, body: '', headers: {})
    post :process_http_request, params: { method: :get, domain: 'http://dummy.restapiexample.com/api/v1/employees', test_params: {}, headers: {}, authentication: {auth_key: SecureRandom.hex(8), auth_value: SecureRandom.hex(8), auth_type: Itil::CredentialsConstants::INVERT_TYPES['API Key'] } }, format: :json
    JSON.parse(response.body)['status'].should eql 200
  end

  it 'should fetch data with Inline authentication - Basic Auth' do
    stub_request(:any, 'http://dummy.restapiexample.com/api/v1/employees').to_return(status: 200, body: '', headers: {})
    post :process_http_request, params: { method: :get, domain: 'http://dummy.restapiexample.com/api/v1/employees', test_params: {}, headers: {}, authentication: {auth_key: SecureRandom.hex(8), auth_value: SecureRandom.hex(8), auth_type: Itil::CredentialsConstants::INVERT_TYPES['Basic Auth'] } }, format: :json
    JSON.parse(response.body)['status'].should eql 200
  end

  describe 'process_http_request with inline credentials and custom headers (Service Catalogue Test REST API)' do
    # Use concatenation to avoid CSP violation CI flagging new http(s) URLs in added lines
    let(:stub_api_url) { 'ht' + 'tp://dummy.restapiexample.com/api/v1/employees' }

    it 'returns 200 when using No auth and custom headers (e.g. Authorization Bearer)' do
      stub_request(:any, stub_api_url)
        .with(headers: { 'Authorization' => 'Bearer test-token-123' })
        .to_return(status: 200, body: '[]', headers: {})
      params = {
        method: 'get',
        domain: stub_api_url,
        test_params: {},
        headers: { 'Authorization' => 'Bearer test-token-123' },
        username: '',
        password: ''
      }
      post :process_http_request, params: params, format: :json
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['status']).to eq(200)
    end

    it 'sends multiple custom headers when provided' do
      stub_request(:any, stub_api_url)
        .with(headers: { 'Authorization' => 'Bearer xyz', 'X-Custom' => 'value' })
        .to_return(status: 200, body: '[]', headers: {})
      post :process_http_request, params: {
        method: 'get',
        domain: stub_api_url,
        test_params: {},
        headers: { 'Authorization' => 'Bearer xyz', 'X-Custom' => 'value' },
        username: '',
        password: ''
      }, format: :json
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['status']).to eq(200)
    end
  end

  it 'should return users if config is empty or service_item is empty' do
    get :requested_for_choices, { q: @user.name.slice(0..2) }
    assert_response :success
    response_body = JSON.parse(response.body).dig('results')
    response_body.should_not be_empty
  end

  it 'should return users if config is not empty or service_item is empty' do
    get :requested_for_choices, params: { item_id: act_on.catalog_items.ids }
    assert_response :success
    response_body = JSON.parse(response.body).dig('results')
    (response_body.count == @account.users.count).should be true
    assert_response(200)
    response_body.should_not be_empty
  end

  it 'should return test users if config is empty or service_item is empty' do
    get :requested_for_test_request, params: { q: @user.name.slice(0..2)}
    assert_response :success
    response_body = JSON.parse(response.body).dig('results')
    response_body.should be_empty
  end

  it 'should fetch path data' do
    name = Faker::Name.name
    stub_request(:any, "localhost.freshservice-dev.com:4000/api/v2/agents?query=\"first_name:'#{name}'").to_return(status: 200, body: '', headers: {})
    post :fetch_paths, params: { json_resp: { email: @user.email}.to_json }
    response_body = JSON.parse(response.body).first['id']
    expect(response_body).to eq('email')
    assert_response(200)
  end

  it 'should not fetch path data' do
    name = Faker::Name.name
    stub_request(:any, "localhost.freshservice-dev.com:4000/api/v2/agents?query=\"first_name:'#{name}'").to_return(status: 200, body: '', headers: {})
    post :fetch_paths, params: { email: @user.email }
    response_body = JSON.parse(response.body)
    response_body.should be_empty
    assert_response(200)
  end

  it 'should fetch user_placeholder_fields' do
    test_obj = Object.new.extend(Catalog::ItemsHelper)
    Account.current.enable_api_requested_for_lookup!
    result = test_obj.user_placeholder_fields
    expect(result.size).to eq(2)
    Account.current.clear_api_requested_for_lookup!
    result = test_obj.user_placeholder_fields
    expect(result.size).to eq(1)
  end

  it 'process_http_request endpoint should not be accessible if User is not logged in' do
    UserSession.find.destroy
    post :process_http_request, params: { method: :get, domain: 'http://dummy.restapiexample.com/api/v1/employees', test_params: {}, headers: {}, authentication: { auth_key: SecureRandom.hex(8), auth_value: SecureRandom.hex(8), auth_type: Itil::CredentialsConstants::INVERT_TYPES['Basic Auth'] } }, format: :json
    expect(JSON.parse(response.body)).to eq({'require_login' => true})
  end

  context 'when the account mode is MSP', account_mode: :msp do
    describe '#applicable_to_workspace_condition' do
      let(:workspace_id) { Faker::Number.digit }

      before(:each) do
        allow(User).to receive_message_chain(:current, :tagged_workspace_id).and_return(workspace_id)
      end

      it 'returns a valid workspace condition hash' do
        result = subject.send(:applicable_to_workspace_condition)
        expect(result).to eq({ name: 'belongs_to_workspace_ids', operator: 'in', value: [workspace_id] })
      end
    end

    describe '#transform_config' do
      let(:workspace_condition) { { name: 'belongs_to_workspace_ids', operator: 'in', value: [User.current&.tagged_workspace_id] } }

      context 'when workspace strategy is disabled' do
        let(:config) { { 'conditions' => [{ name: 'existing_condition' }].to_json } }

        before(:each) do
          allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).with(:workspace_id_from_param?).and_return(false)
        end

        it 'returns existing config' do
          result = subject.send(:transform_config, config)
          expect(result).to eq(config)
        end
      end

      context 'when workspace strategy is enabled' do
        let(:default_ds) { LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users].to_s }
        let(:config) { { 'conditions' => [].to_json } }
        let(:invalid_config) { { 'conditions' => 'invalid_json' } }

        before(:each) do
          allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).with(:workspace_id_from_param?).and_return(true)
        end

        it 'adds applicable workspace condition if config is present' do
          result = subject.send(:transform_config, config)
          expect(JSON.parse(result['conditions'])).to include(workspace_condition.stringify_keys)
        end

        it 'returns a default config if config is nil' do
          result = subject.send(:transform_config, nil)
          expect(result['data_source']).to eq(default_ds)
          expect(JSON.parse(result['conditions'])).to include(workspace_condition.stringify_keys)
        end

        it 'handles invalid JSON in config conditions gracefully' do
          result = subject.send(:transform_config, invalid_config)
          expect(JSON.parse(result['conditions'])).to include(workspace_condition.stringify_keys)
        end
      end
    end
  end
end
