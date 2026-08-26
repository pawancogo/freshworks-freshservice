# frozen_string_literal: true

require "#{ROOT}/components/intelligent_assignment/lib/intelligent_assignment/route_iq/account_service"

RSpec.describe IntelligentAssignment::RouteIq::AccountService, type: :unit do
  let(:mock_gateway_service) { class_double('IntelligentAssignment::RouteIq::Gateway::Service') }
  let(:mock_gateway_instance) { instance_double('IntelligentAssignment::RouteIq::Gateway::Service') }
  let(:mock_account_instance) { instance_double('Account', id: 123) }
  let(:mock_account_class) { class_double('Account') }
  let(:test_payload) { { product_id: 'test', account_id: 123, domain_name: 'test.freshservice.com' } }

  before do
    stub_const('Account', mock_account_class)
    stub_const('IntelligentAssignment::RouteIq::Gateway::Service', mock_gateway_service)
    stub_const('IntelligentAssignment::RouteIq::Constants::BASE_CHANNEL_URL', 'api/_/route-iq/channel/%{path}')
    stub_const('IntelligentAssignment::RouteIq::Constants::PATHS', {
      account: {
        create: 'accounts',
        get: 'accounts/%{account_id}',
        update: 'accounts/%{account_id}',
        delete: 'accounts/%{account_id}'
      }
    })

    allow(mock_account_class).to receive(:current).and_return(mock_account_instance)
    allow(mock_gateway_service).to receive(:new).and_return(mock_gateway_instance)
    allow(mock_gateway_instance).to receive(:perform).and_return(true)

    # Mock with_indifferent_access for hashes
    allow_any_instance_of(Hash).to receive(:with_indifferent_access) { |hash| hash }
    allow_any_instance_of(NilClass).to receive(:with_indifferent_access).and_return({})
  end

  describe '#initialize' do
    it 'should initialize with provided operation' do
      service = described_class.new(operation: 'create')
      expect(service.operation).to eq('create')
    end

    it 'should initialize with provided payload' do
      service = described_class.new(operation: 'update', payload: test_payload)
      expect(service.payload).to eq(test_payload)
    end

    it 'should initialize with empty payload by default' do
      service = described_class.new(operation: 'get')
      expect(service.payload).to eq({})
    end

    it 'should initialize with provided options' do
      options = { user_id: 789, account_id: 456 }
      service = described_class.new(operation: 'create', options: options)
      expect(service.options).to eq(options.with_indifferent_access)
    end

    it 'should initialize with empty options by default' do
      service = described_class.new(operation: 'create')
      expect(service.options).to eq({})
    end

    it 'should handle nil options' do
      service = described_class.new(operation: 'create', options: nil)
      expect(service.options).to eq({})
    end
  end

  describe '#call' do
    it 'should call gateway service with correct endpoint, method, payload and options for create operation' do
      service = described_class.new(operation: 'create', payload: test_payload, options: { user_id: 456 }, gate_way_service: mock_gateway_service)

      expect(mock_gateway_service).to receive(:new).with(
        endpoint: 'api/_/route-iq/channel/accounts',
        method: :POST,
        payload: test_payload,
        options: { user_id: 456 }
      ).and_return(mock_gateway_instance)

      expect(mock_gateway_instance).to receive(:perform)

      service.call
    end

    it 'should call gateway service with correct endpoint, method, payload and options for update operation' do
      service = described_class.new(operation: 'update', payload: test_payload, options: { user_id: 456 }, gate_way_service: mock_gateway_service)

      expect(mock_gateway_service).to receive(:new).with(
        endpoint: 'api/_/route-iq/channel/accounts/123',
        method: :PUT,
        payload: test_payload,
        options: { user_id: 456 }
      ).and_return(mock_gateway_instance)

      expect(mock_gateway_instance).to receive(:perform)

      service.call
    end

    it 'should call gateway service with correct endpoint, method, empty payload and options for delete operation' do
      service = described_class.new(operation: 'delete', options: { user_id: 456 }, gate_way_service: mock_gateway_service)

      expect(mock_gateway_service).to receive(:new).with(
        endpoint: 'api/_/route-iq/channel/accounts/123',
        method: :DELETE,
        payload: {},
        options: { user_id: 456 }
      ).and_return(mock_gateway_instance)

      expect(mock_gateway_instance).to receive(:perform)

      service.call
    end

    it 'should call gateway service with correct endpoint, method, empty payload and options for get operation' do
      service = described_class.new(operation: 'get', options: { user_id: 456 }, gate_way_service: mock_gateway_service)

      expect(mock_gateway_service).to receive(:new).with(
        endpoint: 'api/_/route-iq/channel/accounts/123',
        method: :GET,
        payload: {},
        options: { user_id: 456 }
      ).and_return(mock_gateway_instance)

      expect(mock_gateway_instance).to receive(:perform)

      service.call
    end

    it 'should use account_id from options when Account.current is nil' do
      allow(mock_account_class).to receive(:current).and_return(nil)
      service = described_class.new(operation: 'get', options: { account_id: 999 }, gate_way_service: mock_gateway_service)

      expect(mock_gateway_service).to receive(:new).with(
        endpoint: 'api/_/route-iq/channel/accounts/999',
        method: :GET,
        payload: {},
        options: { account_id: 999 }
      ).and_return(mock_gateway_instance)

      expect(mock_gateway_instance).to receive(:perform)

      service.call
    end
  end

  describe '#http_method' do
    it 'returns POST for create operation' do
      service = described_class.new(operation: 'create')
      expect(service.send(:http_method)).to eq(:POST)
    end

    it 'returns DELETE for delete operation' do
      service = described_class.new(operation: 'delete')
      expect(service.send(:http_method)).to eq(:DELETE)
    end

    it 'returns PUT for update operation' do
      service = described_class.new(operation: 'update')
      expect(service.send(:http_method)).to eq(:PUT)
    end

    it 'returns GET for get operation' do
      service = described_class.new(operation: 'get')
      expect(service.send(:http_method)).to eq(:GET)
    end

    it 'returns nil for unknown operation' do
      service = described_class.new(operation: 'unknown')
      expect(service.send(:http_method)).to be_nil
    end
  end

  describe '#account_id' do
    it 'returns Account.current.id when available' do
      service = described_class.new(operation: 'get')
      expect(service.send(:account_id)).to eq(123)
    end

    it 'returns options[:account_id] when Account.current is nil' do
      allow(mock_account_class).to receive(:current).and_return(nil)
      service = described_class.new(operation: 'get', options: { account_id: 999 })
      expect(service.send(:account_id)).to eq(999)
    end

    it 'returns nil when both Account.current and options[:account_id] are nil' do
      allow(mock_account_class).to receive(:current).and_return(nil)
      service = described_class.new(operation: 'get', options: {})
      expect(service.send(:account_id)).to be_nil
    end
  end
end
