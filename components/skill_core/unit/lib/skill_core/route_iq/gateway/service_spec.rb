# frozen_string_literal: true
require "#{ROOT}/components/skill_core/lib/skill_core/route_iq/gateway/service"

RSpec.describe SkillCore::RouteIq::Gateway::Service, type: :unit do
  let(:mock_account) { instance_double('Account', id: 1, full_domain: 'test.example.com') }
  let(:mock_user) { instance_double('User', id: 123) }

  let(:mock_service_helpers_class) do
    Class.new do
      def initialize(*); end

      def make_request
        OpenStruct.new(body: '{"success": true}')
      end
    end
  end

  let(:mock_config) do
    instance_double('SkillCore::RouteIq::Gateway::Config',
                    app_name: 'freshservice',
                    service_helpers: mock_service_helpers_class,
                    route_iq_config: { endpoint: 'https://route-iq.test' },
                    token_expiry_time: 3600,
                    current_account: mock_account,
                    current_user: mock_user
    )
  end

  let(:endpoint) { 'agent-skills/find-agent' }
  let(:method) { :post }
  let(:payload) { { data: 'test' } }

  subject do
    described_class.new(
      endpoint: endpoint,
      method: method,
      payload: payload,
      gateway_config: mock_config
    )
  end

  before do
    # Mock Rails with all necessary methods
    rails_logger = double('Logger')
    allow(rails_logger).to receive(:info)
    rails_env = double('Rails::Env')
    allow(rails_env).to receive(:test?).and_return(true)
    allow(rails_env).to receive(:development?).and_return(false)
    allow(rails_env).to receive(:production?).and_return(false)
    stub_const('Rails', Class.new do
      def self.logger; end
      def self.env; end
    end)
    allow(Rails).to receive(:logger).and_return(rails_logger)
    allow(Rails).to receive(:env).and_return(rails_env)
    privileges_double = class_double('SkillCore::Privileges')
    allow(privileges_double).to receive(:for).with(anything).and_return('0')
    stub_const('SkillCore::Privileges', privileges_double)
    # Mock JWT
    stub_const('JWT', Module.new)
    allow(JWT).to receive(:encode).and_return('stubbed.token.value')

    # Mock RestClient classes
    stub_const('RestClient::ExceptionWithResponse', Class.new(StandardError) do
      attr_reader :response
      def initialize(response)
        @response = response
        super()
      end
    end)

    stub_const('RestClient::Exception', Class.new(StandardError) do
      attr_reader :response
      def initialize(message = nil)
        @response = OpenStruct.new(body: 'internal error')
        super(message)
      end
    end)

    # Mock Gateway::Response
    gateway_response_class = Class.new do
      attr_reader :status, :body, :error

      def initialize(status:, body:, error: nil)
        @status = status
        @body = body
        @error = error
      end
    end

    stub_const('SkillCore::RouteIq::Gateway::Response', gateway_response_class)

    # Mock SocketError
    stub_const('SocketError', Class.new(StandardError))

    # Mock Workspace.current to prevent automatic workspace_id setting
    workspace_double = double('Workspace')
    allow(workspace_double).to receive(:display_id).and_return(2)
    stub_const('Workspace', Class.new do
      def self.current
        nil # Return nil to prevent automatic workspace_id setting
      end
    end)

    # Mock the privilege checks that SkillCore::Privileges.for actually makes
    # Handle both cases: with and without workspace_id
    allow(mock_user).to receive(:privilege?).with(:view_agents, nil, options: {}).and_return(true)
    allow(mock_user).to receive(:privilege?).with(:manage_agent_skills, nil, options: {}).and_return(true)
    allow(mock_user).to receive(:privilege?).with(:view_agents, nil, options: { workspace_id: 2 }).and_return(true)
    allow(mock_user).to receive(:privilege?).with(:manage_agent_skills, nil, options: { workspace_id: 2 }).and_return(true)
    stub_const('SkillCore::Constants::BASE_CHANNEL_URL', '%{path}')
    stub_const('SkillCore::RouteIq::Gateway::Service::PRIVATE_KEY', OpenSSL::PKey::RSA.new(2048))
  end

  describe '#perform' do
    context 'when the request is successful' do
      it 'returns a Gateway::Response with status 200' do
        result = subject.perform
        expect(result).to be_a(SkillCore::RouteIq::Gateway::Response)
        expect(result.status).to eq(200)
        expect(result.body).to be_an(OpenStruct)
        expect(result.body.body).to eq('{"success": true}')
        expect(result.error).to be_nil
      end
    end

    context 'when RestClient::ExceptionWithResponse occurs' do
      let(:error_response) { instance_double('RestClient::Response', code: 404, body: 'not found') }

      before do
        allow_any_instance_of(mock_service_helpers_class)
          .to receive(:make_request)
                .and_raise(RestClient::ExceptionWithResponse.new(error_response))
      end

      it 'returns Gateway::Response with error status and body' do
        result = subject.perform
        expect(result.status).to eq(404)
        expect(result.body).to eq('not found')
        expect(result.error).to be_a(RestClient::ExceptionWithResponse)
      end
    end

    context 'when RestClient::Exception or SocketError occurs' do
      before do
        exception = RestClient::Exception.new('Generic error')
        allow_any_instance_of(mock_service_helpers_class)
          .to receive(:make_request)
                .and_raise(exception)
      end

      it 'returns Gateway::Response with status 500' do
        result = subject.perform
        expect(result.status).to eq(500)
        expect(result.body).to eq('internal error')
        expect(result.error).to be_a(RestClient::Exception)
      end
    end
  end

  describe '#url' do
    it 'constructs full URL with BASE_CHANNEL_URL' do
      expect(subject.send(:url)).to eq('https://route-iq.test/agent-skills/find-agent')
    end
  end

  describe '#build_headers' do
    it 'returns headers with JWT authorization' do
      headers = subject.send(:build_headers)
      expect(headers['authorization']).to eq('Bearer stubbed.token.value')
      expect(headers['Content-Type']).to eq('application/json')
      expect(headers['X-FW-ORIGINAL-DOMAIN']).to eq('test.example.com')
    end
  end

  describe '#build_iam_jwt' do
    it 'builds a JWT token with required payload' do
      token = subject.send(:build_iam_jwt)
      expect(token).to eq('stubbed.token.value')
    end
  end
end
