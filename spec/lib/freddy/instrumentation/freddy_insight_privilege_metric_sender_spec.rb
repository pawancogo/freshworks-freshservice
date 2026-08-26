# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Freddy::Instrumentation::FreddyInsightPrivilegeMetricSender, type: :helper do
  include UsersHelper
  include RolesHelper
  before_all do
    @account.make_current
    @role = create_role(privilege_list: @agent.abilities - [:ai_freddy_insights] )
    @test_user = add_agent(@account, {role_ids: [@role.id]})
    prev_adv = {gl: Role.privileges_mask(@agent.abilities + [:ai_freddy_insights] ), all_g: "0", spec_g: "0", res: "0"}
    @workspace_privileges = WorkspacePrivilege.new(privileges_adv: prev_adv, user_id: @test_user.id)
    @workspace_privileges.save
  end
  context 'when freddy insights privileges added to agent/admin roles' do
    before(:each) do
      @metric_sender = Freddy::Instrumentation::FreddyInsightPrivilegeMetricSender.new(privilege: @workspace_privileges)
    end
    it 'identify the privilege changed' do
      allow(@workspace_privileges).to receive(:previous_changes).and_return({privileges_adv: [nil, [:ai_freddy_insights, :freddy_insights]] })
      privilege_changed = @metric_sender.delta_privileges.include?(:ai_freddy_insights)
      expect(privilege_changed).to eq(true)
    end
    it 'sends metrics via both VirtualAgent and Copilot when ai_freddy_insights changed' do
      allow(@workspace_privileges).to receive(:previous_changes).and_return({privileges_adv: [nil, [:ai_freddy_insights]] })
      expect_any_instance_of(VirtualAgent::Metrics).to receive(:call)
      expect_any_instance_of(Copilot::Metrics).to receive(:call)
      @metric_sender.call
    end
    it 'sends metrics via both VirtualAgent and Copilot when freddy_insights changed' do
      allow(@workspace_privileges).to receive(:previous_changes).and_return({privileges_adv: [nil, [:freddy_insights]] })
      expect_any_instance_of(VirtualAgent::Metrics).to receive(:call)
      expect_any_instance_of(Copilot::Metrics).to receive(:call)
      @metric_sender.call
    end
    it 'logs error if exception is raised inside call method' do
      allow(@workspace_privileges).to receive(:previous_changes).and_return({privileges_adv: [nil, [:freddy_insights]] })
      expect_any_instance_of(VirtualAgent::Metrics).to receive(:call).and_raise(StandardError)
      @metric_sender.call
    end

    it 'sends metrics via Copilot::Metrics along with VirtualAgent::Metrics' do
      allow(@workspace_privileges).to receive(:previous_changes).and_return({privileges_adv: [nil, [:ai_freddy_insights]] })

      virtual_agent_metrics_double = instance_double(VirtualAgent::Metrics)
      copilot_metrics_double = instance_double(Copilot::Metrics)

      expect(VirtualAgent::Metrics).to receive(:new).with(
        type: 'user_privilege_access',
        params: { user_id: @test_user.id, ai_freddy_insights: true },
        source: :freshservice
      ).and_return(virtual_agent_metrics_double)
      expect(virtual_agent_metrics_double).to receive(:call)

      expect(Copilot::Metrics).to receive(:new).with(
        type: 'user_privilege_access',
        params: { user_id: @test_user.id, ai_freddy_insights: true },
        source: :freshservice
      ).and_return(copilot_metrics_double)
      expect(copilot_metrics_double).to receive(:call)

      @metric_sender.call
    end

    context 'central analytics' do
      before do
        allow(@workspace_privileges).to receive(:previous_changes).and_return({privileges_adv: [nil, [:ai_freddy_insights]] })
      end

      context 'sends central analytics' do
        before do
          allow(@test_user).to receive(:copilot_abilities_role?).and_return(true)
          allow(@workspace_privileges).to receive(:user).and_return(@test_user)
        end


        it 'sends central analytics with correct model properties' do
          expected_properties = {
            id: @test_user.id,
            feature_type: 'User Privilege Access',
            feature_type_id: 10,
            action: 'freddy_insights_privilege_changed',
            module_id: @test_user.id,
            module_name: 'User',
            copilot_usage_workspace: @workspace_privileges.workspace_id
          }

          expect(Freddy::GenerativeAi::PushToCentral).to receive(:new).with(
            model_properties: expected_properties
          ).and_return(double('PushToCentral', call: nil))

          @metric_sender.call
        end
      end

      context 'when user does not have copilot abilities role' do
        before do
          allow(@test_user).to receive(:copilot_abilities_role?).and_return(false)
        end

        it 'does not send central analytics' do
          expect(Freddy::GenerativeAi::PushToCentral).not_to receive(:new)
          @metric_sender.call
        end
      end
    end
  end
end
