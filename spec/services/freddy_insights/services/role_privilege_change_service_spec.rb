# frozen_string_literal: true
require 'spec_helper'

RSpec.describe FreddyInsights::Services::RolePrivilegeChangeService, type: :unit do
  include RolesHelper

  let(:user) { add_test_agent(@account) }
  let(:service) { described_class.new([user.id]) }

  let(:logger) { double('Logger', info: nil, tagged: nil, debug: nil, error: nil) }

  before do
    allow(Rails).to receive(:logger).and_return(logger)
  end

  describe '#initialize' do
    it 'sets up users array' do
      expect(service.instance_variable_get(:@users).ids).to eq([user.id])
    end
  end

  describe '#process' do
    context 'when validating input' do
      it 'handles empty user list' do
        service = described_class.new([])
        expect(FreddyInsights::InsightsSettingsMetrics).not_to receive(:log_insights_permission)
        service.process
      end
    end

    context 'when logging insights permissions' do
      it 'logs permissions for each user' do
        states = {
          has_ai_insights: user.ai_freddy_insights_privilege?,
          has_analytics_manage: user.analytics_manage_tickets_privilege?
        }
        expect(FreddyInsights::InsightsSettingsMetrics).to receive(:log_insights_permission).with(user.id, states)
        service.process
      end

      it 'handles multiple users' do
        user2 = add_test_agent(@account)
        service = described_class.new([user.id, user2.id])
        expect(FreddyInsights::InsightsSettingsMetrics).to receive(:log_insights_permission).twice
        service.process
      end
    end

    context 'when handling errors' do
      it 'handles error in log_insights_permission' do
        error = StandardError.new('Test error')
        user2 = add_test_agent(@account)
        service = described_class.new([user.id, user2.id])
        allow(FreddyInsights::InsightsSettingsMetrics).to receive(:log_insights_permission).and_raise(error)
        expect(logger).to receive(:error).with('[Freddy Insights] Error in RolePrivilegeChangeService: Test error')
        service.process
      end
    end
  end
end
