# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Freddy::Instrumentation::AnalyticsViewTicketsPrivilegeMetricSender, type: :helper do
  include UsersHelper
  include RolesHelper
  before_all do
    @account.make_current
    @role = create_role(privilege_list: @agent.abilities)
    @test_user = add_agent(@account, {role_ids: [@role.id]})
  end
  context 'when analytics view tickets privilege added to user' do
    before_all do
      RoleUpdateService.new({role_params: {report_privileges: Role.reports_mask([:analytics_view_tickets]) }, role_obj: @role}).call
      @metric_sender = Freddy::Instrumentation::AnalyticsViewTicketsPrivilegeMetricSender.new(role: @role)
    end

    before(:each) do
      allow(@role).to receive(:previous_changes).and_return({report_privileges: [nil, @role.report_privileges] })
    end
    it 'identify the privilege changed' do
      privilege_changed = @metric_sender.report_privileges_changes.include?(:analytics_view_tickets)
      expect(privilege_changed).to eq(true)
    end
    it 'sends metrics via both VirtualAgent and Copilot' do
      expect_any_instance_of(VirtualAgent::Metrics).to receive(:call)
      expect_any_instance_of(Copilot::Metrics).to receive(:call)
      @metric_sender.call
    end
    it 'logs error if exception is raised inside call method' do
      expect_any_instance_of(VirtualAgent::Metrics).to receive(:call).and_raise(StandardError)
      @metric_sender.call
    end

    it 'sends metrics via both Copilot::Metrics and VirtualAgent::Metrics with correct params' do
      virtual_agent_metrics_double = instance_double(VirtualAgent::Metrics)
      copilot_metrics_double = instance_double(Copilot::Metrics)

      expect(VirtualAgent::Metrics).to receive(:new).with(
        type: 'user_privilege_access',
        params: { user_id: @test_user.id, analytics_view_tickets: true },
        source: :freshservice
      ).and_return(virtual_agent_metrics_double)
      expect(virtual_agent_metrics_double).to receive(:call)

      expect(Copilot::Metrics).to receive(:new).with(
        type: 'user_privilege_access',
        params: { user_id: @test_user.id, analytics_view_tickets: true },
        source: :freshservice
      ).and_return(copilot_metrics_double)
      expect(copilot_metrics_double).to receive(:call)

      @metric_sender.call
    end

    context 'central analytics' do
      before(:each) do
        allow(@role).to receive(:previous_changes).and_return({report_privileges: [nil, @role.report_privileges] })
      end

      context 'sends central analytics' do
        before do
          allow(@test_user).to receive(:copilot_abilities_role?).and_return(true)
          allow(@test_user).to receive(:agent).and_return(double('Agent', primary_workspace_id: 2))
          allow(@role).to receive(:users_with_agents).and_return([@test_user])
        end

        it 'sends central analytics with correct model properties' do
          expected_properties = {
            id: @test_user.id,
            feature_type: 'User Privilege Access',
            feature_type_id: 10,
            action: 'analytics_view_tickets_privilege_changed',
            module_id: @test_user.id,
            module_name: 'User',
            copilot_usage_workspace: 2
          }

          expect(Freddy::GenerativeAi::PushToCentral).to receive(:new).with(
            model_properties: expected_properties
          ).and_return(double('PushToCentral', call: nil))

          @metric_sender.call
        end
      end

      context 'when user does not have copilot abilities role' do
        before do
          allow(@role).to receive(:users_with_agents).and_return([@test_user])
          allow(@test_user).to receive(:copilot_abilities_role?).and_return(false)
        end

        it 'does not send central analytics' do
          expect(Freddy::GenerativeAi::PushToCentral).not_to receive(:new)
          @metric_sender.call
        end
      end

      context 'when a user has copilot abilities (explicit doubles)' do
        let(:copilot_user) do
          double(
            'User',
            id: 77_001,
            copilot_abilities_role?: true,
            agent: double('Agent', primary_workspace_id: 5)
          )
        end

        before do
          allow(@role).to receive(:users_with_agents).and_return([copilot_user])
        end

        it 'calls PushToCentral so send_copilot_analytics runs past the guard' do
          expect(Freddy::GenerativeAi::PushToCentral).to receive(:new).with(
            model_properties: hash_including(
              id: copilot_user.id,
              copilot_usage_workspace: 5
            )
          ).and_return(double('PushToCentral', call: nil))

          @metric_sender.call
        end
      end

      it 'send_copilot_analytics returns early when user is nil' do
        expect(Freddy::GenerativeAi::PushToCentral).not_to receive(:new)
        @metric_sender.send(:send_copilot_analytics, nil)
      end
    end
  end
end
