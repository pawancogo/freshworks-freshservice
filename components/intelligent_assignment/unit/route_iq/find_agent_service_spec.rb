# frozen_string_literal: true
require "#{ROOT}/components/intelligent_assignment/lib/intelligent_assignment/route_iq/find_agent_service"

RSpec.describe IntelligentAssignment::RouteIq::FindAgentService, type: :unit do
  let(:payload) { { module_type: 'ticket', entity_ids: [1, 2, 3] } }
  let(:path) { 'suggest-agents' }

  let(:mock_gateway_instance) { instance_double('RouteIq::Gateway::Service') }
  let(:mock_gateway_class) { class_double('RouteIq::Gateway::Service') }

  before do
    stub_const('IntelligentAssignment::RouteIq::Constants', Module.new)

    stub_const('IntelligentAssignment::RouteIq::Constants::BASE_CHANNEL_URL', 'https://example.com/%{path}')
  end

  subject do
    described_class.new(
      payload: payload,
      path: path,
      gate_way_service: mock_gateway_class
    )
  end

  describe '#initialize' do
    it 'sets payload, path, and gateway service' do
      expect(subject.payload).to eq(payload)
      expect(subject.path).to eq(path)
      expect(subject.gate_way_service).to eq(mock_gateway_class)
    end

    it 'sets options with default empty hash' do
      expect(subject.options).to eq({})
    end

    it 'sets options when provided' do
      service_with_options = described_class.new(
        payload: payload,
        path: path,
        gate_way_service: mock_gateway_class,
        options: { timeout: 30 }
      )
      expect(service_with_options.options).to eq({ timeout: 30 })
    end
  end

  describe '#end_point' do
    let(:preview) { 'suggest-agents' }

    it 'uses find_agent_preview path' do
      expect(subject.end_point).to eq('https://example.com/suggest-agents')
    end

  end

  describe '#call' do
    before do
      allow(mock_gateway_class).to receive(:new)
                                     .with(endpoint: subject.end_point, method: :post, payload: payload, options: {})
                                     .and_return(mock_gateway_instance)

      allow(mock_gateway_instance).to receive(:perform).and_return({ success: true })
    end

    it 'calls gateway service with correct params and returns result' do
      expect(mock_gateway_class).to receive(:new).with(
        endpoint: subject.end_point,
        method: :post,
        payload: payload,
        options: {}
      )

      expect(mock_gateway_instance).to receive(:perform)

      result = subject.call
      expect(result).to eq({ success: true })
    end
  end
end
