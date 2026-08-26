# frozen_string_literal: true
require_relative '../../../../components/sla/spec/support/sla_policy_helper'

module WorkspaceStrategies
  module Scoper
    module DataHelper
      include GroupHelper
      include SlaPolicyHelper
      include DepartmentsTestHelper
      include WorkflowsHelper

      def setup_data(mod)
        send("setup_#{mod}")
      end

      def setup_shared_configs_data(mod)
        send("setup_shared_#{mod}")
      end

      private

      def setup_groups
        Account.current.agent_groups.destroy_all

        group1 = create_group(@account, workspace_id: Account.current.global_workspace_from_cache.display_id)
        count.times { group1.agent_groups.create(user_id: @agent.id, group_id: group1.id) }

        group2 = create_group(@account, workspace_id: test_workspace.display_id)
        count.times { group2.agent_groups.create(user_id: @agent.id, group_id: group2.id) }

        group3 = create_group(@account, workspace_id: another_workspace.display_id)
        count.times { group3.agent_groups.create(user_id: @agent.id, group_id: group3.id) }
      end

      def setup_sla_policies
        Account.current.sla_policies.destroy_all

        count.times { create_sla_policy({ workspace_id: Account.current.global_workspace_from_cache.display_id }) }
        (count - 1).times { create_sla_policy({ workspace_id: test_workspace.display_id }) }
      end

      def setup_departments
        Account.current.departments.destroy_all

        # TODO: after workspace_id is added to departments, add respective test cases
        count.times { create_department }
      end

      def setup_workflows
        Account.current.workflows.destroy_all

        count.times { create_workflow({ workspace_id: Account.current.global_workspace_from_cache.display_id }) }
        (count - 1).times { create_workflow({ workspace_id: test_workspace.display_id }) }
      end

      def setup_shared_sla_policies
        Account.current.sla_policies.destroy_all

        count.times { create_sla_policy({ workspace_id: Account.current.global_workspace_from_cache.display_id }) }

        # policy1 is shared between `test_workspace` and `another_workspace`
        policy1 = create_sla_policy({ workspace_id: test_workspace.display_id})
        FactoryBot.create(:workspace_shared_setting, account: @account, workspace: test_workspace, setting_id: policy1.id)
        FactoryBot.create(:workspace_shared_setting, account: @account, workspace: another_workspace, setting_id: policy1.id)
      end
    end
  end
end
