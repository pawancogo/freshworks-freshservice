# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntelligentAssignment::RouteIq::FindAgentService, type: :integration do
  let(:payload) { { module_type: 'ticket', entity_ids: [1, 2, 3] } }
  let(:path) { 'suggest-agents' }
  let(:gateway_service) { IntelligentAssignment::RouteIq::Gateway::Service }

  describe '#initialize' do
    it 'sets payload, path, and gateway service' do
      service = described_class.new(payload: payload, path: path, gate_way_service: gateway_service)
      expect(service.payload).to eq(payload)
      expect(service.path).to eq(path)
      expect(service.gate_way_service).to eq(gateway_service)
    end

    it 'sets options with default empty hash when not provided' do
      service = described_class.new(payload: payload, path: path, gate_way_service: gateway_service)
      expect(service.options).to eq({})
    end

    it 'sets options when explicitly provided' do
      service = described_class.new(
        payload: payload,
        path: path,
        gate_way_service: gateway_service,
        options: { timeout: 30, retry: true }
      )
      expect(service.options).to eq({ timeout: 30, retry: true })
    end
  end

  describe '#end_point' do
    it 'formats the base URL with the path' do
      service = described_class.new(payload: payload, path: path, gate_way_service: gateway_service)
      expect(service.end_point).to include(path)
    end
  end
end
