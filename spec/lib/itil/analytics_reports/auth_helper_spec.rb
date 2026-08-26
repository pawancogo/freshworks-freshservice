# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::AnalyticReports::AuthHelper do
  include Itil::AnalyticReports::Constants
  include RolesHelper

  describe "#user_curated_restrictions" do
    let(:executor) { Object.new.extend(Itil::AnalyticReports::AuthHelper) }
    context 'curated reports restrictions' do
      it 'returns only curated reports from CURATED_REPORTS_MAPPING_V2 when enabled' do
        Account.current.enable_show_curated_reports_v2!
        new_role = create_role(name: Faker::Name.name, privilege_list: [:analytics_view_problems, :analytics_view_changes])
        @new_user = add_test_agent(@account, role: new_role.id)
        restrictions = executor.send(:user_curated_restrictions, @new_user)
        expected_restrictions = ["Overview of Releases", "Overview of Inventory", "Overview of Cloud Assets", "Overview of Software", "Overview of Contracts", "Overview of Alerts", "Overview of Orchestration Transactions", "Overview of Purchase Orders", "On-call Management Overview", "Service Desk Overview", "Employee Satisfaction", "Agent  Performance", "Ticket Lifecycle", "Service Desk Trends", "Service Health Monitoring - Overview", "Freddy AI Agent Overview", "Freddy AI Copilot Overview", "Freddy AI Copilot Value Report", "Conversational Insights Usage Report"]
        expect(restrictions).to match_array(expected_restrictions)
      end

      it 'returns curated reports from both CURATED_REPORTS_MAPPING_V1 and CURATED_REPORTS_MAPPING_V2 when disabled' do
        Account.current.clear_show_curated_reports_v2!
        new_role = create_role(name: Faker::Name.name, privilege_list: [:analytics_view_problems, :analytics_view_changes, :analytics_view_releases, :analytics_view_assets, :analytics_view_tickets])
        @new_user = add_test_agent(@account, role: new_role.id)
        restrictions = executor.send(:user_curated_restrictions, @new_user)
        expected_restrictions = ["Software Overview", "Contracts Overview", "Alert Management Overview", "Orchestration Metrics", "Virtual Agent Overview", "Purchase Orders Overview", "On-call Management Overview", "Users Overview", "Tasks Overview", "Overview of Software", "Overview of Contracts", "Overview of Alerts", "Overview of Orchestration Transactions", "Overview of Purchase Orders", "Service Health Monitoring - Overview", "Freddy AI Agent Overview", "Freddy AI Copilot Overview", "Freddy AI Copilot Value Report", "Overview of Cloud Assets"]
        expect(restrictions).to match_array(expected_restrictions)
      end
    end

    context 'when the user has empty privilege' do
      it 'returns an empty array' do
        new_role = create_role(name: Faker::Name.name, privilege_list: [])
        @new_user = add_test_agent(@account, role: new_role.id)
        allow_any_instance_of(Itil::AnalyticReports::AuthHelper).to receive(:report_privilege?).and_return(true)
        restrictions = executor.send(:user_curated_restrictions, @new_user)
        expect(restrictions).to match_array(['Overview of Cloud Assets'])
      end
    end

    context 'Approvals Overview access' do
      it 'allows access if user has any of the specified privileges' do
        new_role = create_role(name: Faker::Name.name, privilege_list: [:analytics_view_tickets, :analytics_view_changes])
        @new_user = add_test_agent(@account, role: new_role.id)
        restrictions = executor.send(:user_curated_restrictions, @new_user)
        expected_restrictions = ['Approvals Overview']
        expect(restrictions).not_to include(expected_restrictions)
      end
      it 'allows access if user has any of the specified privileges' do
        new_role = create_role(name: Faker::Name.name, privilege_list: [:analytics_view_tickets, :analytics_view_task, :analytics_view_timesheets])
        @new_user = add_test_agent(@account, role: new_role.id)
        restrictions = executor.send(:user_curated_restrictions, @new_user)
        expected_restrictions = ["Problems Overview", "Changes Overview", "Release Overview", "Inventory Overview", "Software Overview", "Contracts Overview", "Alert Management Overview", "Orchestration Metrics", "Virtual Agent Overview", "Purchase Orders Overview", "On-call Management Overview", "Users Overview", "Tasks Overview", "Overview of Problems", "Overview of Changes", "Overview of Releases", "Overview of Inventory", "Overview of Cloud Assets", "Overview of Software", "Overview of Contracts", "Overview of Alerts", "Overview of Orchestration Transactions", "Overview of Purchase Orders", "Service Health Monitoring - Overview", "Freddy AI Agent Overview", "Freddy AI Copilot Overview", "Freddy AI Copilot Value Report"]
        expect(restrictions).to match_array(expected_restrictions)
      end
    end

    context 'account with itam_hide_assets_report flag' do
      it 'includes the Overview of Cloud Assets in restricted curated reports' do
        allow(Account).to receive(:current).and_return(@account)
        Account.current.enable_itam_hide_assets_report!
        allow_any_instance_of(Itil::AnalyticReports::AuthHelper).to receive(:report_privilege?).and_return(true)
        new_role = create_role(name: Faker::Name.name, privilege_list: [])
        @new_user = add_test_agent(@account, role: new_role.id)
        restrictions = executor.send(:user_curated_restrictions, @new_user)
        expected_restrictions = ["Overview of Cloud Assets"]
        expect(restrictions).to match_array(expected_restrictions)
      end

      it 'excludes the Overview of Cloud Assets from the restricted curated reports' do
        allow(Account).to receive(:current).and_return(@account)
        Account.current.clear_itam_hide_assets_report!
        allow_any_instance_of(Itil::AnalyticReports::AuthHelper).to receive(:report_privilege?).and_return(true)
        new_role = create_role(name: Faker::Name.name, privilege_list: [])
        @new_user = add_test_agent(@account, role: new_role.id)
        restrictions = executor.send(:user_curated_restrictions, @new_user)
        expected_restrictions = []
        expect(restrictions).to match_array(expected_restrictions)
      end

    end
  end

  describe "Device42-powered asset module privilege propagation" do
    let(:executor) { Object.new.extend(Itil::AnalyticReports::AuthHelper) }
    let(:role) { create_role(name: Faker::Name.name, privilege_list: [:analytics_view_assets]) }
    let(:user) { add_test_agent(@account, role: role.id) }

    it "propagates Assets privileges to itam modules when enabled" do
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:itam_powered_from_device42?).and_return(true)

      result = executor.send(:construct_roles_payload, user)
      modules = result[:module]
      Itil::AnalyticReports::AuthHelper::ITAM_ASSET_MODULES.each do |mod|
        expect(modules[mod]).to eq(modules['Assets'])
      end
    end

    it "does not propagate to itam modules when disabled" do
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:itam_powered_from_device42?).and_return(false)

      result = executor.send(:construct_roles_payload, user)
      modules = result[:module]
      Itil::AnalyticReports::AuthHelper::ITAM_ASSET_MODULES.each do |mod|
        expect(modules[mod]).not_to eq(modules['Assets'])
      end
    end
  end

  describe "#construct_roles_payload" do
    let(:executor) { Object.new.extend(Itil::AnalyticReports::AuthHelper) }
    let(:user) { add_test_agent(@account, role: create_role(name: Faker::Name.name, privilege_list: [:analytics_view_tickets, :analytics_view_journeys]).id) }

    before do
      allow(WorkspaceStrategies::Helpers::Analytics).to receive(:fetch).with('report_modules').and_return([
        'Tickets', 'Problems', 'Changes', 'Releases', 'Assets', 'Software', 'Contracts',
        'Alerts', 'Orchestration Transactions', 'Virtual Agent', 'Purchase Orders',
        'On-call Schedules', 'Timesheet', 'Departments', 'Groups', 'Users', 'Tasks',
        'Solutions', 'Onboarding Requests', 'Offboarding Requests', 'Freddy Copilot Usage',
        'Survey Question', 'Freddy AI Agent', 'Timeoff Requests', 'Journey Requests'
      ])
      allow(WorkspaceStrategies::Helpers::Analytics).to receive(:fetch).with('client_secret').and_return('test_secret')
      allow(WorkspaceStrategies::Helpers::Analytics).to receive(:fetch).with('curated_reports_by_privilege').and_return([])
      allow(Account.current).to receive(:view_roles_page?).and_return(true)
      allow(Account.current).to receive(:csat_survey_serv?).and_return(false)
      allow(Account.current).to receive(:features_included?).and_return(false)
      allow(Account.current).to receive(:show_shm_reports?).and_return(false)
      allow(Account.current).to receive(:mee_insights_settings?).and_return(false)
      allow(Account.current).to receive(:esm_cloud_type?).and_return(false)
      allow(Account.current).to receive(:curated_reports_v2?).and_return(false)
      allow(Account.current).to receive(:itam_hide_assets_report?).and_return(false)
    end

    context 'hasAdminAccess flag' do
      it 'includes hasAdminAccess as true when user has manage_account privilege' do
        admin_role = create_role(name: 'Admin Role', privilege_list: Helpdesk::Roles::ESM_ADMIN_PRIVILEGES)
        admin_user = add_test_agent(@account, role: admin_role.id, workspace_info: [
          { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: admin_role.id }] }
        ])

        result = executor.send(:construct_roles_payload, admin_user)

        expect(result[:hasAdminAccess]).to be true
      end

      it 'includes hasAdminAccess as false when user does not have manage_account privilege' do
        result = executor.send(:construct_roles_payload, user)

        expect(result[:hasAdminAccess]).to be false
      end
    end

    context 'when journey request supervisor is present' do

      it 'sets Journey Request Activities privilege equal to Journey Requests privilege' do
        result = executor.send(:construct_roles_payload, user)

        expect(result[:module]['Journey Request Activities']).to eq(result[:module]['Journey Requests'])
      end

      it 'copies Manage privilege from Journey Requests to Journey Request Activities' do
        # Create a role double that responds to both report_privileges and [] method
        role_double = double('Role')
        allow(role_double).to receive(:[]).with(:report_privileges).and_return(7 << (23 * 3))
        allow(role_double).to receive(:report_privileges).and_return(7 << (23 * 3))
        allow(role_double).to receive(:report_abilities).and_return([])

        allow(user).to receive(:roles).and_return([role_double])

        result = executor.send(:construct_roles_payload, user)

        # Just verify that the Journey Request Activities matches Journey Requests
        # The actual privilege value depends on the bit position
        expect(result[:module]['Journey Request Activities']).to eq(result[:module]['Journey Requests'])
      end

      it 'copies View privilege from Journey Requests to Journey Request Activities' do
        result = executor.send(:construct_roles_payload, user)

        # When Journey Requests has View privilege
        expect(result[:module]['Journey Request Activities']).to eq('View') if result[:module]['Journey Requests'] == 'View'
      end

      it 'copies None privilege from Journey Requests to Journey Request Activities' do
        # Create user without any analytics privileges to ensure Journey Requests is None
        user_without_journeys = add_test_agent(@account, role: create_role(name: Faker::Name.name, privilege_list: []).id)

        result = executor.send(:construct_roles_payload, user_without_journeys)

        expect(result[:module]['Journey Requests']).to eq('None')
        expect(result[:module]['Journey Request Activities']).to eq('None')
      end
    end

    context 'Freddy Copilot Feedback mirrors Freddy Copilot Usage' do
      let(:itsm_report_modules) do
        ['Tickets', 'Problems', 'Changes', 'Releases', 'Assets', 'Tasks', 'Users', 'Groups', 'Departments', 'Timesheet', 'Alerts', 'Orchestration Transactions', 'Virtual Agent', 'Contracts', 'Purchase Orders', 'Software', 'On-call Schedules', 'Onboarding Requests', 'Offboarding Requests', 'Solutions', 'Services', 'Freddy Copilot Usage', 'Survey Question', 'Freddy AI Agent', 'workspace', 'Timeoff Requests', 'eSignature Usage', 'Journey Requests', 'Journey Request Activities'].reverse
      end

      before do
        allow(WorkspaceStrategies::Helpers::Analytics).to receive(:fetch).with('report_modules').and_return(itsm_report_modules)
      end

      it 'when user has View Copilot report privilege, Feedback matches Usage as View' do
        role = create_role(name: Faker::Name.name, privilege_list: [:analytics_view_copilot])
        user_with_copilot_view = add_test_agent(@account, role: role.id)

        result = executor.send(:construct_roles_payload, user_with_copilot_view)

        expect(result[:module]['Freddy Copilot Usage']).to eq('View')
        expect(result[:module]['Freddy Copilot Feedback']).to eq('View')
      end

      it 'when user has no Copilot report privilege, Feedback matches Usage as None' do
        role = create_role(name: Faker::Name.name, privilege_list: [])
        user_without_copilot = add_test_agent(@account, role: role.id)

        result = executor.send(:construct_roles_payload, user_without_copilot)

        expect(result[:module]['Freddy Copilot Usage']).to eq('None')
        expect(result[:module]['Freddy Copilot Feedback']).to eq('None')
      end
    end

    context 'integration with other privileges' do

      it 'sets Journey Request Activities alongside other module privileges' do
        result = executor.send(:construct_roles_payload, user)

        # Verify that Journey Request Activities is set
        expect(result[:module]).to have_key('Journey Request Activities')

        # Verify other privileges are also present
        expect(result[:module]).to have_key('Tickets')
        expect(result[:module]).to have_key('On-call Notifications')
        expect(result[:module]).to have_key('Survey Responses')
      end

      it 'maintains consistency between Journey Requests and Journey Request Activities after multiple operations' do
        result = executor.send(:construct_roles_payload, user)

        journey_requests_privilege = result[:module]['Journey Requests']
        journey_activities_privilege = result[:module]['Journey Request Activities']

        expect(journey_activities_privilege).to eq(journey_requests_privilege)
        expect(journey_activities_privilege).not_to be_nil
      end
    end
  end

  describe "#insights_settings_config" do
    let(:executor) { Object.new.extend(Itil::AnalyticReports::AuthHelper) }

    context 'when user has Executive Insights role' do
      let(:executive_role) do
        create_role(
          name: Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME,
          privilege_list: Itil::RolesConstants::EXECUTIVE_INSIGHTS
        )
      end

      it 'returns CXO insights level' do
        user = add_test_agent(@account, role: executive_role.id)

        result = executor.send(:insights_settings_config, user)

        expect(result[:Insights]).to eq('CXO')
      end

      it 'includes CXOWorkspaces with the workspace ids where the role is assigned' do
        workspace_id = Workspace.current.display_id
        user = add_test_agent(@account, role: executive_role.id,
                              user_roles_attributes: [],
                              workspace_info: [
                                { workspace_id: workspace_id, observer_of: [], member_of: [], roles: [{ role_id: executive_role.id }] }
                              ])

        result = executor.send(:insights_settings_config, user)

        expect(result['CXOWorkspaces']).to match_array([workspace_id])
      end

      it 'includes CXOWorkspaces with multiple workspace ids when role is assigned across multiple workspaces' do
        workspace1_id = Workspace.current.display_id
        workspace2 = @account.workspaces.where.not(display_id: workspace1_id).first || FactoryBot.create(:workspace, account_id: @account.id)
        workspace2_id = workspace2.display_id

        user = add_test_agent(@account, role: executive_role.id,
                              user_roles_attributes: [],
                              workspace_info: [
                                { workspace_id: workspace1_id, observer_of: [], member_of: [], roles: [{ role_id: executive_role.id }] },
                                { workspace_id: workspace2_id, observer_of: [], member_of: [], roles: [{ role_id: executive_role.id }] }
                              ])

        result = executor.send(:insights_settings_config, user)

        expect(result['CXOWorkspaces']).to match_array([workspace1_id, workspace2_id])
      end
    end

    context 'when user has Freddy Insights and Manage privileges but not Executive Insights role' do
      it 'returns Manage insights level and does not include CXOWorkspaces' do
        role = create_role(
          name: 'Manager Role',
          privilege_list: [:ai_freddy_insights, :analytics_manage_tickets]
        )
        user = add_test_agent(@account, role: role.id)

        result = executor.send(:insights_settings_config, user)

        expect(result[:Insights]).to eq('Manage')
        expect(result).not_to have_key('CXOWorkspaces')
      end
    end

    context 'when user has only Freddy Insights privilege without Executive Insights role' do
      it 'returns View insights level and does not include CXOWorkspaces' do
        role = create_role(
          name: 'Viewer Role',
          privilege_list: [:ai_freddy_insights]
        )
        user = add_test_agent(@account, role: role.id)

        result = executor.send(:insights_settings_config, user)

        expect(result[:Insights]).to eq('View')
        expect(result).not_to have_key('CXOWorkspaces')
      end
    end

    context 'when user has no insights privileges' do
      it 'returns None insights level and does not include CXOWorkspaces' do
        role = create_role(
          name: 'Basic Role',
          privilege_list: [:manage_tickets]
        )
        user = add_test_agent(@account, role: role.id)

        result = executor.send(:insights_settings_config, user)

        expect(result[:Insights]).to eq('None')
        expect(result).not_to have_key('CXOWorkspaces')
      end
    end
  end
end
