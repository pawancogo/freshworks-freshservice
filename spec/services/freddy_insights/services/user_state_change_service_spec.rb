# frozen_string_literal: true
require 'spec_helper'

RSpec.describe FreddyInsights::Services::UserStateChangeService, type: :unit do
  include RolesHelper

  let(:user) { double('User', id: 1, ai_freddy_insights_privilege?: true, analytics_manage_tickets_privilege?: true) }
  let(:logger) { double('Logger', error: nil) }
  let(:new_relic) { double('NewRelic::Agent', notice_error: nil) }
  let(:agent_change) { [false, true] } # Changed from requester to agent
  let(:params) { {} }
  let(:service) { described_class.new(user_id: user.id, agent_change: agent_change, params: params) }

  before do
    allow(Rails).to receive(:logger).and_return(logger)
    allow(NewRelic::Agent).to receive(:notice_error).and_return(true)
    allow(User).to receive(:find).with(user.id).and_return(user)
  end

  describe '#initialize' do
    it 'handles nil params' do
      service = described_class.new(user_id: user.id, agent_change: agent_change, params: nil)
      expect(service.instance_variable_get(:@params)).to eq({})
    end

    it 'sets up user, agent_change and params' do
      expect(service.instance_variable_get(:@user)).to eq(user)
      expect(service.instance_variable_get(:@agent_change)).to eq(agent_change)
      expect(service.instance_variable_get(:@params)).to eq(params)
    end
  end

  describe '#process' do
    context 'when validating input' do
      it 'returns early when there are no state changes' do
        service = described_class.new(user_id: user.id, agent_change: nil, params: {})
        expect(FreddyInsights::InsightsSettingsMetrics).not_to receive(:log_insights_permission)
        service.process
      end

      it 'returns early if determine_privilege_states returns nil' do
        service = described_class.new(user_id: user.id, agent_change: [true, true], params: {})
        allow(service).to receive(:any_state_changes?).and_return(true)
        allow(service).to receive(:determine_privilege_states).and_return(nil)
        expect(FreddyInsights::InsightsSettingsMetrics).not_to receive(:log_insights_permission)
        service.process
      end
    end

    context 'when checking state changes' do
      it 'correctly identifies state changes' do
        result = service.send(:any_state_changes?)
        expect(result).to be true
      end

      it 'correctly identifies privileges activation required' do
        result = service.send(:privileges_activation_required?)
        expect(result).to be true
      end

      it 'correctly identifies privileges deactivation required' do
        # Test each deactivation case
        service_requester = described_class.new(user_id: user.id, agent_change: [true, false], params: {})
        expect(service_requester.send(:privileges_deactivation_required?)).to be true
        expect(service_requester.send(:determine_privilege_states)).to eq({
          has_ai_insights: false,
          has_analytics_manage: false
        })

        service_deactivate = described_class.new(user_id: user.id, agent_change: nil, params: { deleted: true })
        expect(service_deactivate.send(:privileges_deactivation_required?)).to be true
        expect(service_deactivate.send(:determine_privilege_states)).to eq({
          has_ai_insights: false,
          has_analytics_manage: false
        })

        service_forgot = described_class.new(user_id: user.id, agent_change: nil, params: { via_forgot: true })
        expect(service_forgot.send(:privileges_deactivation_required?)).to be true
        expect(service_forgot.send(:determine_privilege_states)).to eq({
          has_ai_insights: false,
          has_analytics_manage: false
        })

        # Test non-deactivation case
        service_activate = described_class.new(user_id: user.id, agent_change: [false, true], params: {})
        expect(service_activate.send(:privileges_deactivation_required?)).to be_falsey
      end

      it 'returns nil when neither activation nor deactivation is required' do
        service = described_class.new(user_id: user.id, agent_change: [true, true], params: {})
        allow(service).to receive(:privileges_activation_required?).and_return(false)
        allow(service).to receive(:privileges_deactivation_required?).and_return(false)
        expect(service.process).to be_nil
      end

      it 'returns inactive privileges when deactivation is required' do
        service = described_class.new(user_id: user.id, agent_change: [true, false], params: {})
        allow(service).to receive(:privileges_activation_required?).and_return(false)
        allow(service).to receive(:privileges_deactivation_required?).and_return(true)
        expect(service.send(:determine_privilege_states)).to eq({
          has_ai_insights: false,
          has_analytics_manage: false
        })
      end
    end

    context 'when logging insights permissions' do
      context 'for activation' do
        it 'logs active privileges when user becomes an agent' do
          expect(FreddyInsights::InsightsSettingsMetrics).to receive(:log_insights_permission).with(
            user.id,
            {
              has_ai_insights: user.ai_freddy_insights_privilege?,
              has_analytics_manage: user.analytics_manage_tickets_privilege?
            }
          )
          service.process
        end

        it 'logs active privileges when user is reactivated' do
          service = described_class.new(user_id: user.id, agent_change: nil, params: { deleted: false })
          expect(FreddyInsights::InsightsSettingsMetrics).to receive(:log_insights_permission)
          service.process
        end
      end

      context 'for deactivation' do
        it 'logs inactive privileges when user becomes a requester' do
          service = described_class.new(user_id: user.id, agent_change: [true, false], params: {})
          expect(FreddyInsights::InsightsSettingsMetrics).to receive(:log_insights_permission).with(
            user.id,
            {
              has_ai_insights: false,
              has_analytics_manage: false
            }
          )
          service.process
        end

        it 'logs inactive privileges when user is deactivated' do
          service = described_class.new(user_id: user.id, agent_change: nil, params: { deleted: true })
          expect(FreddyInsights::InsightsSettingsMetrics).to receive(:log_insights_permission)
          service.process
        end

        it 'logs inactive privileges when user is forgotten' do
          service = described_class.new(user_id: user.id, agent_change: nil, params: { via_forgot: true })
          expect(FreddyInsights::InsightsSettingsMetrics).to receive(:log_insights_permission)
          service.process
        end
      end
    end

    context 'when handling errors' do
      it 'correctly handles error in FreddyInsights::InsightsSettingsMetrics.log_insights_permission' do
        error = StandardError.new('Test error')
        allow(FreddyInsights::InsightsSettingsMetrics).to receive(:log_insights_permission).and_raise(error)
        expect(logger).to receive(:error).with('[Freddy Insights] Error in UserStateChangeService: Test error')
        service.process
      end
    end
  end
end
