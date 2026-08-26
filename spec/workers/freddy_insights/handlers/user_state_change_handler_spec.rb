# frozen_string_literal: true
require 'spec_helper'

RSpec.describe FreddyInsights::Handlers::UserStateChangeHandler, type: :unit do
  let(:handler) { described_class.new }
  let(:user_id) { 1 }
  let(:agent_change) { [false, true] }
  let(:params) { {} }
  let(:args) { { user_id: user_id, agent_change: agent_change, params: params } }
  let(:service) { instance_double(FreddyInsights::Services::UserStateChangeService) }

  before do
    allow(Rails).to receive(:logger).and_return(double('Logger', info: nil, tagged: nil, debug: nil, error: nil))
    allow(FreddyInsights::Services::UserStateChangeService).to receive(:new).with(
      user_id: user_id,
      agent_change: agent_change,
      params: params
    ).and_return(service)
    allow(service).to receive(:process)
  end

  describe '#perform' do
    context 'when processing state changes' do
      it 'creates and calls the service with correct parameters' do
        expect(service).to receive(:process)
        handler.perform(args)
      end
    end

    context 'when handling errors' do
      it 'logs error when service raises an exception' do
        allow(service).to receive(:process).and_raise(StandardError.new('Test error'))
        expect(Rails.logger).to receive(:error).with('Error in UserStateChangeHandler: Test error')
        handler.perform(args)
      end
    end
  end
end
