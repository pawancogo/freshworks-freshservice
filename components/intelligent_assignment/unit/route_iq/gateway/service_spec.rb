# frozen_string_literal: true
require "#{ROOT}/components/intelligent_assignment/lib/intelligent_assignment/route_iq/gateway/service.rb"

RSpec.describe IntelligentAssignment::RouteIq::Gateway::Service, type: :unit do
  let(:mock_account) { instance_double('Account', id: 1, full_domain: 'test.freshservice.com') }
  let(:mock_user) { instance_double('User', id: 123) }

  let(:mock_service_helpers_class) do
    Class.new do
      def initialize(*args); end
      def make_request; { success: true }; end
    end
  end

  let(:mock_config) do
    instance_double('Config',
                    app_name: 'freshservice',
                    service_helpers: mock_service_helpers_class,
                    route_iq_config: { endpoint: 'route-iq.freshservice.com' },
                    token_expiry_time: 3600,
                    current_account: mock_account,
                    current_user: mock_user,
                    log_error: nil,
                    product: 'test.freshservice.com'
    )
  end

  let(:endpoint) { 'find-agent' }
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

  before(:each) do
    stub_const('JWT', Module.new)
    stub_const('IntelligentAssignment::Logger', class_double('IntelligentAssignment::Logger'))
    stub_const('IntelligentAssignment::Privileges', class_double('IntelligentAssignment::Privileges'))
    stub_const('Workspace', class_double('Workspace'))
    stub_const('IntelligentAssignment::RouteIq::Gateway::Service::PRIVATE_KEY', 'fake_private_key')

    allow(mock_user).to receive(:privilege?).with(:admin_tasks).and_return(true)
    allow(JWT).to receive(:encode).and_return('stubbed.token.value')
    allow(IntelligentAssignment::Privileges).to receive(:for).and_return('test_privileges')
    allow(IntelligentAssignment::Logger).to receive(:log_error)

    # Mock with_indifferent_access for hashes
    allow_any_instance_of(Hash).to receive(:with_indifferent_access) { |hash| hash }
    allow_any_instance_of(NilClass).to receive(:with_indifferent_access).and_return({})
  end

  describe '#perform' do
    context 'when the request is successful' do
      it 'makes the request with correct parameters' do
        expect_any_instance_of(mock_service_helpers_class)
          .to receive(:make_request)
                .and_return({ success: true })

        result = subject.perform
        expect(result).to eq({ success: true })
      end
    end

    context 'when the request fails' do
      before do
        allow_any_instance_of(mock_service_helpers_class)
          .to receive(:make_request)
                .and_raise(StandardError.new('API Error'))
      end

      it 'logs the error and re-raises it' do
        expect(IntelligentAssignment::Logger).to receive(:log_error).with(
          exception: kind_of(StandardError),
          current_account_id: mock_account.id
        )

        expect { subject.perform }.to raise_error(StandardError)
      end
    end
  end

  describe '#url' do
    it 'constructs the full URL correctly' do
      expect(subject.send(:url)).to eq('route-iq.freshservice.com/find-agent')
    end
  end

  describe '#build_headers' do
    it 'includes authorization with stubbed JWT token' do
      headers = subject.send(:build_headers)
      expect(headers['authorization']).to eq('Bearer stubbed.token.value')
    end
  end

  describe '#build_iam_jwt' do
    it 'returns the stubbed JWT token' do
      token = subject.send(:build_iam_jwt)
      expect(token).to eq('stubbed.token.value')
    end
  end

  describe 'helper methods' do
    let(:mock_config_with_nils) do
      instance_double('Config',
                      app_name: 'freshservice',
                      service_helpers: mock_service_helpers_class,
                      route_iq_config: { endpoint: 'route-iq.freshservice.com' },
                      token_expiry_time: 3600,
                      current_account: nil,
                      current_user: nil
      )
    end

    context 'when options provide fallback values' do
      let(:subject_with_options) do
        described_class.new(
          endpoint: endpoint,
          method: method,
          payload: payload,
          gateway_config: mock_config_with_nils,
          options: {
            account_id: 999,
            account_domain: 'fallback.freshservice.com',
            user_id: 888,
            user_privileges: 'fallback_privileges'
          }
        )
      end

      it 'uses fallback values and integrates with all methods' do
        # Test fallback methods directly
        expect(subject_with_options.send(:current_account_id)).to eq(999)
        expect(subject_with_options.send(:current_account_domain)).to eq('fallback.freshservice.com')
        expect(subject_with_options.send(:current_user_id)).to eq(888)
        expect(subject_with_options.send(:current_user_privileges)).to eq('fallback_privileges')

        # Test integration in build_headers
        headers = subject_with_options.send(:build_headers)
        expect(headers['X-FW-ORIGINAL-DOMAIN']).to eq('fallback.freshservice.com')

        # Test integration in build_iam_jwt
        allow(JWT).to receive(:encode) do |payload, *_args|
          expect(payload[:account_domain]).to eq('fallback.freshservice.com')
          expect(payload[:account_id]).to eq('999')
          expect(payload[:user_id]).to eq('888')
          expect(payload[:privileges]).to eq('fallback_privileges')
          'fallback_jwt_token'
        end

        token = subject_with_options.send(:build_iam_jwt)
        expect(token).to eq('fallback_jwt_token')
      end
    end
  end
end
