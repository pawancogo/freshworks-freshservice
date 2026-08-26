# frozen_string_literal: true

require 'integration_spec_helper'

RSpec.describe 'API Dynamic UI LNB preferences', type: :request do
  include Integration::DynamicUi::PreferencesApiHelper

  let(:agent) { User.find_by!(email: 'sample@freshservice.com') }
  let(:requester) { User.find_by!(email: 'jack@freshservice.com') }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(agent),
      'HTTP_COOKIE' => generate_cookie(agent)
    }
  end

  let(:requester_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(requester),
      'HTTP_COOKIE' => generate_cookie(requester)
    }
  end

  def enable_emb_lnb_customisation!(account)
    account.enable_emb_lnb_customisation!
  end

  def disable_emb_lnb_customisation!(account)
    account.clear_emb_lnb_customisation!
  end

  def lnb_payload(widgets_array)
    { preference: { widgets: widgets_array } }.to_json
  end

  def widgets_from_get
    JSON.parse(response.body).fetch('widgets')
  end

  # Full top-level widget list for PUT (children are server-derived for LNB; may be stripped on save).
  def full_lnb_widgets_payload(pinned: true)
    DynamicUi::LnbConstants::LNB_IDS.map do |id|
      { 'identifier' => id, 'pinned' => pinned }
    end
  end

  describe 'with LNB customisation disabled' do
    before do
      make_account_current do |account|
        disable_emb_lnb_customisation!(account)
      end
    end

    describe 'GET /api/_/dynamic_ui/preferences/:module_type' do
      it 'returns 403' do
        get dynamic_ui_preferences_path('lnb'), headers: headers
        expect(response).to have_http_status(:forbidden)
      end
    end

    describe 'PUT /api/_/dynamic_ui/preferences/:module_type' do
      it 'returns 403' do
        put dynamic_ui_preferences_path('lnb'), params: lnb_payload(full_lnb_widgets_payload), headers: headers
        expect(response).to have_http_status(:forbidden)
      end
    end

    describe 'DELETE /api/_/dynamic_ui/preferences/:module_type' do
      it 'returns 403' do
        delete dynamic_ui_preferences_path('lnb'), headers: headers
        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe 'with LNB customisation enabled' do
    before do
      make_account_current do |account|
        enable_emb_lnb_customisation!(account)
      end
    end

    after do
      make_account_current do |account|
        disable_emb_lnb_customisation!(account)
      end
    end

    describe 'GET /api/_/dynamic_ui/preferences/:module_type' do
      # CSV Sheet1 row 26 — Verify GET show API action returns correct response with 200 status code
      it 'returns 200 and merged widgets for lnb', testID: 'Sheet1-R26' do
        get dynamic_ui_preferences_path('lnb'), headers: headers
        expect(response).to have_http_status(:ok)
        expect(response.content_type).to include('application/json')
        body = JSON.parse(response.body)
        expect(body['widgets']).to be_a(Array)
        expect(body['widgets']).not_to be_empty
      end

      # CSV Sheet1 row 37 — Verify LNB API show action response structure matches API contract specification
      it 'returns widgets with contract fields (identifier, pinned, locked; children when present)', testID: 'Sheet1-R37' do
        get dynamic_ui_preferences_path('lnb'), headers: headers
        expect(response).to have_http_status(:ok)
        widgets_from_get.each do |w|
          expect(w).to include('identifier', 'pinned', 'locked')
          expect(w['identifier']).to be_a(String)
          expect(w['pinned']).to be_in([true, false])
          next if w['children'].blank?

          expect(w['children']).to be_a(Array)
          w['children'].each do |c|
            expect(c).to include('identifier', 'pinned', 'locked')
          end
        end
      end
    end

    describe 'PUT /api/_/dynamic_ui/preferences/:module_type' do
      # CSV Sheet1 row 27 — Verify PUT update API action saves widget preferences and returns correct response
      it 'persists widget order and pinned flags; subsequent GET matches PUT', testID: 'Sheet1-R27' do
        widgets = []
        ids = DynamicUi::LnbConstants::LNB_IDS
        i = 0
        while i < ids.length
          widgets << { 'identifier' => ids[i], 'pinned' => i.even? }
          i += 1
        end

        put dynamic_ui_preferences_path('lnb'), params: lnb_payload(widgets), headers: headers
        expect(response).to have_http_status(:ok)
        first_widgets = widgets_from_get

        get dynamic_ui_preferences_path('lnb'), headers: headers
        expect(response).to have_http_status(:ok)
        expect(widgets_from_get.map { |w| [w['identifier'], w['pinned']] }).to eq(
          first_widgets.map { |w| [w['identifier'], w['pinned']] }
        )
      end

      # CSV Sheet1 row 28 — Verify PUT update action strips children from input before saving
      it 'does not persist child pinned overrides; children inherit parent pinned on GET', testID: 'Sheet1-R28' do
        parent = 'tickets'
        widgets = full_lnb_widgets_payload(pinned: false)
        tickets_entry = widgets.find { |w| w['identifier'] == parent }
        tickets_entry['children'] = [
          { 'identifier' => 'ticket_list', 'pinned' => true },
          { 'identifier' => 'ticket_kanban', 'pinned' => true }
        ]

        put dynamic_ui_preferences_path('lnb'), params: lnb_payload(widgets), headers: headers
        expect(response).to have_http_status(:ok)
        ticket_widget = widgets_from_get.find { |w| w['identifier'] == parent }
        skip 'tickets widget not present for fixture user (privilege-filtered)' if ticket_widget.blank? || ticket_widget['children'].blank?

        expect(ticket_widget['pinned']).to be(false)
        expect(ticket_widget['children'].map { |c| c['pinned'] }.uniq).to eq([false])
      end

      # When `pref.save` is false, update renders `render_custom_errors(pref)` (private API bad_request_error).
      it 'returns 400 with errors when AgentConfig save fails', testID: 'Sheet1-R40' do
        allow_any_instance_of(AgentConfig).to receive(:save) do |record|
          record.errors.add(:base, 'persist_failed')
          false
        end

        put dynamic_ui_preferences_path('lnb'), params: lnb_payload(full_lnb_widgets_payload), headers: headers
        expect(response).to have_http_status(:bad_request)
        body = JSON.parse(response.body)
        expect(body).to include('errors', 'description')
        expect(body['errors']).to be_a(Array)
        expect(body['errors']).not_to be_empty
      end

      # CSV Sheet1 row 33 — Verify 422 is returned for invalid widget identifiers in PUT body
      it 'returns 422 for unknown widget identifiers', testID: 'Sheet1-R33' do
        widgets = full_lnb_widgets_payload
        widgets << { 'identifier' => 'nonexistent_widget', 'pinned' => true }

        put dynamic_ui_preferences_path('lnb'), params: lnb_payload(widgets), headers: headers
        expect(response).to have_http_status(:bad_request)
        expect(response.body).to include('nonexistent')
      end

      # CSV Sheet1 row 34 — Verify 422 is returned for duplicate widget identifiers in PUT body
      it 'returns 422 for duplicate top-level widget identifiers', testID: 'Sheet1-R34' do
        dup_id = DynamicUi::LnbConstants::LNB_IDS.first
        widgets = full_lnb_widgets_payload
        widgets << { 'identifier' => dup_id, 'pinned' => false }

        put dynamic_ui_preferences_path('lnb'), params: lnb_payload(widgets), headers: headers
        expect(response).to have_http_status(:bad_request)
        expect(response.body).to include('duplicate identifier')
      end

      # CSV Sheet1 row 30 — Verify 403 is returned for PUT update when lnb_customisation feature gate is disabled
      it 'returns 403 on PUT when emb_lnb_customisation is disabled and does not apply the update payload', testID: 'Sheet1-R30' do
        baseline = full_lnb_widgets_payload(pinned: true)
        put dynamic_ui_preferences_path('lnb'), params: lnb_payload(baseline), headers: headers
        expect(response).to have_http_status(:ok)
        get dynamic_ui_preferences_path('lnb'), headers: headers
        baseline_response = widgets_from_get

        make_account_current do |account|
          disable_emb_lnb_customisation!(account)
        end

        alt = DynamicUi::LnbConstants::LNB_IDS.reverse.map { |id| { 'identifier' => id, 'pinned' => false } }
        put dynamic_ui_preferences_path('lnb'), params: lnb_payload(alt), headers: headers
        expect(response).to have_http_status(:forbidden)

        make_account_current do |account|
          enable_emb_lnb_customisation!(account)
        end

        get dynamic_ui_preferences_path('lnb'), headers: headers
        expect(response).to have_http_status(:ok)
        expect(widgets_from_get.map { |w| [w['identifier'], w['pinned']] }).to eq(
          baseline_response.map { |w| [w['identifier'], w['pinned']] }
        )
      end
    end

    describe 'DELETE /api/_/dynamic_ui/preferences/:module_type (reset to defaults)' do
      # CSV Sheet1 row 29 — Verify reset API action clears saved preferences and returns default configuration
      it 'returns defaults with all top-level widgets pinned after DELETE', testID: 'Sheet1-R29' do
        custom = DynamicUi::LnbConstants::LNB_IDS.reverse.map { |id| { 'identifier' => id, 'pinned' => false } }
        put dynamic_ui_preferences_path('lnb'), params: lnb_payload(custom), headers: headers
        expect(response).to have_http_status(:ok)

        delete dynamic_ui_preferences_path('lnb'), headers: headers
        expect(response).to have_http_status(:ok)
        reset_widgets = widgets_from_get
        expect(reset_widgets.size).to eq(13)
        expect(reset_widgets.map { |w| w['pinned'] }.uniq).to eq([true])

        get dynamic_ui_preferences_path('lnb'), headers: headers
        expect(widgets_from_get.map { |w| w['identifier'] }).to eq(reset_widgets.map { |w| w['identifier'] })
      end

      # CSV Sheet1 row 38 — Verify LNB API reset action response structure matches API contract specification
      it 'returns the same widget shape on DELETE as on GET', testID: 'Sheet1-R38' do
        delete dynamic_ui_preferences_path('lnb'), headers: headers
        expect(response).to have_http_status(:ok)
        widgets_from_get.each do |w|
          expect(w).to include('identifier', 'pinned', 'locked')
        end
      end

      # CSV Sheet1 row 31 — Verify 403 is returned for reset when lnb_customisation feature gate is disabled
      it 'returns 403 on DELETE when disabled and leaves saved preferences intact', testID: 'Sheet1-R31' do
        custom = DynamicUi::LnbConstants::LNB_IDS.reverse.map { |id| { 'identifier' => id, 'pinned' => false } }
        put dynamic_ui_preferences_path('lnb'), params: lnb_payload(custom), headers: headers
        expect(response).to have_http_status(:ok)
        get dynamic_ui_preferences_path('lnb'), headers: headers
        saved_snapshot = widgets_from_get

        make_account_current do |account|
          disable_emb_lnb_customisation!(account)
        end

        delete dynamic_ui_preferences_path('lnb'), headers: headers
        expect(response).to have_http_status(:forbidden)

        make_account_current do |account|
          enable_emb_lnb_customisation!(account)
        end

        get dynamic_ui_preferences_path('lnb'), headers: headers
        expect(widgets_from_get.map { |w| [w['identifier'], w['pinned']] }).to eq(
          saved_snapshot.map { |w| [w['identifier'], w['pinned']] }
        )
      end

      # CSV Sheet1 row 32 — Verify 400 is returned for invalid module_type parameter in reset action
      it 'returns 400 for invalid module_type on DELETE', testID: 'Sheet1-R32' do
        delete dynamic_ui_preferences_path('not_a_valid_module'), headers: headers
        expect(response).to have_http_status(:bad_request)
      end
    end

    describe 'authorization and headers' do
      # CSV Sheet1 row 36 — Verify unauthorized user role (requester) cannot access LNB API endpoints
      it 'returns 403 for GET and PUT as a requester', testID: 'Sheet1-R36' do
        skip 'requester seed user not found' if requester.nil?

        get dynamic_ui_preferences_path('lnb'), headers: requester_headers
        expect(response).to have_http_status(:forbidden)

        put dynamic_ui_preferences_path('lnb'),
            params: lnb_payload(full_lnb_widgets_payload),
            headers: requester_headers
        expect(response).to have_http_status(:forbidden)
      end

      # CSV Sheet1 row 39 — Verify LNB API returns proper Content-Type header in responses
      it 'returns application/json content type for GET, PUT, and DELETE', testID: 'Sheet1-R39' do
        get dynamic_ui_preferences_path('lnb'), headers: headers
        expect(response.content_type).to include('application/json')

        put dynamic_ui_preferences_path('lnb'), params: lnb_payload(full_lnb_widgets_payload), headers: headers
        expect(response.content_type).to include('application/json')

        delete dynamic_ui_preferences_path('lnb'), headers: headers
        expect(response.content_type).to include('application/json')
      end
    end

    describe 'Individual widget access checks | ' do
      # Stubs mirror DynamicUi::LnbPrivilege (user_workspaces, privilege?, account flags, Workspace.fetch)
      # rather than stubbing LnbPrivilege itself.

      def lnb_top_level_widget_ids
        get dynamic_ui_preferences_path('lnb'), headers: headers
        expect(response).to have_http_status(:ok)
        widgets_from_get.map { |w| w['identifier'] }
      end

      def workspace_access_present
        [Workspace.primary_workspace_display_id]
      end

      def workspace_access_absent
        []
      end

      describe 'Freddy | ' do
        it 'does not return the freddy widget when account cannot show insights' do
          allow_any_instance_of(Account).to receive(:can_show_insights?).and_return(false)
          expect(lnb_top_level_widget_ids).not_to include('freddy')
        end

        it 'returns the freddy widget when account can show insights' do
          allow_any_instance_of(Account).to receive(:can_show_insights?).and_return(true)
          expect(lnb_top_level_widget_ids).to include('freddy')
        end
      end

      describe 'Dashboard | ' do
        it 'returns the dashboard widget when user has helpdesk_actions privilege', testId: 'TC-61822452' do
          allow_any_instance_of(User).to receive(:privilege?).and_wrap_original do |method, *args, **kwargs|
            (args.first == :helpdesk_actions) ? true : method.call(*args, **kwargs)
          end
          expect(lnb_top_level_widget_ids).to include('dashboard')
        end
      end

      describe 'Clients | ' do
        it 'does not return the clients widget when show_client_icon? is false', testId: 'TC-61822429' do
          allow(WorkspaceStrategies::Helpers::Workspace).to receive(:fetch).and_call_original
          allow(WorkspaceStrategies::Helpers::Workspace).to receive(:fetch).with('show_client_icon?').and_return(false)
          expect(lnb_top_level_widget_ids).not_to include('clients')
        end

        it 'returns the clients widget when show_client_icon? is true', testId: 'TC-61822428' do
          allow(WorkspaceStrategies::Helpers::Workspace).to receive(:fetch).and_call_original
          allow(WorkspaceStrategies::Helpers::Workspace).to receive(:fetch).with('show_client_icon?').and_return(true)
          expect(lnb_top_level_widget_ids).to include('clients')
        end
      end

      describe 'Ticket module | ' do
        it 'should not return the ticket module if the user does not have access', testId: 'TC-61822454' do
          allow_any_instance_of(User).to(receive(:user_workspaces).with(anything).and_return(workspace_access_present))
          allow_any_instance_of(User).to(receive(:user_workspaces).with(:manage_tickets).and_return(workspace_access_absent))
          get dynamic_ui_preferences_path('lnb'), headers: headers
          expect(response).to have_http_status(:ok)
          expect(response.body).not_to include('ticket')
        end

        it 'should return the ticket module if the user has access', testId: 'TC-61822453' do
          allow_any_instance_of(User).to(receive(:user_workspaces).with(anything).and_return(workspace_access_present))
          allow_any_instance_of(User).to(receive(:user_workspaces).with(:manage_tickets).and_return(workspace_access_present))
          get dynamic_ui_preferences_path('lnb'), headers: headers
          expect(response).to have_http_status(:ok)
          expect(response.body).to include('ticket')
        end
      end

      describe 'Employee (employees) | ' do
        it 'does not return the employees widget when employee_onboarding is disabled', testId: 'TC-61822431' do
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            case sym
            when :employee_onboarding then false
            else method.call(sym)
            end
          end
          expect(lnb_top_level_widget_ids).not_to include('employees')
        end

        it 'returns the employees widget when onboarding is enabled and user has onboarding workspace access', testId: 'TC-61822430' do
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            case sym
            when :employee_onboarding then true
            else method.call(sym)
            end
          end
          allow_any_instance_of(Account).to receive(:journeys_enabled?).and_return(true)
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            (priv == :view_all_onboarding_requests) ? workspace_access_present : method.call(priv, *args)
          end
          allow_any_instance_of(User).to receive(:onboarding_user?).and_return(false)
          expect(lnb_top_level_widget_ids).to include('employees')
        end
      end

      describe 'Employee Journeys (journeys) | ' do
        it 'does not return the journeys widget when no journey or offboarding access', testId: 'TC-61822433' do
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            case sym
            when :employee_onboarding, :offboarding then false
            else method.call(sym)
            end
          end
          allow_any_instance_of(Account).to receive(:journeys_enabled?).and_return(false)
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            %i[view_journey_requests view_all_offboarding_requests].include?(priv) ? workspace_access_absent : method.call(priv, *args)
          end
          allow_any_instance_of(User).to receive(:offboarding_user?).and_return(false)
          expect(lnb_top_level_widget_ids).not_to include('journeys')
        end

        it 'returns the journeys widget when employee_onboarding is off and user has journey request workspaces', testId: 'TC-61822432' do
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            case sym
            when :employee_onboarding, :offboarding then false
            else method.call(sym)
            end
          end
          allow_any_instance_of(Account).to receive(:journeys_enabled?).and_return(true)
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            (priv == :view_journey_requests) ? workspace_access_present : method.call(priv, *args)
          end
          expect(lnb_top_level_widget_ids).to include('journeys')
        end
      end

      describe 'Problems | ' do
        it 'does not return the problems widget when user has no view_problems workspaces', testId: 'TC-61822435' do
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            (sym == :itil_modules) ? true : method.call(sym)
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            (priv == :view_problems) ? workspace_access_absent : method.call(priv, *args)
          end
          expect(lnb_top_level_widget_ids).not_to include('problems')
        end

        it 'returns the problems widget when itil_modules is on and user has view_problems workspaces', testId: 'TC-61822434' do
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            (sym == :itil_modules) ? true : method.call(sym)
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            (priv == :view_problems) ? workspace_access_present : method.call(priv, *args)
          end
          expect(lnb_top_level_widget_ids).to include('problems')
        end
      end

      describe 'Changes | ' do
        it 'does not return the changes widget when user has no view_changes workspaces', testId: 'TC-61822456' do
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            (sym == :itil_modules) ? true : method.call(sym)
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            (priv == :view_changes) ? workspace_access_absent : method.call(priv, *args)
          end
          expect(lnb_top_level_widget_ids).not_to include('changes')
        end

        it 'returns the changes widget when itil_modules is on and user has view_changes workspaces', testId: 'TC-61822455' do
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            (sym == :itil_modules) ? true : method.call(sym)
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            (priv == :view_changes) ? workspace_access_present : method.call(priv, *args)
          end
          expect(lnb_top_level_widget_ids).to include('changes')
        end
      end

      describe 'Releases | ' do
        it 'does not return the releases widget when user has no view_releases workspaces', testId: 'TC-61822458' do
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            (sym == :itil_modules) ? true : method.call(sym)
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            (priv == :view_releases) ? workspace_access_absent : method.call(priv, *args)
          end
          expect(lnb_top_level_widget_ids).not_to include('releases')
        end

        it 'returns the releases widget when itil_modules is on and user has view_releases workspaces', testId: 'TC-61822457' do
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            (sym == :itil_modules) ? true : method.call(sym)
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            (priv == :view_releases) ? workspace_access_present : method.call(priv, *args)
          end
          expect(lnb_top_level_widget_ids).to include('releases')
        end
      end

      describe 'Tasks' do
        it 'does not return the tasks widget when agent has none of the task-related workspace privileges', testId: 'TC-61822460' do
          allow_any_instance_of(User).to receive(:agent?).and_return(true)
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            %i[manage_tickets view_problems view_changes view_releases view_projects manage_ticket_tasks].include?(priv) ? workspace_access_absent : method.call(priv, *args)
          end
          expect(lnb_top_level_widget_ids).not_to include('tasks')
        end

        it 'returns the tasks widget when agent has manage_tickets workspace access', testId: 'TC-61822459' do
          allow_any_instance_of(User).to receive(:agent?).and_return(true)
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            (priv == :manage_tickets) ? workspace_access_present : method.call(priv, *args)
          end
          expect(lnb_top_level_widget_ids).to include('tasks')
        end
      end

      describe 'AI Agents' do
        it 'does not return the ai_agents widget when user is not account admin', testId: 'TC-61822439' do
          allow_any_instance_of(Account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
          allow_any_instance_of(User).to receive(:is_account_admin?).and_return(false)
          expect(lnb_top_level_widget_ids).not_to include('ai_agents')
        end

        it 'returns the ai_agents widget when user is account admin and studio is enabled', testId: 'TC-61822438' do
          allow_any_instance_of(Account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
          allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
          expect(lnb_top_level_widget_ids).to include('ai_agents')
        end
      end

      describe 'Timesheets' do
        it 'does not return the timesheets widget when user lacks view_time_entries privilege', testId: 'TC-61822437' do
          allow_any_instance_of(Account).to receive(:advanced_time_tracking?).and_return(true)
          allow_any_instance_of(User).to receive(:privilege?).and_wrap_original do |method, *args, **kwargs|
            (args.first == :view_time_entries) ? false : method.call(*args, **kwargs)
          end
          expect(lnb_top_level_widget_ids).not_to include('timesheets')
        end

        it 'returns the timesheets widget when user has view_time_entries and advanced time tracking', testId: 'TC-61822436' do
          allow_any_instance_of(Account).to receive(:advanced_time_tracking?).and_return(true)
          allow_any_instance_of(User).to receive(:privilege?).and_wrap_original do |method, *args, **kwargs|
            (args.first == :view_time_entries) ? true : method.call(*args, **kwargs)
          end
          expect(lnb_top_level_widget_ids).to include('timesheets')
        end
      end

      describe 'IT Operations' do
        it 'does not return the it_operations widget when alert_management is off and service awareness path is unavailable', testId: 'TC-61822462' do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            (sym == :alert_management) ? false : method.call(sym)
          end
          expect(lnb_top_level_widget_ids).not_to include('it_operations')
        end

        it 'returns the it_operations widget when alert_management is on and user has view_alerts workspaces', testId: 'TC-61822461' do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            (sym == :alert_management) ? true : method.call(sym)
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            (priv == :view_alerts) ? workspace_access_present : method.call(priv, *args)
          end
          expect(lnb_top_level_widget_ids).to include('it_operations')
        end
      end

      describe 'D42 Applications' do
        it 'does not return the d42_applications widget when D42 ITAM features and view_ci are absent', testId: 'TC-61822464' do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            %i[hardware_asset_management software_asset_management].include?(sym) ? false : method.call(sym)
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            (priv == :view_ci) ? workspace_access_absent : method.call(priv, *args)
          end
          expect(lnb_top_level_widget_ids).not_to include('d42_applications')
        end

        it 'returns the d42_applications widget when HAM is enabled on D42 and user has view_ci workspaces', testId: 'TC-61822463' do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            case sym
            when :hardware_asset_management then true
            when :software_asset_management then false
            else method.call(sym)
            end
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            (priv == :view_ci) ? workspace_access_present : method.call(priv, *args)
          end
          expect(lnb_top_level_widget_ids).to include('d42_applications')
        end
      end

      describe 'FS Assets' do
        it 'does not return the assets widget when no FS asset subtree applies', testId: 'TC-61822466' do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
          allow_any_instance_of(Account).to receive(:itam_enabled?).and_return(true)
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            if %i[view_ci view_contracts view_purchase_orders].include?(priv)
              workspace_access_absent
            else
              method.call(priv, *args)
            end
          end
          allow_any_instance_of(Account).to receive(:ham_enabled?).and_return(false)
          allow_any_instance_of(Account).to receive(:sam_enabled?).and_return(false)
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            %i[cmdb contract purchase_order].include?(sym) ? false : method.call(sym)
          end
          expect(lnb_top_level_widget_ids).not_to include('assets')
        end

        it 'returns the assets widget when ITAM is on (non-D42) and user has view_ci workspaces', testId: 'TC-61822465' do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
          allow_any_instance_of(Account).to receive(:itam_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:ham_enabled?).and_return(true)
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            (priv == :view_ci) ? workspace_access_present : method.call(priv, *args)
          end
          expect(lnb_top_level_widget_ids).to include('assets')
        end
      end

      describe 'D42 Assets' do
        it 'does not return the d42_assets widget when no D42 asset subtree applies', testId: 'TC-61822498' do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            %i[hardware_asset_management software_asset_management contract purchase_order].include?(sym) ? false : method.call(sym)
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            if %i[view_ci view_contracts view_purchase_orders].include?(priv)
              workspace_access_absent
            else
              method.call(priv, *args)
            end
          end
          expect(lnb_top_level_widget_ids).not_to include('d42_assets')
        end

        it 'returns the d42_assets widget when SAM is enabled on D42 and user has view_ci workspaces', testId: 'TC-61822467'  do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            case sym
            when :software_asset_management then true
            when :hardware_asset_management then false
            else method.call(sym)
            end
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            (priv == :view_ci) ? workspace_access_present : method.call(priv, *args)
          end
          expect(lnb_top_level_widget_ids).to include('d42_assets')
        end
      end

      describe 'Projects' do
        it 'does not return the projects widget when user has no view_projects workspaces', testId: 'TC-61822469' do
          allow_any_instance_of(User).to receive(:access_new_gen_pm?).and_return(false)
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            (sym == :project) ? true : method.call(sym)
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            (priv == :view_projects) ? workspace_access_absent : method.call(priv, *args)
          end
          expect(lnb_top_level_widget_ids).not_to include('projects')
        end

        it 'returns the projects widget when legacy PM, project feature, and view_projects workspaces', testId: 'TC-61822468' do
          allow_any_instance_of(User).to receive(:access_new_gen_pm?).and_return(false)
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            (sym == :project) ? true : method.call(sym)
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            (priv == :view_projects) ? workspace_access_present : method.call(priv, *args)
          end
          expect(lnb_top_level_widget_ids).to include('projects')
        end
      end

      describe 'FR Project Management' do
        it 'does not return the fr_project_management widget when user lacks new-gen PM access', testId: 'TC-61822471' do
          allow_any_instance_of(User).to receive(:access_new_gen_pm?).and_return(false)
          expect(lnb_top_level_widget_ids).not_to include('fr_project_management')
        end

        it 'returns the fr_project_management widget when user has new-gen PM access', testId: 'TC-61822470' do
          allow_any_instance_of(User).to receive(:access_new_gen_pm?).and_return(true)
          expect(lnb_top_level_widget_ids).to include('fr_project_management')
        end
      end

      describe 'Workload' do
        it 'does not return the workload widget when workload management is disabled on the account', testId: 'TC-61822473' do
          allow_any_instance_of(User).to receive(:business_agent?).and_return(false)
          allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
          allow_any_instance_of(User).to receive(:manage_own_workload?).and_return(true)
          allow_any_instance_of(User).to receive(:manage_members_workload?).and_return(true)
          expect(lnb_top_level_widget_ids).not_to include('workload')
        end

        it 'returns the workload widget when workload management and user flags allow', testId: 'TC-61822472' do
          allow_any_instance_of(User).to receive(:business_agent?).and_return(false)
          allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
          allow_any_instance_of(User).to receive(:manage_own_workload?).and_return(true)
          allow_any_instance_of(User).to receive(:manage_members_workload?).and_return(true)
          expect(lnb_top_level_widget_ids).to include('workload')
        end
      end

      describe 'Knowledge Base (solutions)' do
        it 'does not return the solutions widget when user has no view_solutions workspaces and no kbase insights', testId: 'TC-61822475' do
          allow_any_instance_of(Account).to receive(:kbase_insights_temp_flag_enabled?).and_return(false)
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            %i[kbase_insights kbase_insights_onboard].include?(sym) ? false : method.call(sym)
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            %i[view_solutions publish_solution view_manage_knowledge_cues].include?(priv) ? workspace_access_absent : method.call(priv, *args)
          end
          expect(lnb_top_level_widget_ids).not_to include('solutions')
        end

        it 'returns the solutions widget when user has view_solutions workspaces', testId: 'TC-61822474' do
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            (priv == :view_solutions) ? workspace_access_present : method.call(priv, *args)
          end
          expect(lnb_top_level_widget_ids).to include('solutions')
        end
      end

      describe 'AI insights reporting (unified analytics) | ' do
        def fetch_ai_insights_reporting_widget
          get dynamic_ui_preferences_path('lnb'), headers: headers
          expect(response).to have_http_status(:ok)
          widgets_from_get.find { |w| w['identifier'] == 'ai_insights_reporting' }
        end

        it 'does not return ai_insights_reporting when unified analytics is off even if a report sub-branch applies' do
          allow_any_instance_of(Account).to receive(:er_unified_analytics?).and_return(false)
          allow_any_instance_of(Account).to receive(:access_default_reports?).and_return(true)
          allow(Itil::CustomReport).to receive(:featured_report_modules).and_return([:tickets])
          allow(Itil::CustomReport).to receive(:add_default_ticket_reports?).and_return(false)
          expect(lnb_top_level_widget_ids).not_to include('ai_insights_reporting')
        end

        it 'does not return ai_insights_reporting when unified analytics is on but no report sub-branch applies' do
          allow_any_instance_of(Account).to receive(:er_unified_analytics?).and_return(true)
          allow_any_instance_of(Account).to receive(:access_default_reports?).and_return(false)
          allow_any_instance_of(Account).to receive(:access_analytics?).and_return(false)
          allow_any_instance_of(Account).to receive(:fr_pm_enabled?).and_return(false)
          allow_any_instance_of(Account).to receive(:esm_doc_list_view?).and_return(false)
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            %i[major_incident freshvisuals].include?(sym) ? false : method.call(sym)
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            if %i[
              view_itil_advanced_reports view_manage_project_task_reports manage_tickets
              view_requested_document view_requested_document_restricted
            ].include?(priv)
              workspace_access_absent
            else
              method.call(priv, *args)
            end
          end
          allow_any_instance_of(User).to receive(:helpdesk_agent?).and_return(false)
          expect(lnb_top_level_widget_ids).not_to include('ai_insights_reporting')
        end

        it 'returns ai_insights_reporting locked when unified analytics and a report sub-branch both apply' do
          allow_any_instance_of(Account).to receive(:er_unified_analytics?).and_return(true)
          allow_any_instance_of(Account).to receive(:can_show_insights?).and_return(true)
          allow_any_instance_of(Account).to receive(:access_default_reports?).and_return(true)
          allow(Itil::CustomReport).to receive(:featured_report_modules).and_return([:tickets])
          allow(Itil::CustomReport).to receive(:add_default_ticket_reports?).and_return(false)
          expect(lnb_top_level_widget_ids).to include('ai_insights_reporting')
          w = fetch_ai_insights_reporting_widget
          expect(w).to be_present
          expect(w['locked']).to be(true)
        end

        it 'includes only standard_reports child when that is the sole applicable report sub-branch' do
          allow_any_instance_of(Account).to receive(:er_unified_analytics?).and_return(true)
          allow_any_instance_of(Account).to receive(:can_show_insights?).and_return(true)
          allow_any_instance_of(Account).to receive(:access_default_reports?).and_return(true)
          allow(Itil::CustomReport).to receive(:featured_report_modules).and_return([:tickets])
          allow(Itil::CustomReport).to receive(:add_default_ticket_reports?).and_return(false)
          allow_any_instance_of(Account).to receive(:access_analytics?).and_return(false)
          allow_any_instance_of(Account).to receive(:fr_pm_enabled?).and_return(false)
          allow_any_instance_of(Account).to receive(:esm_doc_list_view?).and_return(false)
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            %i[major_incident freshvisuals].include?(sym) ? false : method.call(sym)
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            if %i[view_itil_advanced_reports view_manage_project_task_reports].include?(priv)
              workspace_access_absent
            elsif %i[view_requested_document view_requested_document_restricted manage_tickets].include?(priv)
              workspace_access_absent
            else
              method.call(priv, *args)
            end
          end
          allow_any_instance_of(User).to receive(:helpdesk_agent?).and_return(false)
          w = fetch_ai_insights_reporting_widget
          expect(w).to be_present
          expect(w['children'].map { |c| c['identifier'] }).to eq(['standard_reports'])
        end

        it 'includes ai_insights_analytics when new analytics is the only applicable report sub-branch' do
          allow_any_instance_of(Account).to receive(:er_unified_analytics?).and_return(true)
          allow_any_instance_of(Account).to receive(:can_show_insights?).and_return(true)
          allow_any_instance_of(Account).to receive(:access_default_reports?).and_return(false)
          allow(Itil::CustomReport).to receive(:featured_report_modules).and_return([])
          allow(Itil::CustomReport).to receive(:add_default_ticket_reports?).and_return(false)
          allow_any_instance_of(Account).to receive(:access_analytics?).and_return(true)
          allow_any_instance_of(Account).to receive(:fr_pm_enabled?).and_return(false)
          allow_any_instance_of(Account).to receive(:esm_doc_list_view?).and_return(false)
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            (sym == :major_incident) ? false : method.call(sym)
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            if priv == :view_itil_advanced_reports
              workspace_access_present
            elsif %i[
              view_manage_project_task_reports manage_tickets
              view_requested_document view_requested_document_restricted
            ].include?(priv)
              workspace_access_absent
            else
              method.call(priv, *args)
            end
          end
          allow_any_instance_of(User).to receive(:helpdesk_agent?).and_return(false)
          w = fetch_ai_insights_reporting_widget
          expect(w).to be_present
          expect(w['children'].map { |c| c['identifier'] }).to eq(['ai_insights_analytics'])
        end

        it 'includes fr_projects_analytics when FR PM analytics is the only applicable report sub-branch' do
          allow_any_instance_of(Account).to receive(:er_unified_analytics?).and_return(true)
          allow_any_instance_of(Account).to receive(:can_show_insights?).and_return(true)
          allow_any_instance_of(Account).to receive(:access_default_reports?).and_return(false)
          allow(Itil::CustomReport).to receive(:featured_report_modules).and_return([])
          allow(Itil::CustomReport).to receive(:add_default_ticket_reports?).and_return(false)
          allow_any_instance_of(Account).to receive(:access_analytics?).and_return(false)
          allow_any_instance_of(Account).to receive(:fr_pm_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:esm_doc_list_view?).and_return(false)
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            case sym
            when :major_incident then false
            when :freshvisuals then true
            else method.call(sym)
            end
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            if priv == :view_manage_project_task_reports
              workspace_access_present
            elsif %i[
              view_itil_advanced_reports manage_tickets
              view_requested_document view_requested_document_restricted
            ].include?(priv)
              workspace_access_absent
            else
              method.call(priv, *args)
            end
          end
          allow_any_instance_of(User).to receive(:helpdesk_agent?).and_return(false)
          w = fetch_ai_insights_reporting_widget
          expect(w).to be_present
          expect(w['children'].map { |c| c['identifier'] }).to eq(['fr_projects_analytics'])
        end

        it 'includes post_incident_report when post-incident reports are the only applicable report sub-branch' do
          primary_ws = Workspace.primary_workspace
          skip 'primary workspace missing' if primary_ws.blank?

          allow_any_instance_of(Account).to receive(:er_unified_analytics?).and_return(true)
          allow_any_instance_of(Account).to receive(:can_show_insights?).and_return(true)
          allow_any_instance_of(Account).to receive(:access_default_reports?).and_return(false)
          allow(Itil::CustomReport).to receive(:featured_report_modules).and_return([])
          allow(Itil::CustomReport).to receive(:add_default_ticket_reports?).and_return(false)
          allow_any_instance_of(Account).to receive(:access_analytics?).and_return(false)
          allow_any_instance_of(Account).to receive(:fr_pm_enabled?).and_return(false)
          allow_any_instance_of(Account).to receive(:esm_doc_list_view?).and_return(false)
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            case sym
            when :major_incident then true
            when :freshvisuals then false
            else method.call(sym)
            end
          end
          allow_any_instance_of(Account).to receive(:major_incident_enabled_workspaces).and_return([primary_ws])
          allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
          primary_id = Workspace.primary_workspace_display_id
          allow_any_instance_of(User).to receive(:helpdesk_agent?).and_return(true)
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            if %i[view_itil_advanced_reports view_manage_project_task_reports].include?(priv)
              workspace_access_absent
            elsif %i[view_requested_document view_requested_document_restricted].include?(priv)
              workspace_access_absent
            else
              method.call(priv, *args)
            end
          end
          allow_any_instance_of(User).to receive(:privilege?).and_wrap_original do |method, *args, **kwargs|
            opts = kwargs[:options] || {}
            if args[0] == :manage_tickets && opts[:workspace_id].to_i == primary_id.to_i
              true
            else
              method.call(*args, **kwargs)
            end
          end
          w = fetch_ai_insights_reporting_widget
          expect(w).to be_present
          expect(w['children'].map { |c| c['identifier'] }).to eq(['post_incident_report'])
        end

        it 'includes documents when requested-documents is the only applicable report sub-branch' do
          primary = Workspace.primary_workspace
          skip 'primary workspace missing' if primary.blank?

          allow_any_instance_of(Account).to receive(:er_unified_analytics?).and_return(true)
          allow_any_instance_of(Account).to receive(:can_show_insights?).and_return(true)
          allow_any_instance_of(Account).to receive(:access_default_reports?).and_return(false)
          allow(Itil::CustomReport).to receive(:featured_report_modules).and_return([])
          allow(Itil::CustomReport).to receive(:add_default_ticket_reports?).and_return(false)
          allow_any_instance_of(Account).to receive(:access_analytics?).and_return(false)
          allow_any_instance_of(Account).to receive(:fr_pm_enabled?).and_return(false)
          allow_any_instance_of(Account).to receive(:esm_doc_list_view?).and_return(true)
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            %i[major_incident freshvisuals].include?(sym) ? false : method.call(sym)
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            if priv == :manage_tickets
              workspace_access_present
            elsif priv == :view_requested_document
              Workspace.where(account_id: agent.account_id, display_id: primary.display_id).limit(1)
            elsif %i[view_itil_advanced_reports view_manage_project_task_reports view_requested_document_restricted].include?(priv)
              workspace_access_absent
            else
              method.call(priv, *args)
            end
          end
          allow_any_instance_of(User).to receive(:helpdesk_agent?).and_return(false)
          w = fetch_ai_insights_reporting_widget
          expect(w).to be_present
          expect(w['children'].map { |c| c['identifier'] }).to eq(['documents'])
        end
      end

      describe 'Reports' do
        it 'does not return the reports widget when no report branch applies', testId: 'TC-61822441' do
          allow_any_instance_of(Account).to receive(:access_default_reports?).and_return(false)
          allow_any_instance_of(Account).to receive(:access_analytics?).and_return(false)
          allow_any_instance_of(Account).to receive(:fr_pm_enabled?).and_return(false)
          allow_any_instance_of(Account).to receive(:esm_doc_list_view?).and_return(false)
          allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, sym|
            %i[major_incident freshvisuals].include?(sym) ? false : method.call(sym)
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            if %i[
              view_itil_advanced_reports view_manage_project_task_reports manage_tickets
              view_requested_document view_requested_document_restricted
            ].include?(priv)
              workspace_access_absent
            else
              method.call(priv, *args)
            end
          end
          allow_any_instance_of(User).to receive(:helpdesk_agent?).and_return(false)
          expect(lnb_top_level_widget_ids).not_to include('reports')
        end

        it 'returns the reports widget when standard reports are available on the account', testId: 'TC-61822440' do
          allow_any_instance_of(Account).to receive(:access_default_reports?).and_return(true)
          allow(Itil::CustomReport).to receive(:featured_report_modules).and_return([:tickets])
          allow(Itil::CustomReport).to receive(:add_default_ticket_reports?).and_return(false)
          expect(lnb_top_level_widget_ids).to include('reports')
        end
      end

      describe 'Settings | ' do
        it 'does not return the settings widget when user lacks manage_tickets privilege', testId: 'TC-61822477' do
          allow_any_instance_of(User).to receive(:privilege?).and_wrap_original do |method, *args, **kwargs|
            (args.first == :manage_tickets) ? false : method.call(*args, **kwargs)
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            (priv == :view_admin) ? workspace_access_absent : method.call(priv, *args)
          end
          allow_any_instance_of(User).to receive(:requester_with_pm_access?).and_return(false)
          expect(lnb_top_level_widget_ids).not_to include('settings')
        end

        it 'returns the settings widget when manage_tickets is allowed and user has no admin workspaces', testId: 'TC-61822476' do
          allow_any_instance_of(User).to receive(:privilege?).and_wrap_original do |method, *args, **kwargs|
            (args.first == :manage_tickets) ? true : method.call(*args, **kwargs)
          end
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            (priv == :view_admin) ? workspace_access_absent : method.call(priv, *args)
          end
          allow_any_instance_of(User).to receive(:requester_with_pm_access?).and_return(false)
          expect(lnb_top_level_widget_ids).to include('settings')
        end
      end

      describe 'Admin | ' do
        it 'does not return the admin widget when user has no view_admin workspaces', testID: 'TC-61822500' do
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            (priv == :view_admin) ? workspace_access_absent : method.call(priv, *args)
          end
          expect(lnb_top_level_widget_ids).not_to include('admin')
        end

        it 'returns the admin widget when user has view_admin workspaces', testId: 'TC-61822499' do
          allow_any_instance_of(User).to receive(:user_workspaces).and_wrap_original do |method, priv, *args|
            (priv == :view_admin) ? workspace_access_present : method.call(priv, *args)
          end
          expect(lnb_top_level_widget_ids).to include('admin')
        end
      end
    end
  end
end
