# frozen_string_literal: false

require 'spec_helper'

RSpec.describe ApplicationHelper, type: :helper do
  let(:account) { @account.make_current }
  include UsersHelper
  include RolesHelper

  before(:each) do
    @account.make_current
    allow(Account).to receive(:current).and_return(account)
  end

  describe 'agent_tabs unified analytics (er_unified_analytics)' do
    # 6-element nav group whose first child row is ITIL analytics (new or AI insights)
    def reports_analytics_nav_group(tabs)
      tabs.find do |tab|
        tab.is_a?(Array) && tab.length == 6 && tab[4] == 'is_group' &&
          tab[0].is_a?(Array) && tab[0].any? { |row| row[1].in?([:new_analytics, :ai_insights_analytics]) }
      end
    end

    before do
      @user = add_test_agent(@account)
      @user.make_current
      allow(helper).to receive(:current_user).and_return(@user)
      allow(helper).to receive(:current_account).and_return(@account)
      allow(helper).to receive(:feature?).and_return(false)
      allow(helper).to receive(:privilege?).and_return(false)
      allow(helper).to receive(:itam_powered_from_d42?).and_return(false)
      allow(helper).to receive(:allowed_in_portal?).and_return(false)
      allow(helper).to receive(:admin_setting_privilege).and_return(false)
      allow_any_instance_of(User).to receive(:user_workspaces).and_return([])
      @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
    end

    context 'when er_unified_analytics flag is disabled' do
      before do
        allow(@account).to receive(:er_unified_analytics?).and_return(false)
        allow(@account).to receive(:can_show_insights?).and_return(true)
      end

      it 'shows standalone freddy tab' do
        tabs = helper.agent_tabs
        freddy_tab = tabs.find { |tab| tab.is_a?(Array) && tab[1] == :freddy }
        expect(freddy_tab).to be_present
        expect(freddy_tab[2]).to be true
      end

      it 'does not add unified AI insights nav group' do
        tabs = helper.agent_tabs
        expect(tabs.none? { |t| t.is_a?(Array) && t.length == 6 && t[3] == :ai_insights_analytics }).to be true
      end

      it 'shows reports group in original position' do
        allow(helper).to receive(:any_workspace_privilege?).and_return(false)
        tabs = helper.agent_tabs
        old_reports = tabs.find { |tab| tab.is_a?(Array) && tab.length == 6 && tab[3] == :reports }
        expect(old_reports).to be_present
      end

      it 'uses analytics_path for analytics child in reports group' do
        tabs = helper.agent_tabs
        old_reports = tabs.find { |tab| tab.is_a?(Array) && tab.length == 6 && tab[3] == :reports }
        expect(old_reports).to be_present
        analytics_child = old_reports[0].find { |child| child[1] == :new_analytics }
        expect(analytics_child).to be_present
        expect(analytics_child[0]).to eq(helper.analytics_path)
      end

      # Lock-down for FS-369870: icon behaviour on the legacy (flag OFF)
      # path. These were never explicitly asserted before and the bug fix
      # for the flag ON path must not regress them.
      context 'analytics child icon on the legacy (flag OFF) path' do
        before do
          allow(helper).to receive(:any_workspace_privilege?).and_call_original
          allow(helper).to receive(:any_workspace_privilege?).with(:view_itil_advanced_reports).and_return(true)
          allow(@account).to receive(:access_analytics?).and_return(true)
        end

        it 'uses reporting icon for analytics child when reports group is non-nested (single item)' do
          tabs = helper.agent_tabs
          old_reports = tabs.find { |tab| tab.is_a?(Array) && tab.length == 6 && tab[3] == :reports }
          expect(old_reports[5]).to be false
          analytics_child = old_reports[0].find { |child| child[1] == :new_analytics }
          expect(analytics_child[3]).to eq(:'reporting')
        end

        it 'uses analytics-reports icon for analytics child when reports group is nested' do
          allow(@account).to receive(:access_default_reports?).and_return(true)
          allow(Itil::CustomReport).to receive(:featured_report_modules).and_return(['tickets'])
          allow(Itil::CustomReport).to receive(:add_default_ticket_reports?).and_return(true)
          tabs = helper.agent_tabs
          old_reports = tabs.find { |tab| tab.is_a?(Array) && tab.length == 6 && tab[3] == :reports }
          expect(old_reports[5]).to be true
          analytics_child = old_reports[0].find { |child| child[1] == :new_analytics }
          expect(analytics_child[3]).to eq(:'analytics-reports')
        end
      end
    end

    context 'when er_unified_analytics flag is enabled' do
      before do
        allow(@account).to receive(:er_unified_analytics?).and_return(true)
      end

      it 'hides standalone freddy tab' do
        allow(@account).to receive(:can_show_insights?).and_return(true)
        tabs = helper.agent_tabs
        freddy_tab = tabs.find { |tab| tab.is_a?(Array) && tab[1] == :freddy }
        expect(freddy_tab).to be_present
        expect(freddy_tab[2]).to be false
      end

      it 'has at most one reports nav group containing analytics' do
        tabs = helper.agent_tabs
        groups = tabs.select do |tab|
          tab.is_a?(Array) && tab.length == 6 && tab[4] == 'is_group' &&
            tab[0].is_a?(Array) && tab[0].any? { |row| row[1].in?([:new_analytics, :ai_insights_analytics]) }
        end
        expect(groups.size).to be <= 1
      end

      context 'with analytics permission (freshvisuals_enabled)' do
        before do
          allow(helper).to receive(:any_workspace_privilege?).and_call_original
          allow(helper).to receive(:any_workspace_privilege?).with(:view_itil_advanced_reports).and_return(true)
          allow(@account).to receive(:access_analytics?).and_return(true)
        end

        context 'with freddy insights' do
          before do
            allow(@account).to receive(:can_show_insights?).and_return(true)
          end

          it 'adds unified reports group with freddy_analytics icon' do
            tabs = helper.agent_tabs
            unified_entry = reports_analytics_nav_group(tabs)
            expect(unified_entry).to be_present
            expect(unified_entry.length).to eq(6)
            expect(unified_entry[2]).to eq(:'freddy_analytics')
          end

          it 'uses ai_insights_reporting title for dropdown header' do
            tabs = helper.agent_tabs
            unified_entry = reports_analytics_nav_group(tabs)
            expect(unified_entry[1]).to eq('AI insights & Reporting')
          end

          it 'sets ai_insights_analytics tab key for the group' do
            tabs = helper.agent_tabs
            unified_entry = reports_analytics_nav_group(tabs)
            expect(unified_entry[3]).to eq(:ai_insights_analytics)
          end

          it 'uses /analytics/freddy-insights as analytics child URL' do
            tabs = helper.agent_tabs
            unified_entry = reports_analytics_nav_group(tabs)
            analytics_child = unified_entry[0].find { |child| child[1] == :ai_insights_analytics }
            expect(analytics_child).to be_present
            expect(analytics_child[0]).to eq('/analytics/freddy-insights')
          end

          it 'uses freddy_analytics icon for analytics child when menu is nested' do
            allow(@account).to receive(:access_default_reports?).and_return(true)
            allow(Itil::CustomReport).to receive(:featured_report_modules).and_return(['tickets'])
            allow(Itil::CustomReport).to receive(:add_default_ticket_reports?).and_return(true)
            tabs = helper.agent_tabs
            unified_entry = reports_analytics_nav_group(tabs)
            analytics_child = unified_entry[0].find { |child| child[1] == :ai_insights_analytics }
            expect(analytics_child[3]).to eq(:'freddy_analytics')
          end

          # Regression for FS-369870: when the agent has only Analytics + Freddy
          # Insights (no other report types), the group renders as a single
          # standalone icon. The child row's icon must be freddy_analytics to
          # match the outer group icon, otherwise the navigation falls back to
          # the generic reporting icon.
          it 'uses freddy_analytics icon for analytics child when group is non-nested (single item)' do
            tabs = helper.agent_tabs
            unified_entry = reports_analytics_nav_group(tabs)
            expect(unified_entry[5]).to be false
            analytics_child = unified_entry[0].find { |child| child[1] == :ai_insights_analytics }
            expect(analytics_child).to be_present
            expect(analytics_child[3]).to eq(:'freddy_analytics')
          end

          # Invariant: when the unified reports group is non-nested,
          # navigation_tabs renders each child row directly (using tab[3]),
          # not the outer group icon (_t[2]). The child icon must therefore
          # match the outer group icon, otherwise the rendered icon will
          # silently disagree with the group's identity. This is the exact
          # invariant that FS-369870 violated.
          it 'inner analytics child icon matches outer group icon when non-nested' do
            tabs = helper.agent_tabs
            unified_entry = reports_analytics_nav_group(tabs)
            expect(unified_entry[5]).to be false
            outer_icon = unified_entry[2]
            analytics_child = unified_entry[0].find { |child| child[1].in?([:new_analytics, :ai_insights_analytics]) }
            expect(analytics_child[3]).to eq(outer_icon)
          end

          it 'does not show a dropdown (analytics and freddy are one combined page)' do
            tabs = helper.agent_tabs
            unified_entry = reports_analytics_nav_group(tabs)
            expect(unified_entry[5]).to be false
          end
        end

        context 'without freddy insights' do
          before do
            allow(@account).to receive(:can_show_insights?).and_return(false)
          end

          it 'adds unified reports group with reporting icon' do
            tabs = helper.agent_tabs
            unified_entry = reports_analytics_nav_group(tabs)
            expect(unified_entry).to be_present
            expect(unified_entry.length).to eq(6)
            expect(unified_entry[2]).to eq(:'reporting')
          end

          it 'uses reports title for dropdown header' do
            tabs = helper.agent_tabs
            unified_entry = reports_analytics_nav_group(tabs)
            expect(unified_entry[1]).to eq(I18n.t('header.tabs.reports'))
          end

          it 'sets reports tab key for the group' do
            tabs = helper.agent_tabs
            unified_entry = reports_analytics_nav_group(tabs)
            expect(unified_entry[3]).to eq(:reports)
          end

          it 'uses analytics_path as analytics child URL' do
            tabs = helper.agent_tabs
            unified_entry = reports_analytics_nav_group(tabs)
            analytics_child = unified_entry[0].find { |child| child[1] == :new_analytics }
            expect(analytics_child).to be_present
            expect(analytics_child[0]).to eq(helper.analytics_path)
          end

          it 'does not show a dropdown when only analytics is accessible' do
            tabs = helper.agent_tabs
            unified_entry = reports_analytics_nav_group(tabs)
            expect(unified_entry[5]).to be false
          end

          # Regression for FS-369870: ensures the single-item analytics case
          # without Freddy Insights keeps the reporting icon (matching the
          # outer group icon) instead of regressing to the analytics-reports
          # icon used inside dropdowns.
          it 'uses reporting icon for analytics child when group is non-nested (single item)' do
            tabs = helper.agent_tabs
            unified_entry = reports_analytics_nav_group(tabs)
            expect(unified_entry[5]).to be false
            analytics_child = unified_entry[0].find { |child| child[1] == :new_analytics }
            expect(analytics_child).to be_present
            expect(analytics_child[3]).to eq(:'reporting')
          end

          # Mirror of the freddy-side invariant: locks in that the
          # standalone-icon rendering path picks up an icon that matches
          # the group's identity, regardless of which icon is in use.
          it 'inner analytics child icon matches outer group icon when non-nested' do
            tabs = helper.agent_tabs
            unified_entry = reports_analytics_nav_group(tabs)
            expect(unified_entry[5]).to be false
            outer_icon = unified_entry[2]
            analytics_child = unified_entry[0].find { |child| child[1].in?([:new_analytics, :ai_insights_analytics]) }
            expect(analytics_child[3]).to eq(outer_icon)
          end
        end

        context 'with classic reports also enabled' do
          before do
            allow(@account).to receive(:can_show_insights?).and_return(false)
            allow(@account).to receive(:access_default_reports?).and_return(true)
            allow(Itil::CustomReport).to receive(:featured_report_modules).and_return(['tickets'])
            allow(Itil::CustomReport).to receive(:add_default_ticket_reports?).and_return(true)
          end

          it 'shows a dropdown when analytics and classic reports are both accessible' do
            tabs = helper.agent_tabs
            unified_entry = reports_analytics_nav_group(tabs)
            expect(unified_entry[5]).to be true
          end

          it 'uses reporting icon for the outer dropdown header' do
            tabs = helper.agent_tabs
            unified_entry = reports_analytics_nav_group(tabs)
            expect(unified_entry[2]).to eq(:'reporting')
          end

          it 'uses analytics-reports icon for the analytics child inside the dropdown' do
            tabs = helper.agent_tabs
            unified_entry = reports_analytics_nav_group(tabs)
            analytics_child = unified_entry[0].find { |child| child[1] == :new_analytics }
            expect(analytics_child[3]).to eq(:'analytics-reports')
          end
        end

        context 'with freddy insights and documents enabled' do
          before do
            allow(@account).to receive(:can_show_insights?).and_return(true)
            allow(@account).to receive(:esm_doc_list_view?).and_return(true)
            allow(helper).to receive(:any_workspace_privilege?).and_call_original
            allow(helper).to receive(:any_workspace_privilege?).with(:view_itil_advanced_reports).and_return(true)
            allow(helper).to receive(:any_workspace_privilege?).with(:manage_tickets).and_return(true)
            allow(helper).to receive(:any_workspace_privilege?).with(:view_requested_document).and_return(true)
            allow(helper).to receive(:any_workspace_privilege?).with(:view_requested_document_restricted).and_return(false)
          end

          it 'shows a dropdown when freddy insights and documents are both accessible' do
            tabs = helper.agent_tabs
            unified_entry = reports_analytics_nav_group(tabs)
            expect(unified_entry[5]).to be true
          end

          it 'uses freddy_analytics icon for the outer dropdown header' do
            tabs = helper.agent_tabs
            unified_entry = reports_analytics_nav_group(tabs)
            expect(unified_entry[2]).to eq(:'freddy_analytics')
          end

          it 'uses freddy_analytics icon for the analytics child inside the dropdown' do
            tabs = helper.agent_tabs
            unified_entry = reports_analytics_nav_group(tabs)
            analytics_child = unified_entry[0].find { |child| child[1] == :ai_insights_analytics }
            expect(analytics_child[3]).to eq(:'freddy_analytics')
          end
        end
      end

      context 'with only freddy insights (no analytics permission)' do
        before do
          allow(helper).to receive(:any_workspace_privilege?).and_return(false)
          allow(@account).to receive(:can_show_insights?).and_return(true)
          allow(@account).to receive(:access_analytics?).and_return(false)
        end

        it 'does not add unified reports group (no visible rows without analytics permission)' do
          tabs = helper.agent_tabs
          expect(reports_analytics_nav_group(tabs)).to be_nil
        end
      end

      context 'with only post incident report permission' do
        before do
          allow(helper).to receive(:any_workspace_privilege?).and_return(false)
          allow(@account).to receive(:can_show_insights?).and_return(false)
          allow(@account).to receive(:access_analytics?).and_return(false)
          allow(helper).to receive(:feature?).and_return(false)
          allow(helper).to receive(:feature?).with(:major_incident).and_return(true)
          mi_workspace = double('workspace')
          allow(@account).to receive(:major_incident_enabled_workspaces).and_return([mi_workspace])
          allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
          allow(Workspace).to receive(:primary_workspace_display_id).and_return(1)
          allow(@user).to receive(:helpdesk_agent?).and_return(true)
          allow(@user).to receive(:privilege?).and_return(false)
          allow(@user).to receive(:privilege?).with(:manage_tickets, options: { workspace_id: 1 }).and_return(true)
        end

        it 'adds the reports group to the mapper' do
          tabs = helper.agent_tabs
          pir_group = tabs.find do |tab|
            tab.is_a?(Array) && tab.length == 6 && tab[4] == 'is_group' &&
              tab[0].is_a?(Array) && tab[0].any? { |row| row[1] == :post_incident_report }
          end
          expect(pir_group).to be_present
        end

        it 'renders as a single icon without dropdown' do
          tabs = helper.agent_tabs
          pir_group = tabs.find do |tab|
            tab.is_a?(Array) && tab.length == 6 && tab[4] == 'is_group' &&
              tab[0].is_a?(Array) && tab[0].any? { |row| row[1] == :post_incident_report }
          end
          expect(pir_group[5]).to be false
        end
      end

      # shared helper to find any 6-element reports group by a specific child tab key
      def reports_group_with_child(tabs, child_tab_key)
        tabs.find do |tab|
          tab.is_a?(Array) && tab.length == 6 && tab[4] == 'is_group' &&
            tab[0].is_a?(Array) && tab[0].any? { |row| row[1] == child_tab_key }
        end
      end

      context 'with only classic reports permission' do
        before do
          allow(helper).to receive(:any_workspace_privilege?).and_return(false)
          allow(@account).to receive(:can_show_insights?).and_return(false)
          allow(@account).to receive(:access_analytics?).and_return(false)
          allow(@account).to receive(:access_default_reports?).and_return(true)
          allow(Itil::CustomReport).to receive(:featured_report_modules).and_return(['tickets'])
          allow(Itil::CustomReport).to receive(:add_default_ticket_reports?).and_return(true)
        end

        it 'adds the reports group to the mapper' do
          tabs = helper.agent_tabs
          expect(reports_group_with_child(tabs, :standard_reports)).to be_present
        end

        it 'renders as a single icon without dropdown' do
          tabs = helper.agent_tabs
          expect(reports_group_with_child(tabs, :standard_reports)[5]).to be false
        end
      end

      context 'with only PM analytics permission' do
        before do
          allow(helper).to receive(:any_workspace_privilege?).and_return(false)
          allow(@account).to receive(:can_show_insights?).and_return(false)
          allow(@account).to receive(:access_analytics?).and_return(true)
          allow(@account).to receive(:fr_pm_enabled?).and_return(true)
          allow(helper).to receive(:any_workspace_privilege?).with(:view_manage_project_task_reports).and_return(true)
        end

        it 'adds the reports group to the mapper' do
          tabs = helper.agent_tabs
          expect(reports_group_with_child(tabs, :fr_projects_analytics)).to be_present
        end

        it 'renders as a single icon without dropdown' do
          tabs = helper.agent_tabs
          expect(reports_group_with_child(tabs, :fr_projects_analytics)[5]).to be false
        end
      end

      context 'with only documents permission' do
        before do
          allow(helper).to receive(:any_workspace_privilege?).and_return(false)
          allow(@account).to receive(:can_show_insights?).and_return(false)
          allow(@account).to receive(:access_analytics?).and_return(false)
          allow(@account).to receive(:esm_doc_list_view?).and_return(true)
          allow(helper).to receive(:any_workspace_privilege?).with(:manage_tickets).and_return(true)
          allow(helper).to receive(:any_workspace_privilege?).with(:view_requested_document).and_return(true)
          allow(helper).to receive(:any_workspace_privilege?).with(:view_requested_document_restricted).and_return(false)
        end

        it 'adds the reports group to the mapper' do
          tabs = helper.agent_tabs
          expect(reports_group_with_child(tabs, :documents)).to be_present
        end

        it 'renders as a single icon without dropdown' do
          tabs = helper.agent_tabs
          expect(reports_group_with_child(tabs, :documents)[5]).to be false
        end
      end

      context 'without analytics permission' do
        before do
          allow(helper).to receive(:any_workspace_privilege?).and_return(false)
          allow(@account).to receive(:can_show_insights?).and_return(false)
          allow(@account).to receive(:access_analytics?).and_return(false)
        end

        it 'does not add unified reports group at top' do
          tabs = helper.agent_tabs
          expect(reports_analytics_nav_group(tabs)).to be_nil
        end
      end

      it 'produces no nil elements in mapper' do
        tabs = helper.agent_tabs
        expect(tabs).not_to include(nil)
      end
    end
  end
end
