# frozen_string_literal: true
require 'spec_helper'

RSpec.describe FreddyInsights::Handlers::UserRoleChangeHandler, type: :unit do
  let(:handler) { described_class.new }
  let(:user_id) { 1 }
  let(:role_changes) { { add: [], remove: [] } }
  let(:args) { { user_id: user_id, role_changes: role_changes } }
  let(:service) { instance_double(FreddyInsights::Services::UserRoleChangeService) }
  let(:logger) { double('Logger', error: nil, tagged: nil, debug: nil) }

  before do
    allow(Rails).to receive(:logger).and_return(logger)
  end

  describe '#perform' do
    context 'when validating input' do
      it 'validates required user_id' do
        args.delete(:user_id)
        expect(logger).to receive(:error).with('[Freddy Insights] Error in UserRoleChangeHandler: Couldn\'t find User without an ID')
        handler.perform(args)
      end
    end

    context 'when processing role changes' do
      it 'creates and calls the service with user_id and role_changes' do
        service = instance_double(FreddyInsights::Services::UserRoleChangeService)
        allow(FreddyInsights::Services::UserRoleChangeService).to receive(:new).with(any_args).and_return(service)
        expect(service).to receive(:process)
        handler.perform(args)
      end
    end

    context 'when handling errors' do
      it 'logs error when service raises an exception' do
        service = instance_double(FreddyInsights::Services::UserRoleChangeService)
        allow(FreddyInsights::Services::UserRoleChangeService).to receive(:new).with(any_args).and_return(service)
        allow(service).to receive(:process).and_raise(StandardError.new('Test error'))
        expect(Rails.logger).to receive(:error).with('[Freddy Insights] Error in UserRoleChangeHandler: Test error')
        handler.perform(args)
      end
    end
  end
end
