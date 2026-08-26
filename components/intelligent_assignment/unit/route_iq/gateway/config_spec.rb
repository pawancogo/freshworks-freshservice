# frozen_string_literal: true

require "#{ROOT}/components/intelligent_assignment/lib/intelligent_assignment/route_iq/gateway/config.rb"

RSpec.describe IntelligentAssignment::RouteIq::Gateway::Config, type: :unit do
  let(:service_helpers) { class_double('ServiceHelpers::ServiceClient') }
  let(:app_name) { 'test_app' }
  let(:route_iq_config) { {endpoint: 'http://localhost:8080'} }
  let(:token_expiry_time) { 120 }
  let(:account) { double('Account', id: 123) }
  let(:user) { double('User', id: 456) }

  before do
    stub_const('ServiceHelpers::ServiceClient', service_helpers)
    stub_const('AppConfig', { 'app_name' => app_name })
    stub_const('ROUTE_IQ_CONFIG', route_iq_config)
    stub_const('AuthHelper', Class.new)
    stub_const('Account', account)
    stub_const('User', user)
    stub_const('IntelligentAssignment::Logger', Class.new)

    allow(AuthHelper).to receive(:token_expiry_time).and_return(token_expiry_time)
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(user)
  end

  subject(:config) { described_class.new }

  describe '#initialize' do
    it 'sets all the expected attributes' do
      expect(config.service_helpers).to eq(service_helpers)
      expect(config.app_name).to eq(app_name)
      expect(config.route_iq_config).to eq(route_iq_config)
      expect(config.token_expiry_time).to eq(token_expiry_time)
      expect(config.current_account).to eq(account)
      expect(config.current_user.id).to eq(user.id)
    end
  end
end
