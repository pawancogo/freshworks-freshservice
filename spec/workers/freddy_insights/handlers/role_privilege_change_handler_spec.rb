# frozen_string_literal: true
require 'spec_helper'

RSpec.describe FreddyInsights::Handlers::RolePrivilegeChangeHandler, type: :unit do
  let(:handler) { described_class.new }
  let(:user_ids) { [1, 2, 3] }
  let(:args) { { user_ids: user_ids } }
  let(:service) { instance_double(FreddyInsights::Services::RolePrivilegeChangeService) }

  before do
    allow(Rails).to receive(:logger).and_return(double('Logger', info: nil, tagged: nil, debug: nil, error: nil))
    allow(FreddyInsights::Services::RolePrivilegeChangeService).to receive(:new).with(user_ids).and_return(service)
    allow(service).to receive(:process)
  end

  describe '#perform' do
    context 'when processing privilege changes' do
      it 'creates and calls the service with user_ids' do
        expect(service).to receive(:process)
        handler.perform(args)
      end
    end

    context 'when handling errors' do
      it 'logs error when service raises an exception' do
        allow(service).to receive(:process).and_raise(StandardError.new('Test error'))
        expect(Rails.logger).to receive(:error).with('[Freddy Insights] Error in RolePrivilegeChangeHandler: Test error')
        handler.perform(args)
      end
    end
  end
end
