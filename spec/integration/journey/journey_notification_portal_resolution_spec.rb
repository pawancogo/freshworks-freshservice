# frozen_string_literal: true

require_relative '../../integration_spec_helper'
require_relative '../../support/mock_smtp'

JRN_TASK_ASSIGNED = Itil::EmailNotificationConstants::JRN_TASK_ASSINED
JRN_JOURNEY_OWNER_ASSIGNED = Itil::EmailNotificationConstants::JRN_ASSIGNED_TO_OWNER
JRN_TASK_STATUS_CHANGED = Itil::EmailNotificationConstants::JRN_TASK_STATUS_CHANGED

# Integration: POST /api/channel/employee_journeys/notification/send — portal / URL resolution for
# journey task (JRN_TASK_ASSINED), task status (JRN_TASK_STATUS_CHANGED), and journey owner
# (JRN_ASSIGNED_TO_OWNER) emails; plus GET journey request headers on an alternate portal host.
#
# TestRail: TC-61819332, TC-61819331, TC-61819040, TC-61819021, TC-61819019, TC-61819018, TC-61819010,
# TC-61819009, TC-61819008, TC-61819007.
RSpec.describe 'Journey notification portal URL resolution', type: :request do
  include IntegrationTestHelpers
  include UsersHelper
  include PortalApiHelpers
  include GroupsTestHelper

  let(:notification_path) { '/api/channel/employee_journeys/notification/send' }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => auth_token
    }
  end

  before_all do
    @account = make_account_current
    host! @account.full_domain
  end

  def unique_portal_host(prefix)
    "#{prefix}-#{SecureRandom.hex(4)}.example.test"
  end

  def purge_portal_workspace_mappings!(*workspace_display_ids)
    WorkspaceSharedSetting.where(
      account_id: @account.id,
      workspace_id: Array(workspace_display_ids).flatten.uniq,
      setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal]
    ).delete_all
  end

  def map_portal_to_workspace!(workspace:, portal:, created_by_id:)
    WorkspaceSharedSetting.create!(
      account_id: @account.id,
      workspace_id: workspace.display_id,
      setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
      setting_id: portal.id,
      created_by: created_by_id
    )
  end

  def map_portals_to_workspace!(workspace:, portals:, created_by_id:)
    portals.each { |p| map_portal_to_workspace!(workspace: workspace, portal: p, created_by_id: created_by_id) }
  end

  def clear_workspace_portal_cache!(workspace)
    workspace.reload
    workspace.instance_variable_set(:@portal_ids_with_global_mapping, nil)
  end

  def remove_workspace_portal_mappings!(workspace, portals)
    WorkspaceSharedSetting.where(
      account_id: @account.id,
      workspace_id: workspace.display_id,
      setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
      setting_id: portals.map(&:id)
    ).delete_all
    clear_workspace_portal_cache!(workspace)
  end

  def create_test_portal!(portal_url:, name:)
    Portal.create!(
      name: name,
      account_id: @account.id,
      portal_url: portal_url,
      main_portal: false,
      ssl_enabled: false,
      language: 'en'
    )
  end

  def force_portal_login_specific!(*portals)
    portals.flatten.each do |portal|
      Portal::LoginConfig.where(account_id: @account.id, portal_id: portal.id)
        .update_all(login_type: Portal::LoginConfig.login_types[:specific])
    end
  end

  # Support routes use .../tasks/:display_id/task (trailing :type).
  def journey_agent_task_url(host:, journey_display_id:, task_display_id:)
    "#{@account.url_protocol}://#{host}/support/journeys/requests/#{journey_display_id}/tasks/#{task_display_id}/task"
  end

  def journey_guest_task_url(host:, journey_display_id:, task_display_id:)
    "#{@account.url_protocol}://#{host}/support/guests/journeys/requests/#{journey_display_id}/tasks/#{task_display_id}/task"
  end

  def journey_owner_agent_portal_url(host:, journey_display_id:)
    "#{@account.url_protocol}://#{host}/a/journeys/requests/#{journey_display_id}"
  end

  def global_journey_email_notification(notification_type)
    gw = @account.global_workspace_from_cache
    Itil::EmailNotification.find_by(
      account_id: @account.id,
      workspace_id: gw.display_id,
      notification_type: notification_type
    )
  end

  def ensure_task_assigned_template_links_task_url!
    en = global_journey_email_notification(JRN_TASK_ASSIGNED)
    return unless en

    en.update_columns(
      agent_notification: true,
      requester_notification: false,
      agent_subject_template: 'Task assigned {{task.id}}',
      agent_template: '<p>Task link: <a href="{{task.url}}">{{task.title}}</a></p>'
    )
  end

  def ensure_journey_owner_assigned_template_links_agent_portal_url!
    en = global_journey_email_notification(JRN_JOURNEY_OWNER_ASSIGNED)
    return unless en

    en.update_columns(
      agent_notification: true,
      requester_notification: false,
      agent_subject_template: 'JR assigned {{journey.id}}',
      agent_template: '<p>Owner portal link: {{journey.agent_portal_url}}</p>'
    )
  end

  def ensure_task_status_changed_template_links_task_url!
    en = global_journey_email_notification(JRN_TASK_STATUS_CHANGED)
    return unless en

    en.update_columns(
      agent_notification: true,
      requester_notification: false,
      agent_subject_template: 'Task status {{task.id}}',
      agent_template: '<p>Task link: <a href="{{task.url}}">{{task.title}}</a></p>'
    )
  end

  def build_journey_record(display_id:, workspace:, requester:, owner:)
    jr = ::Journey.new(
      id: display_id,
      display_id: display_id,
      account_id: @account.id,
      title: 'Portal resolution JR',
      owner_id: owner.id,
      requester_id: requester.id,
      requested_for_id: requester.id,
      workspace_id: workspace.display_id,
      human_display_id: "JR-#{display_id}",
      status: 'open'
    )
    allow(jr).to receive(:reply_email_config).and_return(@account.primary_email_config)
    jr
  end

  def stub_journey_build!(journey_record, taskable_id:)
    allow(::Journey).to receive(:build).with([taskable_id]).and_return([journey_record])
    allow(::Journey).to receive(:build).with([taskable_id.to_s]).and_return([journey_record])
  end

  def stub_fetch_journey_requests!(journey_record, display_id:)
    allow(Journeys::ApiHelper).to receive(:fetch_journey_requests)
      .with(display_id.to_s, false)
      .and_return([journey_record])
  end

  def create_journey_it_task!(journey_display_id:, journey_record:, owner:, requester:, workspace:)
    allow_any_instance_of(Itil::ItTask).to receive(:push_to_central_v2).and_return(true)
    stub_journey_build!(journey_record, taskable_id: journey_display_id)

    FactoryBot.create(:itil_task,
      account_id: @account.id,
      taskable_type: 'Journey',
      taskable_id: journey_display_id,
      taskable_display_id: journey_display_id,
      owner: owner,
      user_id: requester.id,
      workspace_id: workspace.display_id,
      title: 'Journey stakeholder task',
      description: 'integration',
      status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open])
  end

  def mail_body(mail)
    mail.html_part&.body&.to_s || mail.body.to_s
  end

  def post_notification!(type:, entity_type:, ids:)
    post(
      notification_path,
      params: { type: type, ids: ids.to_s, entity_type: entity_type }.to_json,
      headers: headers
    )
  end

  def post_jrn_task_assigned!(task_id)
    Sidekiq::Testing.inline! do
      post_notification!(type: JRN_TASK_ASSIGNED, entity_type: 'task', ids: task_id)
    end
    expect(response).to have_http_status(:accepted)
  end

  def post_jrn_journey_owner_assigned!(journey_display_id)
    Sidekiq::Testing.inline! do
      post_notification!(type: JRN_JOURNEY_OWNER_ASSIGNED, entity_type: 'journey_request', ids: journey_display_id)
    end
    expect(response).to have_http_status(:accepted)
  end

  def post_jrn_task_status_changed!(task_id)
    Sidekiq::Testing.inline! do
      post_notification!(type: JRN_TASK_STATUS_CHANGED, entity_type: 'task', ids: task_id)
    end
    expect(response).to have_http_status(:accepted)
  end

  # Alternate portal hostnames resolve to the account via ShardMapping in app code; mirror ensure_proper_fd_domain_spec.
  def stub_shard_lookup_for_alternate_host!(alternate_host)
    account = @account
    raise ArgumentError, 'Account required' if account.blank?

    shard = ShardMapping.find_by(account_id: account.id)
    raise 'ShardMapping missing for account' if shard.blank?

    alternate_host = alternate_host.to_s
    lookup = ShardMapping.method(:lookup_with_domain)
    allow(ShardMapping).to receive(:lookup_with_domain) do |raw_host|
      normalized = raw_host.to_s.split(':', 2).first
      if normalized.casecmp?(alternate_host)
        shard
      else
        lookup.call(normalized)
      end
    end

    host!(alternate_host)
  end

  def mail_html_for(email)
    mail = @mock_smtp.delivered_mails.find { |m| m.to&.include?(email) }
    expect(mail).to be_present
    mail_body(mail)
  end

  def smtp_capture_setup!
    @mock_smtp = MockSmtp.new
    allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
    @original_perform_deliveries = ActionMailer::Base.perform_deliveries
    ActionMailer::Base.perform_deliveries = true
  end

  def smtp_capture_teardown!
    @mock_smtp&.clear_mails
    ActionMailer::Base.perform_deliveries = @original_perform_deliveries if defined?(@original_perform_deliveries)
  end

  def enable_itsm_multi_portal_test_mode!
    make_account_current { setup_multiple_portals_account }
    host! @account.full_domain
  end

  def assign_user_portals!(user, portal_ids)
    UserPortalMapping.create!(account_id: @account.id, user_id: user.id, portal_ids: portal_ids)
    user.reload
  end

  def ensure_guest_user!(email:)
    guest = add_new_user(
      @account,
      user_role: User::USER_TYPE_CODE[:guest_user],
      email: email
    )
    guest_role = User::USER_TYPE_CODE[:guest_user]
    UserRole.create!(user_id: guest.id, role_id: guest_role) unless UserRole.exists?(user_id: guest.id, role_id: guest_role)
    guest.reload
    guest
  end

  describe 'POST /api/channel/employee_journeys/notification/send' do
    before do
      make_account_current
      teardown_multi_portal_itsm_account_setup!
      @agent = Account.current.users.find_by(email: 'sample@freshservice.com') ||
                Account.current.users.where(helpdesk_agent: true).first!
      enable_feature(:journeys)
      setup_portal_assumptions
      smtp_capture_setup!
    end

    after do
      smtp_capture_teardown!
      make_account_current do
        teardown_multi_portal_itsm_account_setup!
        disable_feature(:journeys)
      end
    end

    context 'when ITSM multi-portal is enabled (task stakeholder JRN_TASK_ASSINED)' do
      let(:workspace) { @account.workspaces.primary_workspace }
      let(:journey_display_id) { 90_000 + rand(500) }
      let(:initiator_host) { unique_portal_host('initiator-portal') }
      let(:stakeholder_only_host) { unique_portal_host('stakeholder-only') }
      let(:oldest_common_host) { unique_portal_host('oldest-common') }
      let(:newer_common_host) { unique_portal_host('newer-common') }

      before do
        enable_itsm_multi_portal_test_mode!
        purge_portal_workspace_mappings!(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, workspace.display_id)

        @portal_initiator = create_test_portal!(portal_url: initiator_host, name: "Initiator portal #{SecureRandom.hex(3)}")
        @portal_stakeholder_only = create_test_portal!(portal_url: stakeholder_only_host, name: "Stakeholder-only #{SecureRandom.hex(3)}")
        @portal_common_old = create_test_portal!(portal_url: oldest_common_host, name: "Common old #{SecureRandom.hex(3)}")
        @portal_common_new = create_test_portal!(portal_url: newer_common_host, name: "Common new #{SecureRandom.hex(3)}")

        @portal_common_old.update_column(:created_at, Time.zone.parse('2019-06-01'))
        @portal_common_new.update_column(:created_at, Time.zone.parse('2020-06-01'))

        map_portals_to_workspace!(
          workspace: workspace,
          portals: [@portal_initiator, @portal_stakeholder_only, @portal_common_old, @portal_common_new],
          created_by_id: @agent.id
        )
        clear_workspace_portal_cache!(workspace)

        @initiator = add_new_user(@account)
        @stakeholder = add_agent(@account, name: 'Stakeholder Agent')
        ensure_task_assigned_template_links_task_url!
        ensure_task_status_changed_template_links_task_url!
      end

      it 'TC-61819332: "Task assigned to stakeholder" email uses initiator URL logic (initiator ∩ stakeholder portal)', testID: 'TC-61819332' do
        assign_user_portals!(@initiator, [@portal_initiator.id])
        assign_user_portals!(@stakeholder, [@portal_initiator.id])
        remove_workspace_portal_mappings!(workspace, [@portal_common_old, @portal_common_new])

        journey = build_journey_record(display_id: journey_display_id, workspace: workspace, requester: @initiator, owner: @agent)
        task = create_journey_it_task!(
          journey_display_id: journey_display_id,
          journey_record: journey,
          owner: @stakeholder,
          requester: @initiator,
          workspace: workspace
        )

        post_jrn_task_assigned!(task.id)
        body = mail_html_for(@stakeholder.email)
        expect(body).to include(journey_agent_task_url(host: initiator_host, journey_display_id: journey_display_id, task_display_id: task.display_id))
      end

      it 'TC-61819019: stakeholder task URL uses the oldest portal when initiator and stakeholder share multiple accessible portals', testID: 'TC-61819019' do
        shared = [@portal_common_old.id, @portal_common_new.id]
        assign_user_portals!(@initiator, shared)
        assign_user_portals!(@stakeholder, shared)

        journey = build_journey_record(display_id: journey_display_id, workspace: workspace, requester: @initiator, owner: @agent)
        task = create_journey_it_task!(
          journey_display_id: journey_display_id,
          journey_record: journey,
          owner: @stakeholder,
          requester: @initiator,
          workspace: workspace
        )

        post_jrn_task_assigned!(task.id)
        body = mail_html_for(@stakeholder.email)
        expect(body).to include(journey_agent_task_url(host: oldest_common_host, journey_display_id: journey_display_id, task_display_id: task.display_id))
        expect(body).not_to include("://#{newer_common_host}/support/journeys/requests/#{journey_display_id}/tasks/#{task.display_id}/task")
      end

      it 'TC-61819018: stakeholder task URL uses the portal host when the stakeholder has a single accessible workspace portal (no initiator overlap)', testID: 'TC-61819018' do
        assign_user_portals!(@initiator, [@portal_initiator.id])
        assign_user_portals!(@stakeholder, [@portal_stakeholder_only.id])
        remove_workspace_portal_mappings!(workspace, [@portal_common_old, @portal_common_new])
        force_portal_login_specific!(@portal_initiator, @portal_stakeholder_only)
        @initiator.reload
        @stakeholder.reload

        journey = build_journey_record(display_id: journey_display_id, workspace: workspace, requester: @initiator, owner: @agent)
        task = create_journey_it_task!(
          journey_display_id: journey_display_id,
          journey_record: journey,
          owner: @stakeholder,
          requester: @initiator,
          workspace: workspace
        )

        post_jrn_task_assigned!(task.id)
        body = mail_html_for(@stakeholder.email)
        expect(body).to include(journey_agent_task_url(host: stakeholder_only_host, journey_display_id: journey_display_id, task_display_id: task.display_id))
      end

      it 'TC-61819007: "journey task status changed" email uses portal URL mapped to the journey request workspace (completed task)', testID: 'TC-61819007' do
        shared = [@portal_common_old.id, @portal_common_new.id]
        assign_user_portals!(@initiator, shared)
        assign_user_portals!(@stakeholder, shared)

        journey = build_journey_record(display_id: journey_display_id, workspace: workspace, requester: @initiator, owner: @agent)
        task = create_journey_it_task!(
          journey_display_id: journey_display_id,
          journey_record: journey,
          owner: @stakeholder,
          requester: @initiator,
          workspace: workspace
        )
        task.update_columns(status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])

        post_jrn_task_status_changed!(task.id)
        body = mail_html_for(@stakeholder.email)
        expect(body).to include(journey_agent_task_url(host: oldest_common_host, journey_display_id: journey_display_id, task_display_id: task.display_id))
        expect(body).not_to include("://#{newer_common_host}/support/journeys/requests/#{journey_display_id}/tasks/#{task.display_id}/task")
      end
    end

    context 'when ITSM multi-portal is enabled (journey owner JRN_ASSIGNED_TO_OWNER)' do
      let(:workspace) { @account.workspaces.primary_workspace }
      let(:journey_display_id) { 91_000 + rand(500) }
      let(:older_ws_host) { unique_portal_host('jr-owner-old') }
      let(:newer_ws_host) { unique_portal_host('jr-owner-new') }

      before do
        enable_itsm_multi_portal_test_mode!
        purge_portal_workspace_mappings!(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, workspace.display_id)

        @p_old = create_test_portal!(portal_url: older_ws_host, name: "Owner ws portal old #{SecureRandom.hex(3)}")
        @p_new = create_test_portal!(portal_url: newer_ws_host, name: "Owner ws portal new #{SecureRandom.hex(3)}")
        @p_old.update_column(:created_at, Time.zone.parse('2018-01-01'))
        @p_new.update_column(:created_at, Time.zone.parse('2021-01-01'))

        map_portals_to_workspace!(workspace: workspace, portals: [@p_old, @p_new], created_by_id: @agent.id)
        clear_workspace_portal_cache!(workspace)

        @jr_owner = add_agent(@account, name: 'Journey owner agent')
        @jr_requester = add_new_user(@account)
        ensure_journey_owner_assigned_template_links_agent_portal_url!
      end

      def expect_journey_owner_assigned_email_uses_oldest_workspace_portal!
        journey = build_journey_record(
          display_id: journey_display_id,
          workspace: workspace,
          requester: @jr_requester,
          owner: @jr_owner
        )
        stub_fetch_journey_requests!(journey, display_id: journey_display_id)

        post_jrn_journey_owner_assigned!(journey_display_id)
        body = mail_html_for(@jr_owner.email)
        expect(body).to include(journey_owner_agent_portal_url(host: older_ws_host, journey_display_id: journey_display_id))
        expect(body).not_to include("://#{newer_ws_host}/a/journeys/")
      end

      it 'TC-61819331: "Request assigned to owner" email is sent from the correct portal with owner URL (intersection / workspace mapping)', testID: 'TC-61819331' do
        expect_journey_owner_assigned_email_uses_oldest_workspace_portal!
      end

      it 'TC-61819008: journey request assignment notification contains the correct portal URL for the journey owner', testID: 'TC-61819008' do
        expect_journey_owner_assigned_email_uses_oldest_workspace_portal!
      end
    end

    context 'when the journey task owner is a guest user (JRN_TASK_ASSINED)' do
      let(:workspace) { @account.workspaces.primary_workspace }
      let(:journey_display_id) { 92_000 + rand(500) }
      let(:guest_portal_host) { unique_portal_host('guest-initiator') }

      before do
        enable_itsm_multi_portal_test_mode!
        purge_portal_workspace_mappings!(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, workspace.display_id)

        @guest_portal = create_test_portal!(portal_url: guest_portal_host, name: "Guest initiator portal #{SecureRandom.hex(3)}")
        map_portal_to_workspace!(workspace: workspace, portal: @guest_portal, created_by_id: @agent.id)
        clear_workspace_portal_cache!(workspace)

        @initiator = add_new_user(@account)
        assign_user_portals!(@initiator, [@guest_portal.id])

        @guest = ensure_guest_user!(email: "jr_guest_#{SecureRandom.hex(4)}@example.com")
        @guest.jrny_guest_user_info = { email: @guest.email, journey_request_id: journey_display_id.to_s }
        @guest.save!
        assign_user_portals!(@guest, [@guest_portal.id])

        ensure_task_assigned_template_links_task_url!
      end

      it 'TC-61819009: guest user task notification contains the portal URL derived from initiator accessible portals', testID: 'TC-61819009' do
        journey = build_journey_record(display_id: journey_display_id, workspace: workspace, requester: @initiator, owner: @agent)
        task = create_journey_it_task!(
          journey_display_id: journey_display_id,
          journey_record: journey,
          owner: @guest,
          requester: @initiator,
          workspace: workspace
        )

        post_jrn_task_assigned!(task.id)
        body = mail_html_for(@guest.email)
        expect(body).to include(journey_guest_task_url(host: guest_portal_host, journey_display_id: journey_display_id, task_display_id: task.display_id))
      end
    end

    context 'when guest task owner and initiator map to multiple workspace portals (JRN_TASK_ASSINED)' do
      let(:workspace) { @account.workspaces.primary_workspace }
      let(:journey_display_id) { 92_500 + rand(500) }
      let(:guest_multi_old_host) { unique_portal_host('guest-multi-old') }
      let(:guest_multi_new_host) { unique_portal_host('guest-multi-new') }

      before do
        enable_itsm_multi_portal_test_mode!
        purge_portal_workspace_mappings!(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, workspace.display_id)

        @guest_p_old = create_test_portal!(portal_url: guest_multi_old_host, name: "Guest multi old #{SecureRandom.hex(3)}")
        @guest_p_new = create_test_portal!(portal_url: guest_multi_new_host, name: "Guest multi new #{SecureRandom.hex(3)}")
        @guest_p_old.update_column(:created_at, Time.zone.parse('2017-01-01'))
        @guest_p_new.update_column(:created_at, Time.zone.parse('2022-01-01'))

        map_portals_to_workspace!(workspace: workspace, portals: [@guest_p_old, @guest_p_new], created_by_id: @agent.id)
        clear_workspace_portal_cache!(workspace)

        @initiator = add_new_user(@account)
        shared = [@guest_p_old.id, @guest_p_new.id]
        assign_user_portals!(@initiator, shared)

        @guest = ensure_guest_user!(email: "jr_guest_multi_#{SecureRandom.hex(4)}@example.com")
        @guest.jrny_guest_user_info = { email: @guest.email, journey_request_id: journey_display_id.to_s }
        @guest.save!
        assign_user_portals!(@guest, shared)

        ensure_task_assigned_template_links_task_url!
      end

      it 'TC-61819021: guest user task URL uses initiator portal resolution (oldest of multiple initiator-accessible portals)', testID: 'TC-61819021' do
        journey = build_journey_record(display_id: journey_display_id, workspace: workspace, requester: @initiator, owner: @agent)
        task = create_journey_it_task!(
          journey_display_id: journey_display_id,
          journey_record: journey,
          owner: @guest,
          requester: @initiator,
          workspace: workspace
        )

        post_jrn_task_assigned!(task.id)
        body = mail_html_for(@guest.email)
        expect(body).to include(journey_guest_task_url(host: guest_multi_old_host, journey_display_id: journey_display_id, task_display_id: task.display_id))
        expect(body).not_to include("://#{guest_multi_new_host}/support/guests/journeys/")
      end
    end

    context 'when the journey workspace portal mapping changes (JRN_TASK_ASSINED twice)' do
      let(:workspace_a) { @account.workspaces.primary_workspace }
      let(:workspace_b) do
        @account.workspaces.visible.where.not(display_id: workspace_a.display_id).first ||
          @account.workspaces.visible.second
      end
      let(:journey_display_id) { 93_000 + rand(500) }
      let(:host_a) { unique_portal_host('jr-ws-a') }
      let(:host_b) { unique_portal_host('jr-ws-b') }

      before do
        skip 'Secondary workspace required for workspace move scenario' if workspace_b.blank?

        enable_itsm_multi_portal_test_mode!
        purge_portal_workspace_mappings!(
          Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          workspace_a.display_id,
          workspace_b.display_id
        )

        @portal_a = create_test_portal!(portal_url: host_a, name: "JR move portal A #{SecureRandom.hex(3)}")
        @portal_b = create_test_portal!(portal_url: host_b, name: "JR move portal B #{SecureRandom.hex(3)}")
        map_portal_to_workspace!(workspace: workspace_a, portal: @portal_a, created_by_id: @agent.id)
        map_portal_to_workspace!(workspace: workspace_b, portal: @portal_b, created_by_id: @agent.id)
        clear_workspace_portal_cache!(workspace_a)
        clear_workspace_portal_cache!(workspace_b)

        @initiator = add_new_user(@account)
        @stakeholder = add_agent(@account, name: 'Move scenario agent')
        assign_user_portals!(@initiator, [@portal_a.id, @portal_b.id])
        assign_user_portals!(@stakeholder, [@portal_a.id, @portal_b.id])

        ensure_task_assigned_template_links_task_url!
      end

      it 'TC-61819010: task notification URL uses the new workspace portal after the journey request moves workspaces', testID: 'TC-61819010' do
        journey = build_journey_record(display_id: journey_display_id, workspace: workspace_a, requester: @initiator, owner: @agent)
        task = create_journey_it_task!(
          journey_display_id: journey_display_id,
          journey_record: journey,
          owner: @stakeholder,
          requester: @initiator,
          workspace: workspace_a
        )

        post_jrn_task_assigned!(task.id)
        expect(mail_html_for(@stakeholder.email)).to include(host_a)

        journey.workspace_id = workspace_b.display_id
        allow(journey).to receive(:workspace).and_return(workspace_b)
        stub_journey_build!(journey, taskable_id: journey_display_id)

        task.update_columns(workspace_id: workspace_b.display_id)
        task.reload
        clear_workspace_portal_cache!(workspace_b)

        @mock_smtp.clear_mails
        post_jrn_task_assigned!(task.id)

        body = mail_html_for(@stakeholder.email)
        expect(body).to include(host_b)
        expect(body).not_to include("://#{host_a}/support/journeys/")
      end
    end
  end

  describe 'GET /api/_/employee_journeys/requests/v2/headers (journey list config, alternate portal host)' do
    let(:private_headers) do
      {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT' => 'application/json',
        'HTTP_COOKIE' => generate_cookie(@agent)
      }
    end

    before do
      make_account_current
      teardown_multi_portal_itsm_account_setup!
      @agent = Account.current.users.find_by(email: 'sample@freshservice.com') ||
                Account.current.users.where(helpdesk_agent: true).first!
      enable_feature(:journeys)
      enable_flag(:esm_jr_contextual_fields)
      setup_portal_assumptions
    end

    after do
      make_account_current do
        teardown_multi_portal_itsm_account_setup!
        clear_flag(:esm_jr_contextual_fields)
        disable_feature(:journeys)
      end
    end

    it 'TC-61819040: journey request headers (list view config) succeed when Host is an alternate portal mapped to the journey workspace', testID: 'TC-61819040' do
      workspace = @account.workspaces.primary_workspace
      alternate_host = unique_portal_host('jr-config-alt')

      enable_itsm_multi_portal_test_mode!
      purge_portal_workspace_mappings!(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, workspace.display_id)

      alt_portal = create_test_portal!(portal_url: alternate_host, name: "JR alt config portal #{SecureRandom.hex(3)}")
      map_portal_to_workspace!(workspace: workspace, portal: alt_portal, created_by_id: @agent.id)
      clear_workspace_portal_cache!(workspace)

      stub_shard_lookup_for_alternate_host!(alternate_host)

      get "/api/_/employee_journeys/requests/v2/headers?workspace_id=#{workspace.display_id}",
          headers: private_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json).to have_key('headers')
      expect(json['headers']).to be_an(Array)
    end
  end
end
