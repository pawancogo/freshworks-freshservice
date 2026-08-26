# frozen_string_literal: true
require 'spec_helper'

RSpec.describe FreddyInsights::Services::UserRoleChangeService, type: :unit do
  include RolesHelper

  let(:user) { double('User', id: 1) }
  let(:role_changes) do
    {
      add: [{ id: 1, name: 'Account Admin', scope: 0, group_id: nil, workspace_id: nil, workspace_name: nil }],
      remove: [{ id: 2, name: 'IT Agent', scope: 0, group_id: nil, workspace_id: nil, workspace_name: nil }]
    }
  end
  let(:service) { described_class.new(user_id: user.id, role_changes: role_changes) }
  let(:user_roles) { double('UserRoles', pluck: [2]) }
  let(:role_with_ai_insights) do
    double('Role',
      ai_freddy_insights_privilege?: true,
      abilities: [:ai_freddy_insights],
      report_abilities: [:analytics_manage_tickets]
    )
  end
  let(:role_without_ai_insights) do
    double('Role',
      ai_freddy_insights_privilege?: false,
      abilities: [],
      report_abilities: []
    )
  end

  let(:logger) { double('Logger', info: nil, tagged: nil, debug: nil, error: nil) }

  before do
    allow(Rails).to receive(:logger).and_return(logger)
    allow(User).to receive(:find).with(user.id).and_return(user)
    allow(user).to receive(:user_roles).and_return(user_roles)
    allow(NewRelic::Agent).to receive(:notice_error)
    allow(Role).to receive(:where).with(id: [2]).and_return([role_without_ai_insights])
    allow(Role).to receive(:where).with(id: [1]).and_return([role_with_ai_insights])
    allow(Role).to receive(:where).with(id: [2, 2]).and_return([role_without_ai_insights])
    allow(Role).to receive(:where).with(id: [1, 1]).and_return([role_with_ai_insights])
    allow(FreddyInsights::InsightsSettingsMetrics).to receive(:log_insights_permission)
  end

  describe '#initialize' do
    it 'sets up user and role_changes' do
      expect(service.instance_variable_get(:@user)).to eq(user)
      expect(service.instance_variable_get(:@role_changes)).to eq(role_changes.deep_symbolize_keys)
    end

    it 'handles nil role_changes' do
      service = described_class.new(user_id: user.id, role_changes: nil)
      expect(service.instance_variable_get(:@role_changes)).to be_nil
    end

    it 'deep symbolizes role_changes keys' do
      string_keyed_changes = {
        'add' => [{ 'id' => 1, 'name' => 'Account Admin' }],
        'remove' => [{ 'id' => 2, 'name' => 'IT Agent' }]
      }
      service = described_class.new(user_id: user.id, role_changes: string_keyed_changes)
      expect(service.instance_variable_get(:@role_changes)).to eq({
        add: [{ id: 1, name: 'Account Admin' }],
        remove: [{ id: 2, name: 'IT Agent' }]
      })
    end
  end

  describe '#process' do
    context 'when validating input' do
      it 'returns early if role_changes is nil' do
        service = described_class.new(user_id: user.id, role_changes: nil)
        expect(FreddyInsights::InsightsSettingsMetrics).not_to receive(:log_insights_permission)
        service.process
      end

      it 'returns early if role_changes is empty' do
        service = described_class.new(user_id: user.id, role_changes: {})
        expect(FreddyInsights::InsightsSettingsMetrics).not_to receive(:log_insights_permission)
        service.process
      end

      it 'continues if role_changes is present' do
        expect(FreddyInsights::InsightsSettingsMetrics).to receive(:log_insights_permission)
        service.process
      end

      it 'correctly handles empty role_changes' do
        service = described_class.new(user_id: user.id, role_changes: {})
        expect(service.send(:role_ids_to_add)).to eq([])
        expect(service.send(:role_ids_to_remove)).to eq([])
      end

      it 'correctly handles role_changes without add/remove keys' do
        service = described_class.new(user_id: user.id, role_changes: { other: [] })
        expect(service.send(:role_ids_to_add)).to eq([])
        expect(service.send(:role_ids_to_remove)).to eq([])
      end
    end

    context 'when checking state changes' do
      it 'returns early when states have not changed (no metrics logged)' do
        previous_role_states = { has_ai_insights: false, has_analytics_manage: false }
        current_role_states = { has_ai_insights: false, has_analytics_manage: false }
        allow(service).to receive(:role_changes).and_return([double('OldRoles'), double('NewRoles')])
        allow(service).to receive(:role_privilege_states).with(anything).and_return(previous_role_states, current_role_states)
        expect(service.process).to be_nil
      end

      it 'returns early when states are identical (different objects)' do
        previous_role_states = { has_ai_insights: true, has_analytics_manage: true }
        current_role_states = { has_ai_insights: true, has_analytics_manage: true }
        allow(service).to receive(:role_changes).and_return([double('OldRoles'), double('NewRoles')])
        allow(service).to receive(:role_privilege_states).with(anything).and_return(previous_role_states, current_role_states)
        expect(service.process).to be_nil
      end

      it 'returns early when states have not changed' do
        previous_role_states = { has_ai_insights: false, has_analytics_manage: false }
        current_role_states = { has_ai_insights: false, has_analytics_manage: false }
        allow(service).to receive(:role_changes).and_return([double('OldRoles'), double('NewRoles')])
        allow(service).to receive(:role_privilege_states).with(anything).and_return(previous_role_states, current_role_states)
        expect(FreddyInsights::InsightsSettingsMetrics).not_to receive(:log_insights_permission)
        service.process
      end

      describe '#states_changed?' do
        it 'returns true when ai_insights state changes' do
          previous_role_states = { has_ai_insights: true, has_analytics_manage: false }
          current_role_states = { has_ai_insights: false, has_analytics_manage: false }
          expect(service.send(:states_changed?, previous_role_states, current_role_states)).to be true
        end

        it 'returns true when analytics_manage state changes' do
          previous_role_states = { has_ai_insights: false, has_analytics_manage: true }
          current_role_states = { has_ai_insights: false, has_analytics_manage: false }
          expect(service.send(:states_changed?, previous_role_states, current_role_states)).to be true
        end

        it 'returns false when neither state changes' do
          previous_role_states = { has_ai_insights: false, has_analytics_manage: false }
          current_role_states = { has_ai_insights: false, has_analytics_manage: false }
          expect(service.send(:states_changed?, previous_role_states, current_role_states)).to be false
        end

        it 'returns true when both states change' do
          previous_role_states = { has_ai_insights: true, has_analytics_manage: true }
          current_role_states = { has_ai_insights: false, has_analytics_manage: false }
          expect(service.send(:states_changed?, previous_role_states, current_role_states)).to be true
        end

        it 'handles nil state values' do
          previous_role_states = { has_ai_insights: nil, has_analytics_manage: false }
          current_role_states = { has_ai_insights: true, has_analytics_manage: false }
          expect(service.send(:states_changed?, previous_role_states, current_role_states)).to be true
        end
      end
    end

    context 'when logging insights permissions' do
      it 'logs permissions for added roles' do
        allow(Role).to receive(:where).with(id: [1]).and_return([role_with_ai_insights])
        expect(FreddyInsights::InsightsSettingsMetrics).to receive(:log_insights_permission).with(user.id, {
          has_ai_insights: true,
          has_analytics_manage: true
        })
        service.process
      end

      it 'logs permissions for removed roles' do
        allow(user_roles).to receive(:pluck).with(:role_id).and_return([2])
        allow(Role).to receive(:where).with(id: [2]).and_return([role_with_ai_insights])
        allow(Role).to receive(:where).with(id: [1]).and_return([role_without_ai_insights])
        allow(Role).to receive(:where).with(id: [2, 2]).and_return([role_with_ai_insights])
        allow(Role).to receive(:where).with(id: [1, 1]).and_return([role_without_ai_insights])
        allow(Role).to receive(:where).with(id: [2, 1]).and_return([role_without_ai_insights])
        allow(Role).to receive(:where).with(id: [1, 2]).and_return([role_without_ai_insights])
        expect(FreddyInsights::InsightsSettingsMetrics).to receive(:log_insights_permission).with(user.id, {
          has_ai_insights: false,
          has_analytics_manage: false
        })
        service.process
      end
    end

    context 'when handling errors' do
      it 'handles error in log_insights_permission' do
        error = StandardError.new('Test error')
        allow(FreddyInsights::InsightsSettingsMetrics).to receive(:log_insights_permission).and_raise(error)
        expect(logger).to receive(:error).with('[Freddy Insights] Error in UserRoleChangeService: Test error')
        service.process
      end
    end
  end
end
