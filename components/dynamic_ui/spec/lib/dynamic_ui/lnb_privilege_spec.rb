# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe DynamicUi::LnbPrivilege, type: :helper do
  include RolesHelper
  include UsersHelper

  let(:account) { @account }
  let(:admin_agent) { @agent }

  before do
    account.make_current
    Workspace.primary_workspace&.make_current
    User.reset_current
  end

  describe '.freddy?' do
    it 'delegates to account#can_show_insights? on a persisted account' do
      expect(described_class.freddy?(admin_agent, account)).to eq(account.can_show_insights?)
    end
  end

  describe '.dashboard? and .this_helpdesk?' do
    let(:requester) { add_new_user(account) }

    it 'is true for an agent with helpdesk_actions when those privileges apply' do
      expect(admin_agent.privilege?(:helpdesk_actions)).to be(true)
      expect(described_class.dashboard?(admin_agent, account)).to be(true)
      expect(described_class.this_helpdesk?(admin_agent, account)).to be(true)
    end

    it 'is false for a plain requester without helpdesk_actions' do
      expect(requester.privilege?(:helpdesk_actions)).to be(false)
      expect(described_class.dashboard?(requester, account)).to be(false)
      expect(described_class.this_helpdesk?(requester, account)).to be(false)
    end
  end

  describe '.msp_dashboard?', account_mode: :msp do
    it 'requires helpdesk_actions and multi_account_msp on the account' do
      expected = admin_agent.privilege?(:helpdesk_actions) && account.multi_account_msp_enabled?
      expect(described_class.msp_dashboard?(admin_agent, account)).to eq(expected)
    end
  end

  describe '.clients?' do
    it 'reflects WorkspaceStrategies client icon flag (external workspace helper)' do
      allow(WorkspaceStrategies::Helpers::Workspace).to receive(:fetch).with('show_client_icon?').and_return(true)
      expect(described_class.clients?(admin_agent, account)).to be(true)

      allow(WorkspaceStrategies::Helpers::Workspace).to receive(:fetch).with('show_client_icon?').and_return(false)
      expect(described_class.clients?(admin_agent, account)).to be(false)
    end
  end

  describe 'ticket navigation' do
    let(:requester) { add_new_user(account) }

    it 'exposes tickets, ticket_list, and ticket_kanban consistently for manage_tickets workspaces' do
      tickets = described_class.tickets?(admin_agent, account)
      expect(described_class.ticket_list?(admin_agent, account)).to eq(tickets)
      expect(described_class.ticket_kanban?(admin_agent, account)).to eq(tickets)
    end

    it 'denies ticket widgets for a requester without ticket workspaces' do
      expect(described_class.tickets?(requester, account)).to be(false)
    end
  end

  describe 'employee journeys and employees' do
    let(:onboarding_role) { create_role(privilege_list: %w[view_all_onboarding_requests]) }
    let(:onboarding_user) { add_test_agent(account, role: onboarding_role.id) }

    before do
      allow(account).to receive(:features_included?).and_call_original
      allow(account).to receive(:features_included?).with(:employee_onboarding).and_return(true)
    end

    it 'allows onboarding_requests? when feature is on and user has onboarding coverage' do
      expect(described_class.onboarding_requests?(onboarding_user, account)).to be(true)
    end

    it 'denies onboarding_requests? without onboarding coverage' do
      expect(described_class.onboarding_requests?(add_new_user(account), account)).to be(false)
    end

    it 'aggregates employees? from journey-related gates' do
      allow(account).to receive(:features_included?).with(:offboarding).and_return(false)
      allow(account).to receive(:journeys_enabled?).and_return(false)
      expect(described_class.employees?(onboarding_user, account)).to be(true)
    end
  end

  describe 'journeys? when employee_onboarding package is off' do
    let(:journey_role) { create_role(privilege_list: %w[view_journey_requests]) }
    let(:journey_user) { add_test_agent(account, role: journey_role.id) }

    before do
      allow(account).to receive(:features_included?).and_call_original
      allow(account).to receive(:features_included?).with(:employee_onboarding).and_return(false)
      allow(account).to receive(:journeys_enabled?).and_return(true)
    end

    it 'allows journeys? via journey_requests?' do
      expect(described_class.journey_requests?(journey_user, account)).to be(true)
      expect(described_class.journeys?(journey_user, account)).to be(true)
    end
  end

  describe 'ITIL modules (problems, changes, releases)' do
    let(:itil_role) do
      create_role(privilege_list: %w[view_problems view_changes view_releases])
    end
    let(:itil_user) { add_test_agent(account, role: itil_role.id) }

    before do
      allow(account).to receive(:features_included?).and_call_original
      allow(account).to receive(:features_included?).with(:itil_modules).and_return(true)
    end

    it 'enables problems?, changes?, and releases? from workspace privileges' do
      expect(described_class.problems?(itil_user, account)).to be(true)
      expect(described_class.changes?(itil_user, account)).to be(true)
      expect(described_class.releases?(itil_user, account)).to be(true)
    end

    it 'disables ITIL widgets when the account lacks itil_modules' do
      allow(account).to receive(:features_included?).with(:itil_modules).and_return(false)
      expect(described_class.problems?(itil_user, account)).to be(false)
    end
  end

  describe '.tasks?' do
    let(:task_role) { create_role(privilege_list: %w[manage_ticket_tasks]) }
    let(:task_user) { add_test_agent(account, role: task_role.id) }

    it 'is true for an agent with at least one task-related workspace privilege' do
      expect(task_user.agent?).to be(true)
      expect(described_class.tasks?(task_user, account)).to be(true)
    end

    it 'is false for a non-agent' do
      expect(described_class.tasks?(add_new_user(account), account)).to be(false)
    end
  end

  describe '.ai_agents?' do
    let(:non_admin_agent) do
      ticket_only = create_role(privilege_list: %w[manage_tickets])
      add_test_agent(account, role: ticket_only.id)
    end

    before do
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
    end

    it 'requires manage_account (account admin) and chat AI agent studio on the account' do
      account_admin_user = account.account_managers.first
      skip 'no account manager (manage_account on global workspace) in fixture account' unless account_admin_user

      expect(account_admin_user.is_account_admin?).to be(true)
      expect(described_class.ai_agents?(account_admin_user, account)).to be(true)
    end

    it 'denies agents without manage_account even when the account flag is on' do
      expect(non_admin_agent.is_account_admin?).to be(false)
      expect(described_class.ai_agents?(non_admin_agent, account)).to be(false)
    end
  end

  describe '.timesheets?' do
    let(:time_role) { create_role(privilege_list: %w[view_time_entries]) }
    let(:time_user) { add_test_agent(account, role: time_role.id) }

    before do
      allow(account).to receive(:advanced_time_tracking?).and_return(true)
    end

    it 'requires view_time_entries and advanced time tracking' do
      expect(described_class.timesheets?(time_user, account)).to be(true)
    end

    it 'is false without advanced time tracking' do
      allow(account).to receive(:advanced_time_tracking?).and_return(false)
      expect(described_class.timesheets?(time_user, account)).to be(false)
    end
  end

  describe 'IT operations and alerts' do
    let(:ci_role) { create_role(privilege_list: %w[view_ci]) }
    let(:ci_user) { add_test_agent(account, role: ci_role.id) }
    let(:alert_role) { create_role(privilege_list: %w[view_alerts]) }
    let(:alert_user) { add_test_agent(account, role: alert_role.id) }

    before do
      allow(account).to receive(:itam_powered_from_device42?).and_return(false)
    end

    it 'enables service_list? when service awareness and CI access apply' do
      allow(account).to receive(:features_included?).and_call_original
      allow(account).to receive(:features_included?).with(:service_awareness).and_return(true)
      expect(described_class.service_list?(ci_user, account)).to be(true)
      expect(described_class.it_operations?(ci_user, account)).to be(true)
    end

    it 'enables alerts? when alert management and alert visibility apply' do
      allow(account).to receive(:features_included?).and_call_original
      allow(account).to receive(:features_included?).with(:alert_management).and_return(true)
      expect(described_class.alerts?(alert_user, account)).to be(true)
      expect(described_class.it_operations?(alert_user, account)).to be(true)
    end
  end

  describe 'Device42-style ITAM gates' do
    let(:d42_role) { create_role(privilege_list: %w[view_ci]) }
    let(:d42_user) { add_test_agent(account, role: d42_role.id) }

    before do
      allow(account).to receive(:itam_powered_from_device42?).and_return(true)
      allow(account).to receive(:features_included?).and_call_original
    end

    it 'gates HAM-style widgets on hardware_asset_management' do
      allow(account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)
      allow(account).to receive(:features_included?).with(:software_asset_management).and_return(false)
      expect(described_class.d42_business_services?(d42_user, account)).to be(true)
      expect(described_class.d42_inventory?(d42_user, account)).to be(true)
      expect(described_class.applications?(d42_user, account)).to be(true)
    end

    it 'gates SAM-style widgets on software_asset_management' do
      allow(account).to receive(:features_included?).with(:hardware_asset_management).and_return(false)
      allow(account).to receive(:features_included?).with(:software_asset_management).and_return(true)
      expect(described_class.d42_application_groups?(d42_user, account)).to be(true)
      expect(described_class.d42_software?(d42_user, account)).to be(true)
    end

    it 'enables d42_assets? for contracts-only access without view_ci when D42 SAM/HAM are off' do
      contracts_role = create_role(privilege_list: %w[view_contracts])
      contracts_agent = add_test_agent(account, role: contracts_role.id)

      allow(account).to receive(:features_included?).and_call_original
      allow(account).to receive(:features_included?).with(:hardware_asset_management).and_return(false)
      allow(account).to receive(:features_included?).with(:software_asset_management).and_return(false)
      allow(account).to receive(:features_included?).with(:contract).and_return(true)

      expect(described_class.d42_inventory?(contracts_agent, account)).to be(false)
      expect(described_class.d42_software?(contracts_agent, account)).to be(false)
      expect(described_class.d42_assets?(contracts_agent, account)).to be(true)
    end
  end

  describe 'FS assets (non-D42 ITAM)' do
    let(:ci_role) { create_role(privilege_list: %w[view_ci]) }
    let(:ci_user) { add_test_agent(account, role: ci_role.id) }

    before do
      allow(account).to receive(:itam_powered_from_device42?).and_return(false)
      allow(account).to receive(:features_included?).and_call_original
    end

    it 'enables assets? when any FS asset subtree is permitted (HAM + CI)' do
      allow(account).to receive(:ham_enabled?).and_return(true)
      expect(described_class.assets?(ci_user, account)).to be(true)
    end

    it 'enables assets? for contracts-only access without view_ci' do
      no_ci_role = create_role(privilege_list: %w[view_contracts])
      no_ci_user = add_test_agent(account, role: no_ci_role.id)

      allow(account).to receive(:features_included?).and_call_original
      allow(account).to receive(:features_included?).with(:contract).and_return(true)

      expect(described_class.assets?(no_ci_user, account)).to be(true)
      expect(described_class.inventory?(no_ci_user, account)).to be(false)
    end

    it 'enables inventory? when HAM is on' do
      allow(account).to receive(:ham_enabled?).and_return(true)
      expect(described_class.inventory?(ci_user, account)).to be(true)
    end

    it 'enables cloud_assets? when CMDB feature is on' do
      allow(account).to receive(:features_included?).with(:cmdb).and_return(true)
      expect(described_class.cloud_assets?(ci_user, account)).to be(true)
    end

    it 'enables software? when SAM is on' do
      allow(account).to receive(:sam_enabled?).and_return(true)
      expect(described_class.software?(ci_user, account)).to be(true)
    end
  end

  describe 'contracts and purchase orders' do
    let(:contract_role) { create_role(privilege_list: %w[view_contracts]) }
    let(:po_role) { create_role(privilege_list: %w[view_purchase_orders]) }
    let(:contract_user) { add_test_agent(account, role: contract_role.id) }
    let(:po_user) { add_test_agent(account, role: po_role.id) }

    before do
      allow(account).to receive(:features_included?).and_call_original
    end

    it 'enables assets_contracts? when contract feature and privilege align' do
      allow(account).to receive(:features_included?).with(:contract).and_return(true)
      expect(described_class.assets_contracts?(contract_user, account)).to be(true)
    end

    it 'enables assets_purchase_orders? when purchase order feature and privilege align' do
      allow(account).to receive(:features_included?).with(:purchase_order).and_return(true)
      expect(described_class.assets_purchase_orders?(po_user, account)).to be(true)
    end
  end

  describe 'projects' do
    let(:project_role) { create_role(privilege_list: %w[view_projects]) }
    let(:project_user) { add_test_agent(account, role: project_role.id) }

    before do
      allow(account).to receive(:features_included?).and_call_original
      allow(account).to receive(:features_included?).with(:project).and_return(true)
    end

    it 'uses projects_legacy? only when user is not on new-gen PM' do
      allow(project_user).to receive(:access_new_gen_pm?).and_return(false)
      expect(described_class.projects_legacy?(project_user, account)).to be(true)
    end

    it 'ties FR PM navigation to access_new_gen_pm?' do
      allow(project_user).to receive(:access_new_gen_pm?).and_return(true)
      expect(described_class.fr_project_management?(project_user, account)).to be(true)
      expect(described_class.fr_pm_nested?(project_user, account)).to be(true)
    end
  end

  describe '.workload?' do
    let(:workload_user) { add_test_agent(account) }

    before do
      allow(account).to receive(:workload_management_enabled?).and_return(true)
      allow(workload_user).to receive(:business_agent?).and_return(false)
      allow(workload_user).to receive(:manage_own_workload?).and_return(true)
      allow(workload_user).to receive(:manage_members_workload?).and_return(true)
    end

    it 'is true when workload management and user toggles allow it' do
      expect(described_class.workload?(workload_user, account)).to be(true)
    end

    it 'is false for business agents' do
      allow(workload_user).to receive(:business_agent?).and_return(true)
      expect(described_class.workload?(workload_user, account)).to be(false)
    end
  end

  describe 'knowledge base visibility' do
    let(:solution_role) { create_role(privilege_list: %w[view_solutions]) }
    let(:solution_user) { add_test_agent(account, role: solution_role.id) }

    # kbase? is kbase_insights? && solutions_simple_visible? (see LnbPrivilege#kbase?), not solutions alone.
    it 'exposes kbase? when kbase insights menu and view_solutions both apply' do
      allow(account).to receive(:kbase_insights_temp_flag_enabled?).and_return(true)
      allow(account).to receive(:kbase_insights_page_visible?).and_return(true)
      primary = Workspace.primary_workspace
      skip 'primary workspace missing' if primary.blank?

      # view_solutions may not populate user_workspaces from a minimal role; mirror real visibility with a relation.
      allow(solution_user).to receive(:user_workspaces).and_wrap_original do |method, *args|
        priv = args[0]
        (priv == :view_solutions) ? Workspace.where(account_id: account.id, display_id: primary.display_id).limit(1) : method.call(*args)
      end

      expect(described_class.kbase_insights?(solution_user, account)).to be(true)
      expect(described_class.kbase?(solution_user, account)).to be(true)
    end

    # solutions_v1? => !kbase_insights?(user, account) && solutions_simple_visible?(user, account)
    describe '.solutions_v1?' do
      let(:primary) { Workspace.primary_workspace }

      def stub_view_solutions_workspaces(user, account, primary_workspace)
        allow(user).to receive(:user_workspaces).and_wrap_original do |method, *args|
          (args[0] == :view_solutions) ? Workspace.where(account_id: account.id, display_id: primary_workspace.display_id).limit(1) : method.call(*args)
        end
      end

      it 'is true when the insights menu is off but solutions are visible in a workspace' do
        skip 'primary workspace missing' if primary.blank?

        allow(account).to receive(:kbase_insights_temp_flag_enabled?).and_return(false)
        stub_view_solutions_workspaces(solution_user, account, primary)

        expect(described_class.kbase_insights?(solution_user, account)).to be(false)
        expect(described_class.solutions_v1?(solution_user, account)).to be(true)
      end

      it 'is false when the insights menu is on (v1 nav is hidden in favor of insights)' do
        skip 'primary workspace missing' if primary.blank?

        allow(account).to receive(:kbase_insights_temp_flag_enabled?).and_return(true)
        allow(account).to receive(:kbase_insights_page_visible?).and_return(true)
        stub_view_solutions_workspaces(solution_user, account, primary)

        expect(described_class.kbase_insights?(solution_user, account)).to be(true)
        expect(described_class.solutions_v1?(solution_user, account)).to be(false)
      end

      it 'is false when solutions are not visible even if insights are off' do
        skip 'primary workspace missing' if primary.blank?

        allow(account).to receive(:kbase_insights_temp_flag_enabled?).and_return(false)
        allow(solution_user).to receive(:user_workspaces).and_wrap_original do |method, *args|
          (args[0] == :view_solutions) ? Workspace.none : method.call(*args)
        end

        expect(described_class.solutions_v1?(solution_user, account)).to be(false)
      end
    end

    it 'combines insights and simple solution visibility in solutions?' do
      allow(account).to receive(:kbase_insights_temp_flag_enabled?).and_return(false)
      allow(account).to receive(:kbase_insights_page_visible?).and_return(false)
      allow(account).to receive(:features_included?).and_call_original
      allow(account).to receive(:features_included?).with(:kbase_insights).and_return(true)
      allow(account).to receive(:features_included?).with(:kbase_insights_onboard).and_return(true)

      insights_role = create_role(privilege_list: %w[publish_solution view_manage_knowledge_cues])
      insights_user = add_test_agent(account, role: insights_role.id)

      expect(described_class.kbase_insights?(insights_user, account)).to be(true)
      expect(described_class.solutions?(insights_user, account)).to be(true)
    end

    it 'uses kbase_insights_page_visible? when kbase_insights_temp_flag_enabled? is on' do
      allow(account).to receive(:kbase_insights_temp_flag_enabled?).and_return(true)
      allow(account).to receive(:kbase_insights_page_visible?).and_return(true)
      expect(described_class.kbase_insights?(admin_agent, account)).to be(true)

      allow(account).to receive(:kbase_insights_page_visible?).and_return(false)
      expect(described_class.kbase_insights?(admin_agent, account)).to be(false)
    end

    it 'reflects portal open_solutions via portal_allows_solutions? on the account' do
      allow(account).to receive(:portal_config?).with(:open_solutions).and_return(true)
      expect(described_class.send(:portal_allows_solutions?, account)).to be(true)

      allow(account).to receive(:portal_config?).with(:open_solutions).and_return(false)
      expect(described_class.send(:portal_allows_solutions?, account)).to be(false)
    end
  end

  describe 'reports' do
    let(:report_role) do
      create_role(privilege_list: %w[view_itil_advanced_reports manage_tickets])
    end
    let(:report_user) { add_test_agent(account, role: report_role.id) }

    it 'computes report_new_analytics? from privilege and analytics access' do
      allow(account).to receive(:access_analytics?).and_return(true)
      expect(described_class.report_new_analytics?(report_user, account)).to be(true)
    end

    it 'enables report_fr_projects_analytics? via freshvisuals when analytics access is off' do
      fr_role = create_role(privilege_list: %w[view_manage_project_task_reports])
      fr_user = add_test_agent(account, role: fr_role.id)
      allow(account).to receive(:fr_pm_enabled?).and_return(true)
      allow(account).to receive(:access_analytics?).and_return(false)
      allow(account).to receive(:features_included?).and_call_original
      allow(account).to receive(:features_included?).with(:freshvisuals).and_return(true)
      expect(described_class.report_fr_projects_analytics?(fr_user, account)).to be(true)
    end

    describe '.report_post_incident?' do
      let(:primary_ws) { Workspace.primary_workspace }

      before do
        allow(account).to receive(:features_included?).and_call_original
        allow(account).to receive(:features_included?).with(:major_incident).and_return(true)
      end

      it 'returns false when no major-incident workspaces are enabled' do
        allow(account).to receive(:major_incident_enabled_workspaces).and_return([])
        expect(described_class.report_post_incident?(admin_agent, account)).to be(false)
      end

      it 'evaluates per MI workspace when multi_workspace_mode? is true' do
        skip 'primary workspace missing' if primary_ws.blank?

        allow(account).to receive(:major_incident_enabled_workspaces).and_return([primary_ws])
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        allow(admin_agent).to receive(:helpdesk_agent?).and_return(true)
        target_ws_id = primary_ws.display_id
        allow(admin_agent).to receive(:privilege?).and_wrap_original do |method, *args, **kwargs|
          opts = kwargs[:options] || {}
          if args[0] == :manage_tickets && opts[:workspace_id].to_i == target_ws_id.to_i
            true
          else
            method.call(*args, **kwargs)
          end
        end
        expect(described_class.report_post_incident?(admin_agent, account)).to be(true)
      end

      it 'uses primary workspace display id when multi_workspace_mode? is false' do
        skip 'primary workspace missing' if primary_ws.blank?

        allow(account).to receive(:major_incident_enabled_workspaces).and_return([primary_ws])
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
        primary_id = Workspace.primary_workspace_display_id
        allow(admin_agent).to receive(:helpdesk_agent?).and_return(true)
        allow(admin_agent).to receive(:privilege?).and_wrap_original do |method, *args, **kwargs|
          opts = kwargs[:options] || {}
          if args[0] == :manage_tickets && opts[:workspace_id].to_i == primary_id.to_i
            true
          else
            method.call(*args, **kwargs)
          end
        end
        expect(described_class.report_post_incident?(admin_agent, account)).to be(true)
      end
    end

    it 'enables report_documents? with view_requested_document_restricted (not view_requested_document)' do
      doc_role = create_role(privilege_list: %w[manage_tickets])
      doc_user = add_test_agent(account, role: doc_role.id)
      primary = Workspace.primary_workspace
      skip 'primary workspace missing' if primary.blank?

      allow(account).to receive(:esm_doc_list_view?).and_return(true)
      # Requested-document workspace visibility is not always populated from role strings alone;
      # assert the restricted branch by returning an empty primary relation for :view_requested_document
      # and a non-empty relation for :view_requested_document_restricted.
      allow(doc_user).to receive(:user_workspaces).and_wrap_original do |method, *args|
        priv = args[0]
        if priv == :view_requested_document
          Workspace.none
        elsif priv == :view_requested_document_restricted
          Workspace.where(account_id: account.id, display_id: primary.display_id).limit(1)
        else
          method.call(*args)
        end
      end

      expect(doc_user.user_workspaces(:view_requested_document)).to be_blank
      expect(doc_user.user_workspaces(:view_requested_document_restricted)).to be_present
      expect(described_class.report_documents?(doc_user, account)).to be(true)
    end

    it 'aggregates sub-report gates inside reports?' do
      standard = described_class.report_standard?(report_user, account)
      analytics = described_class.report_new_analytics?(report_user, account)
      fr = described_class.report_fr_projects_analytics?(report_user, account)
      post = described_class.report_post_incident?(report_user, account)
      docs = described_class.report_documents?(report_user, account)
      expected = standard || analytics || fr || post || docs
      expect(described_class.reports?(report_user, account)).to eq(expected)
    end
  end

  describe 'settings and admin' do
    it 'marks admin? when the user has view_admin workspaces' do
      if admin_agent.user_workspaces(:view_admin).present?
        expect(described_class.admin?(admin_agent, account)).to be(true)
      else
        expect(described_class.admin?(admin_agent, account)).to be(false)
      end
    end

    it 'computes settings? from ticket admin and workspace admin visibility' do
      expected = admin_agent.privilege?(:manage_tickets) &&
        admin_agent.user_workspaces(:view_admin).blank? &&
        !admin_agent.requester_with_pm_access?
      expect(described_class.settings?(admin_agent, account)).to eq(expected)
    end
  end
end
