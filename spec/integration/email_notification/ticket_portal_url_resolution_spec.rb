# frozen_string_literal: true

require_relative '../../integration_spec_helper'
require_relative '../../support/mock_smtp'

# Integration: portal URL resolution for ticket email notifications in a
# multi-portal ITSM (non-MSP) account, scoped to accounts where
# Account#multiple_portals_itsm_enabled? returns true.
#
# Verifies that {{ticket.url}} / {{ticket.public_url}} placeholders rendered
# from seeded notification templates resolve to the host + protocol of the
# portal returned by Email::PortalResolver for each resolution type. Also
# covers service-request approval mail ({{approval.portal_url}}) for
# task-fulfiller resolution vs workspace fallback (Ember admin PUT with
# +?format=widget+ + Basic + cookie for templates, POST /api/v2/tickets +
# POST /api/_/tickets/:id/approvals — no notifier/factory).
#
# Setup contract:
#   - Portals are created/updated via the real HTTP API
#     (POST/PUT /api/_/portals). UserPortalMapping sync workers run inline.
#   - Email::PortalResolver runs live against the real Portal / LoginConfig /
#     UserPortalMapping rows. No resolver stubbing.
#   - Only system boundaries are faked: FreshID gRPC, SSL provisioning, Kairos
#     (via PortalApiHelpers#setup_portal_assumptions); SMTP via MockSmtp.
#   - Deterministic oldest-wins ordering is enforced by backdating each
#     portal's created_at via update_column.
# Portal creation is limited to TRIAL_ACCOUNT_MAX_PORTALS (3) **including** the
# default portal while the account is on trial. Several examples add two or
# three extra portals; use +with_subscription_active_for_portal_limits+ so
# +portal_creation_limit+ follows +max_workspaces_limit+ (see PortalsValidationMethods).
RSpec.describe 'Ticket email notification portal URL resolution', type: :request do
  include IntegrationTestHelpers
  include UsersHelper
  include GroupHelper
  include TicketHelper
  include ConversationHelperMethods

  let(:user)    { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { { 'Content-Type' => 'application/json', 'Accept' => 'application/json' } }
  let(:account) { Account.current }

  around do |example|
    with_subscription_active_for_portal_limits(headers: headers) do
      example.run
    end
  end

  before_all do
    make_account_current do |account|
      setup_multiple_portals_account
      # Backfill Portal::LoginConfig for any portal that pre-existed the
      # create_portal_login_configs migration. Newer portals get this row from
      # Portal#add_default_login_config (after_save), but the seeded main
      # portal was created before that callback existed. Without backfill,
      # UserPortalSyncWorker (triggered by a portal-restrict API call)
      # iterates Portal.all and crashes on nil.login_config.
      account.portals.each do |portal|
        next if Portal::LoginConfig.exists?(portal_id: portal.id, account_id: account.id)

        Portal::LoginConfig.create!(
          portal_id: portal.id,
          account_id: account.id,
          login_type: Portal::LoginConfig::DEFAULT_LOGIN_TYPE
        )
      end
    end
  end

  before do
    setup_portal_assumptions
    # whitelisted_ip is DB-backed and not relevant to URL resolution.
    allow_any_instance_of(Portal).to receive(:whitelisted_ip).and_return(nil)
    make_account_current
    @account = Account.current
    host! @account.full_domain
    @agent = @account.users.find_by(email: 'sample@freshservice.com') ||
             @account.users.where(helpdesk_agent: true).first!
    @ws1 = @account.workspaces.primary_workspace
    @ws1&.make_current
  end

  after do
    smtp_capture_teardown!
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  def unique_portal_host(prefix)
    "#{prefix}-#{SecureRandom.hex(4)}.example.test"
  end

  # Rack::Test resets Account.current / Workspace.current at the end of every
  # HTTP request. User/ticket helpers downstream rely on Account.current.mode
  # in WorkspaceStrategies::Helpers, so reinstate the per-test context after
  # each API call.
  def restore_account_context!
    @account.make_current
    host! @account.full_domain
    @ws1&.make_current
  end

  # Create a non-primary workspace and ensure it has the email-related
  # dependencies (primary EmailConfig + seeded EmailNotification rows) needed
  # to drive the mailer end-to-end.
  def ensure_secondary_workspace!(name_prefix:, template: :legal)
    workspace = @account.workspaces.create!(
      name: "#{name_prefix}-#{SecureRandom.hex(3)}",
      account_id: @account.id,
      state: Workspace::WORKSPACE_STATE[:active],
      template_type: Workspace::TEMPLATE_TYPE[template]
    )
    seed_workspace_email_dependencies!(workspace, name_prefix: name_prefix)
    restore_account_context!
    workspace
  end

  # Workspace#populate_workspace_primary_email runs as after_create but uses
  # .save (no bang), so it silently no-ops on any validation hiccup, leaving
  # workspace.primary_email_config nil. That nil later crashes the mailer in
  # Workspace::Utils#default_friendly_email. Re-trigger it explicitly, seed
  # the EmailNotification rows the ticket/ITIL templates need, and fall back
  # to a validate:false save if both still leave primary_email_config nil.
  def seed_workspace_email_dependencies!(workspace, name_prefix:)
    Account.current ||= @account
    Workspace.current ||= workspace
    workspace.populate_workspace_primary_email if workspace.primary_email_config.blank?

    if workspace.email_notifications.empty?
      previous_seeding = Current.workspace_creation_seeding
      Current.workspace_creation_seeding = { workspace_id: workspace.display_id }
      SeedFu::PopulateSeed.populate(
        Workspace::WORKSPACE_PATHS,
        %w[10089w_email_notifications.rb 10090w_itil_email_notification.rb]
      )
      Current.workspace_creation_seeding = previous_seeding
    end

    workspace.reload
    return if workspace.primary_email_config.present?

    build_primary_email_config_for!(workspace, name_prefix: name_prefix)
    workspace.reload
  end

  def build_primary_email_config_for!(workspace, name_prefix:)
    email_address = "#{name_prefix}-#{workspace.display_id}@#{@account.full_domain}"
    config = workspace.email_configs.build(
      account_id: @account.id,
      workspace_id: workspace.display_id,
      to_email: email_address,
      reply_email: email_address,
      name: @account.name,
      active: true,
      primary_role: true
    )
    config.save(validate: false)
    config
  end

  # POST /api/_/portals, then backdate created_at so the resolver's
  # oldest-wins logic is deterministic relative to the seeded main portal.
  def create_portal_via_api_backdated!(host:, created_at:, workspaces: :all)
    payload =
      case workspaces
      when :all
        portal_payload_for_all_workspaces(
          portal_name: "Portal #{SecureRandom.hex(3)}",
          portal_url: host
        )
      else
        portal_payload_for_specific_workspaces(
          portal_name: "Portal #{SecureRandom.hex(3)}",
          portal_url: host,
          workspace_ids: Array(workspaces).map(&:display_id)
        )
      end
    create_portal_via_api(headers: headers, payload: payload)
    expect(response).to have_http_status(:created),
                        "Portal create failed: #{response.status} #{response.body}"
    portal_id = JSON.parse(response.body).dig('portal', 'id')
    portal = Portal.find(portal_id)
    portal.update_column(:created_at, created_at)
    restore_account_context!
    portal.reload
  end

  # PUT /api/_/portals/:id flipping the portal to login_type=:specific. Runs
  # inside Sidekiq::Testing.inline! so UserPortalMapping sync workers execute
  # synchronously and produce real UserPortalMapping.portal_ids rows.
  def restrict_portal_to_condition_via_api!(portal, configs)
    update_payload = {
      portal: {
        name: portal.name,
        mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL,
        workspace_display_ids: [Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID],
        login_config: {
          type: 'specific',
          configs: configs
        }
      }
    }
    # Fresh headers each call: the shared +let(:headers)+ hash is mutated by portal helpers;
    # reusing it across multiple PUTs can drop auth and yield 403 on later updates.
    portal_actor = @agent || user
    portal_put_headers = {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(portal_actor),
      'Authorization' => generate_authorization_header(portal_actor)
    }
    # Private +/api/_/portals+ resolves +api_current_user+ via cookie session only when
    # +er_server_side_session_mgmt?+ is false; when true, Heimdall is used and integration
    # tests have no headers — +private_api_user_check?+ fails with 403 access_denied.
    allow_any_instance_of(Account).to receive(:er_server_side_session_mgmt?).and_return(false)
    Sidekiq::Testing.inline! do
      update_portal_via_api(portal_id: portal.id, headers: portal_put_headers, payload: update_payload)
    end
    expect(response).to have_http_status(:ok),
                        "Portal update failed: #{response.status} #{response.body}"
    restore_account_context!
    portal.reload
  end

  # Login-config payload matching all users whose helpdesk_agent flag equals
  # the supplied value. helpdesk_agent: true restricts to agents only,
  # helpdesk_agent: false restricts to requesters only.
  def user_type_condition(helpdesk_agent:)
    { all: [{ name: 'helpdesk_agent', operator: 'is', value: helpdesk_agent.to_s, evaluate_on: 'user' }] }
  end

  def set_ticket_source_portal!(ticket, portal)
    ticket.source_portal_id = portal&.id
    ticket.schema_less_ticket.save!
    ticket.instance_variable_set(:@source_portal, nil)
    ticket.reload
  end

  def enable_requester_ticket_notification!(workspace, notification_type, requester_template)
    en = workspace.email_notifications.find_by(notification_type: notification_type)
    en.update_columns(
      requester_notification: true,
      requester_subject_template: 'Ticket {{ticket.id}}',
      requester_template: requester_template
    )
    en
  end

  def enable_agent_ticket_notification!(workspace, notification_type, agent_template)
    en = workspace.email_notifications.find_by(notification_type: notification_type)
    en.update_columns(
      agent_notification: true,
      agent_subject_template: 'Ticket {{ticket.id}}',
      agent_template: agent_template
    )
    en
  end

  def trigger_ticket_email!(notification_type, ticket)
    smtp_capture_setup!
    # Clear any thread-local notification suppression left by a predecessor spec.
    # EmailNotification#requester_notification? / #agent_notification? check
    # Thread.current["notifications_<account_id>"] and return false if the
    # notification type is listed there — even when the DB column is true.
    EmailNotification.enable!(@account)
    Sidekiq::Testing.inline! do
      Helpdesk::TicketNotifier.notify_by_email(notification_type, ticket)
    end
  end

  # Login rule that matches no real user (single equality; avoids composite payloads
  # that can be rejected on main-portal update in some environments).
  def impossible_email_portal_condition
    {
      all: [
        { name: 'email', operator: 'is', value: "noaccess-#{SecureRandom.hex(4)}@example.com", evaluate_on: 'user' }
      ]
    }
  end

  def open_portal_login_to_all_via_api!(portal)
    update_payload = {
      portal: {
        name: portal.name,
        mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL,
        workspace_display_ids: [Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID],
        login_config: { type: 'all' }
      }
    }
    Sidekiq::Testing.inline! do
      update_portal_via_api(portal_id: portal.id, headers: headers, payload: update_payload)
    end
    restore_account_context!
    portal.reload
  end

  def post_v2_service_request_ticket!(requester_id:, headers:)
    post(
      '/api/v2/tickets',
      params: {
        subject: "SR approval #{SecureRandom.hex(4)}",
        description: '<p>SR via POST /api/v2/tickets</p>',
        requester_id: requester_id,
        source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal],
        priority: 2,
        status: 2,
        type: 'Service Request'
      }.to_json,
      headers: { 'Content-Type' => 'application/json', 'Accept' => 'application/json' }.merge(headers)
    )
    restore_account_context!
    expect(response).to have_http_status(:created),
                        -> { "v2 ticket create: #{response.status} #{response.body}" }
    ticket_hash = JSON.parse(response.body)['ticket']
    display_id = ticket_hash['id'] || ticket_hash['display_id']
    [display_id, Helpdesk::Ticket.find_by!(display_id: display_id)]
  end

  def api_v2_agent_headers
    {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json',
      'Authorization' => generate_authorization_header(@agent)
    }
  end

  def private_agent_json_headers
    {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json',
      'Authorization' => generate_authorization_header(@agent),
      'HTTP_COOKIE' => generate_cookie(@agent)
    }
  end

  # Ember admin JSON API (same contract as portal_ticket_send_approval_email_notification_spec).
  def put_workspace_sr_approval_notification_template!(workspace, agent_template:)
    stub_itil_email_notifications_csrf_verification!
    email_notification = workspace.email_notifications.find_by(notification_type: EmailNotification::SERVICE_REQUEST_APPROVAL)
    put_workspace_sr_approval_notification_template_request!(workspace, email_notification, agent_template)
    expect_sr_approval_notification_template_put_succeeded!
  end

  def stub_itil_email_notifications_csrf_verification!
    allow_any_instance_of(Itil::EmailNotificationsController).to receive(:verify_authenticity_token).and_return(true)
  end

  # +format=widget+ avoids AuthenticationSystem#handle_api_key clearing +params['k']+ from Basic
  # auth for non-widget JSON requests (legacy guard). Cookie + API token then resolves the session.
  def put_workspace_sr_approval_notification_template_request!(workspace, email_notification, agent_template)
    ws_id = workspace.display_id
    put "/ws/#{ws_id}/admin/email_notifications/#{email_notification.id}?format=widget",
        params: sr_approval_notification_put_params(email_notification, agent_template),
        headers: sr_approval_notification_put_headers
    restore_account_context!
  end

  def expect_sr_approval_notification_template_put_succeeded!
    expect(response).to have_http_status(:success),
                        -> { "admin email_notification: #{response.status} #{response.body}" }
    expect(JSON.parse(response.body)['success']).to be(true)
  end

  def sr_approval_notification_put_params(email_notification, agent_template)
    {
      notification_type: 'ticket',
      agent: '1',
      email_approval_checked: '1',
      itil_email_notification: {
        agent_subject_template: email_notification.agent_subject_template.to_s,
        agent_template: agent_template
      }
    }
  end

  def sr_approval_notification_put_headers
    {
      'HTTP_COOKIE' => generate_cookie(@agent),
      'Authorization' => generate_authorization_header(@agent),
      'Accept' => 'application/json'
    }
  end

  # Private stack: POST /api/_/tickets/:display_id/approvals (session cookie required for CSRF).
  def post_private_ticket_approval!(ticket_display_id:, member_id:)
    post(
      "/api/_/tickets/#{ticket_display_id}/approvals",
      params: {
        api_approval: {
          notified_to: [member_id],
          approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
        }
      }.to_json,
      headers: private_agent_json_headers
    )
    restore_account_context!
    expect(response).to have_http_status(:ok),
                        -> { "POST approvals: #{response.status} #{response.body}" }
  end

  # MockSmtp is installed lazily AFTER portal-creation HTTP calls finish.
  # Stubbing Mail::Message#delivery_method earlier interferes with the portal
  # create/update flow (which touches Mail::Message internals) and yields a
  # 500 from the API.
  def smtp_capture_setup!
    @mock_smtp ||= MockSmtp.new
    allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
    allow(Mail).to receive(:delivery_method).and_return(@mock_smtp)
    @original_perform_deliveries = ActionMailer::Base.perform_deliveries if @original_perform_deliveries.nil?
    ActionMailer::Base.perform_deliveries = true
  end

  def smtp_capture_teardown!
    @mock_smtp&.clear_mails
    ActionMailer::Base.perform_deliveries = @original_perform_deliveries if defined?(@original_perform_deliveries)
  end

  def mail_body(mail)
    mail.html_part&.body&.to_s || mail.body.to_s
  end

  def mail_for(email_address)
    mail = @mock_smtp.delivered_mails.find { |m| Array(m.to).map(&:to_s).include?(email_address) }
    expect(mail).to be_present,
                    "Expected an email delivered to #{email_address}, got: #{@mock_smtp.delivered_mails.flat_map(&:to)}"
    mail
  end

  def hrefs_in(body)
    body.to_s.scan(%r{href=["'](https?://[^"'\s]+)["']}).flatten
  end

  # Assert the body contains an <a href> whose URL host + scheme match
  # `portal`. Pass `label:` to scope the assertion to the anchor immediately
  # following the label text (useful when one body has multiple URL
  # placeholders, e.g. private + public).
  def expect_portal_url_in_body(body, portal, label: nil)
    url = extract_portal_url_from_body(body, label: label)
    uri = URI.parse(url)
    expect(uri.host).to eq(portal.host),
                        "expected host=#{portal.host}, got #{uri.host} (url=#{url})"
    expect(uri.scheme).to eq(portal.url_protocol),
                          "expected scheme=#{portal.url_protocol}, got #{uri.scheme} (url=#{url})"
  end

  def extract_portal_url_from_body(body, label: nil)
    segment = label ? body.to_s.split(label, 2).last.to_s : body.to_s
    url = hrefs_in(segment).first
    expect(url).to be_present,
                   "expected an <a href> URL#{" after '#{label}'" if label} in body: #{body}"
    url
  end

  # ---------------------------------------------------------------------------
  # Test cases
  # ---------------------------------------------------------------------------

  it 'requester URL resolves to single accessible portal, and to oldest when multiple',
     testID: 'TC-61823789, TC-61823790' do
    # Part A: portal_a is accessible to everyone; portal_b is agents-only,
    # so the requester sees only portal_a.
    portal_a = create_portal_via_api_backdated!(host: unique_portal_host('portal-a'), created_at: 10.years.ago)
    portal_b = create_portal_via_api_backdated!(host: unique_portal_host('portal-b'), created_at: 9.years.ago)
    restrict_portal_to_condition_via_api!(portal_b, user_type_condition(helpdesk_agent: true))

    requester_single = add_new_user(@account)
    ticket_single = create_ticket(requester_id: requester_single.id, workspace_id: @ws1.display_id)
    enable_requester_ticket_notification!(@ws1, EmailNotification::NEW_TICKET,
                                        '<p>Ticket link: <a href="{{ticket.url}}">{{ticket.url}}</a></p>')
    trigger_ticket_email!(EmailNotification::NEW_TICKET, ticket_single)

    body_single = mail_body(mail_for(requester_single.email))
    expect_portal_url_in_body(body_single, portal_a)
    expect(body_single).not_to include(portal_b.host)

    @mock_smtp.clear_mails

    # Part B: add a newer :all-access portal_c. requester_multi can access
    # both it and portal_a; resolver picks the oldest accessible -> portal_a.
    portal_c = create_portal_via_api_backdated!(host: unique_portal_host('portal-c'), created_at: 8.years.ago)
    requester_multi = add_new_user(@account)
    ticket_multi = create_ticket(requester_id: requester_multi.id, workspace_id: @ws1.display_id)
    trigger_ticket_email!(EmailNotification::NEW_TICKET, ticket_multi)

    body_multi = mail_body(mail_for(requester_multi.email))
    expect_portal_url_in_body(body_multi, portal_a)
    expect(body_multi).not_to include(portal_b.host)
    expect(body_multi).not_to include(portal_c.host)
  end

  it 'agent group members all receive oldest mapped portal URL',
     testID: 'TC-61823801' do
    portal_old = create_portal_via_api_backdated!(host: unique_portal_host('grp-old'), created_at: 10.years.ago)
    portal_new = create_portal_via_api_backdated!(host: unique_portal_host('grp-new'), created_at: 9.years.ago)

    agent_one = add_agent(@account, name: "Group Agent A #{SecureRandom.hex(3)}")
    agent_two = add_agent(@account, name: "Group Agent B #{SecureRandom.hex(3)}")
    group = create_group_with_agents(@account,
                                     name: "Grp #{SecureRandom.hex(4)}",
                                     agent_list: [agent_one.id, agent_two.id],
                                     workspace_id: @ws1.display_id,
                                     create_new: true)

    ticket = create_ticket({ workspace_id: @ws1.display_id, responder_id: @agent.id }, group)
    ticket.update_columns(group_id: group.id)
    ticket.reload

    enable_agent_ticket_notification!(@ws1, EmailNotification::TICKET_ASSIGNED_TO_GROUP,
                                      '<p>Agent ticket: <a href="{{ticket.url}}">{{ticket.url}}</a></p>')
    trigger_ticket_email!(EmailNotification::TICKET_ASSIGNED_TO_GROUP, ticket)

    [agent_one, agent_two].each do |member|
      body = mail_body(mail_for(member.email))
      expect_portal_url_in_body(body, portal_old)
      expect(body).not_to include(portal_new.host)
    end
  end

  it 'reply template URL placeholder resolves to requester accessible portal',
     testID: 'TC-61823822' do
    portal_old = create_portal_via_api_backdated!(host: unique_portal_host('reply-old'), created_at: 10.years.ago)
    portal_new = create_portal_via_api_backdated!(host: unique_portal_host('reply-new'), created_at: 9.years.ago)

    # The ticket's source_portal defaults to the main portal (which is
    # workspace-mapped + login_type=:all). The resolver's source_portal
    # short-circuit would otherwise pick the main portal, bypassing the
    # requester-fallback branch we want to assert. Restrict the main portal
    # and portal_new to agents-only so the requester's accessible set is
    # just [portal_old], forcing the deterministic oldest fallback.
    restrict_portal_to_condition_via_api!(@account.main_portal, user_type_condition(helpdesk_agent: true))
    restrict_portal_to_condition_via_api!(portal_new, user_type_condition(helpdesk_agent: true))

    requester = add_new_user(@account)
    ticket = create_ticket(requester_id: requester.id, workspace_id: @ws1.display_id)

    reply_template = @ws1.email_notifications.find_by(
      notification_type: EmailNotification::DEFAULT_REPLY_TEMPLATE
    )
    reply_template.update_columns(
      requester_template: '<p>Reply via <a href="{{ticket.url}}">{{ticket.url}}</a></p>'
    )

    rendered = parsed_reply_template(ticket, nil)
    expect_portal_url_in_body(rendered, portal_old)
    expect(rendered).not_to include(portal_new.host)
  end

  it 'public URL placeholder follows private URL resolution logic for requester',
     testID: 'TC-61823837' do
    portal_old = create_portal_via_api_backdated!(host: unique_portal_host('pub-old'), created_at: 10.years.ago)
    portal_new = create_portal_via_api_backdated!(host: unique_portal_host('pub-new'), created_at: 9.years.ago)

    requester = add_new_user(@account)
    ticket = create_ticket(requester_id: requester.id, workspace_id: @ws1.display_id)

    enable_requester_ticket_notification!(
      @ws1, EmailNotification::NEW_TICKET,
      '<p>Private: <a href="{{ticket.url}}">{{ticket.url}}</a></p>' \
      '<p>Public: <a href="{{ticket.public_url}}">{{ticket.public_url}}</a></p>'
    )
    trigger_ticket_email!(EmailNotification::NEW_TICKET, ticket)

    body = mail_body(mail_for(requester.email))
    expect_portal_url_in_body(body, portal_old, label: 'Private:')
    expect_portal_url_in_body(body, portal_old, label: 'Public:')
    expect(body).not_to include(portal_new.host)
  end

  it 'originating portal unavailable falls back to next accessible / oldest mapped',
     testID: 'TC-61823844, TC-61823877' do
    # ticket.source_portal_id points at portal_deleted, which is agents-only.
    # The requester cannot access it, so the resolver falls back to the
    # oldest portal the requester *can* access -> portal_kept.
    portal_deleted = create_portal_via_api_backdated!(host: unique_portal_host('deleted'), created_at: 10.years.ago)
    portal_kept    = create_portal_via_api_backdated!(host: unique_portal_host('kept'),    created_at: 9.years.ago)
    restrict_portal_to_condition_via_api!(portal_deleted, user_type_condition(helpdesk_agent: true))

    requester = add_new_user(@account)
    ticket = create_ticket(requester_id: requester.id, workspace_id: @ws1.display_id)
    set_ticket_source_portal!(ticket, portal_deleted)

    enable_requester_ticket_notification!(@ws1, EmailNotification::NEW_TICKET,
                                          '<p>Ticket link: <a href="{{ticket.url}}">{{ticket.url}}</a></p>')
    trigger_ticket_email!(EmailNotification::NEW_TICKET, ticket)

    body = mail_body(mail_for(requester.email))
    expect_portal_url_in_body(body, portal_kept)
    expect(body).not_to include(portal_deleted.host)
  end

  it 'overlapping portal-workspace mappings resolve to oldest portal per workspace',
     testID: 'TC-61823855' do
    # The behaviour under test is the resolver's "pick the oldest portal
    # mapped to this workspace" rule across multiple workspaces, so we drive
    # Email::PortalResolver.resolve directly here. The other tests in this
    # file already cover the full ticket -> mailer -> SMTP integration.
    ws2 = ensure_secondary_workspace!(name_prefix: 'ov-ws2', template: :legal)
    ws3 = ensure_secondary_workspace!(name_prefix: 'ov-ws3', template: :hr)

    # portal_a -> ws1 + ws2; portal_b -> ws3; portal_c -> all three.
    # Backdating gives oldest-per-workspace:
    #   ws1 -> portal_a, ws2 -> portal_a, ws3 -> portal_b.
    portal_a = create_portal_via_api_backdated!(host: unique_portal_host('ov-a'),
                                                created_at: 10.years.ago,
                                                workspaces: [@ws1, ws2])
    portal_b = create_portal_via_api_backdated!(host: unique_portal_host('ov-b'),
                                                created_at: 9.years.ago,
                                                workspaces: [ws3])
    portal_c = create_portal_via_api_backdated!(host: unique_portal_host('ov-c'),
                                                created_at: 8.years.ago,
                                                workspaces: [@ws1, ws2, ws3])

    expectations = { @ws1 => portal_a, ws2 => portal_a, ws3 => portal_b }

    expectations.each do |workspace, expected_portal|
      # portal_ids_with_global_mapping memoizes per Workspace instance; clear
      # any value cached before the new WorkspaceSharedSetting rows existed.
      workspace.instance_variable_set(:@portal_ids_with_global_mapping, nil)
      resolved = Email::PortalResolver.resolve(
        resolution_type: :workspace,
        workspace: workspace
      )
      expect(resolved).not_to be_nil,
                              "Email::PortalResolver returned nil for workspace=#{workspace.display_id}"
      expect(resolved.id).to eq(expected_portal.id),
                             "expected workspace=#{workspace.display_id} to resolve to portal " \
                             "##{expected_portal.id} (#{expected_portal.host}), " \
                             "got ##{resolved.id} (#{resolved.host})"

      [portal_a, portal_b, portal_c]
        .reject { |portal| portal.id == expected_portal.id }
        .each do |other|
          expect(resolved.id).not_to eq(other.id),
                                     "workspace=#{workspace.display_id} unexpectedly resolved to #{other.host}"
        end
    end
  end

  it 'launch scope: agents with universal portal access resolve to oldest mapped portal',
     testID: 'TC-61823870' do
    portal_old = create_portal_via_api_backdated!(host: unique_portal_host('agent-old'), created_at: 10.years.ago)
    portal_new = create_portal_via_api_backdated!(host: unique_portal_host('agent-new'), created_at: 9.years.ago)

    responder = add_agent(@account, name: "Launch agent #{SecureRandom.hex(3)}")
    ticket = create_ticket(workspace_id: @ws1.display_id, responder_id: responder.id)
    enable_agent_ticket_notification!(@ws1, EmailNotification::TICKET_ASSIGNED_TO_AGENT,
                                      '<p>Agent ticket: <a href="{{ticket.url}}">{{ticket.url}}</a></p>')
    trigger_ticket_email!(EmailNotification::TICKET_ASSIGNED_TO_AGENT, ticket)

    body = mail_body(mail_for(responder.email))
    expect_portal_url_in_body(body, portal_old)
    expect(body).not_to include(portal_new.host)
  end

  it 'agent and requester URLs resolve independently on same ticket',
     testID: 'TC-61823864, TC-61823871' do
    # portal_agent_only is agents-only and oldest, so workspace-resolution
    # for the agent notification selects it. portal_requester_only is :all
    # (everyone-accessible), so requester-resolution selects it because the
    # requester filters out portal_agent_only.
    portal_agent_only     = create_portal_via_api_backdated!(host: unique_portal_host('agt-only'),
                                                             created_at: 10.years.ago)
    portal_requester_only = create_portal_via_api_backdated!(host: unique_portal_host('req-only'),
                                                             created_at: 9.years.ago)
    restrict_portal_to_condition_via_api!(portal_agent_only, user_type_condition(helpdesk_agent: true))

    agent = add_agent(@account, name: "Mixed agent #{SecureRandom.hex(3)}")
    requester = add_new_user(@account)
    ticket = create_ticket(requester_id: requester.id,
                           workspace_id: @ws1.display_id,
                           responder_id: agent.id)

    enable_requester_ticket_notification!(@ws1, EmailNotification::NEW_TICKET,
                                          '<p>Requester link: <a href="{{ticket.url}}">{{ticket.url}}</a></p>')
    trigger_ticket_email!(EmailNotification::NEW_TICKET, ticket)

    requester_body = mail_body(mail_for(requester.email))
    expect_portal_url_in_body(requester_body, portal_requester_only)
    expect(requester_body).not_to include(portal_agent_only.host)

    @mock_smtp.clear_mails

    enable_agent_ticket_notification!(@ws1, EmailNotification::TICKET_ASSIGNED_TO_AGENT,
                                      '<p>Agent link: <a href="{{ticket.url}}">{{ticket.url}}</a></p>')
    trigger_ticket_email!(EmailNotification::TICKET_ASSIGNED_TO_AGENT, ticket)

    agent_body = mail_body(mail_for(agent.email))
    expect_portal_url_in_body(agent_body, portal_agent_only)
    expect(agent_body).not_to include(portal_requester_only.host)
  end

  it 'CC recipients receive email with portal URL resolved to oldest accessible portal',
     testID: 'TC-61823811' do
    portal_old = create_portal_via_api_backdated!(host: unique_portal_host('cc-old'), created_at: 10.years.ago)
    portal_new = create_portal_via_api_backdated!(host: unique_portal_host('cc-new'), created_at: 9.years.ago)

    requester = add_new_user(@account)
    cc_user = add_new_user(@account)
    ticket = create_ticket(
      requester_id: requester.id,
      workspace_id: @ws1.display_id,
      cc_emails: [cc_user.email]
    )

    en = @ws1.email_notifications.find_by(notification_type: EmailNotification::NEW_TICKET_CC)
    en.update_columns(
      requester_notification: true,
      requester_subject_template: 'CC Notification [{{ticket.id}}]',
      requester_template: '<p>CC ticket link: <a href="{{ticket.url}}">{{ticket.url}}</a></p>'
    )

    smtp_capture_setup!
    EmailNotification.enable!(@account)
    allow_any_instance_of(Helpdesk::Ticket).to receive(:attachment_list).and_return([])
    allow_any_instance_of(Helpdesk::Ticket).to receive(:cloud_files).and_return([])
    Sidekiq::Testing.inline! do
      Helpdesk::TicketNotifier.send_cc_email(ticket, cc_emails: [cc_user.email])
    end

    body = mail_body(mail_for(cc_user.email))
    expect_portal_url_in_body(body, portal_old)
    expect(body).not_to include(portal_new.host)
  end

  it 'watcher notification resolves URL to oldest workspace-mapped portal',
    testID: 'TC-61823812' do
    portal_old = create_portal_via_api_backdated!(host: unique_portal_host('watch-old'), created_at: 10.years.ago)
    portal_new = create_portal_via_api_backdated!(host: unique_portal_host('watch-new'), created_at: 9.years.ago)

    watcher_agent = add_agent(@account, name: "Watcher Agent #{SecureRandom.hex(3)}")
    ticket = create_ticket(workspace_id: @ws1.display_id, responder_id: @agent.id)
    subscription = ticket.subscriptions.create!(user_id: watcher_agent.id)

    en = @ws1.email_notifications.find_by(notification_type: Itil::EmailNotification::ADDED_AS_WATCHER)
    en.update_columns(
      agent_notification: true,
      agent_subject_template: 'You are now watching [{{ticket.id}}] {{ticket.subject}}',
      agent_template: '<p>Watcher ticket link: <a href="{{ticket.url}}">{{ticket.url}}</a></p>'
    )

    smtp_capture_setup!
    EmailNotification.enable!(@account)
    Sidekiq::Testing.inline! do
      Helpdesk::WatcherNotifier.notify_new_watcher(ticket, subscription, @agent.name).deliver_custom
    end

    body = mail_body(mail_for(watcher_agent.email))
    expect_portal_url_in_body(body, portal_old)
    expect(body).not_to include(portal_new.host)
  end

  it 'CC recipient with only Portal B access receives URL resolved to Portal B',
    testID: 'TC-61823881' do
    portal_a = create_portal_via_api_backdated!(host: unique_portal_host('cc-porta'), created_at: 10.years.ago)
    portal_b = create_portal_via_api_backdated!(host: unique_portal_host('cc-portb'), created_at: 9.years.ago)
    restrict_portal_to_condition_via_api!(portal_a, user_type_condition(helpdesk_agent: true))

    requester = add_new_user(@account)
    cc_user = add_new_user(@account)
    ticket = create_ticket(
      requester_id: requester.id,
      workspace_id: @ws1.display_id,
      cc_emails: [cc_user.email]
    )

    en = @ws1.email_notifications.find_by(notification_type: EmailNotification::NEW_TICKET_CC)
    en.update_columns(
      requester_notification: true,
      requester_subject_template: 'CC Notification [{{ticket.id}}]',
      requester_template: '<p>CC ticket link: <a href="{{ticket.url}}">{{ticket.url}}</a></p>'
    )

    smtp_capture_setup!
    EmailNotification.enable!(@account)
    allow_any_instance_of(Helpdesk::Ticket).to receive(:attachment_list).and_return([])
    allow_any_instance_of(Helpdesk::Ticket).to receive(:cloud_files).and_return([])
    Sidekiq::Testing.inline! do
      Helpdesk::TicketNotifier.send_cc_email(ticket, cc_emails: [cc_user.email])
    end

    body = mail_body(mail_for(cc_user.email))
    expect_portal_url_in_body(body, portal_b)
    expect(body).not_to include(portal_a.host)
  end
  it 'service request approval email uses ticket originating portal when approver can access it',
     testID: 'TC-61823827' do
    portal_older = create_portal_via_api_backdated!(host: unique_portal_host('apr-old'),
                                                    created_at: 10.years.ago)
    portal_orig = create_portal_via_api_backdated!(host: unique_portal_host('apr-orig'),
                                                   created_at: 9.years.ago)
    restrict_portal_to_condition_via_api!(portal_older, user_type_condition(helpdesk_agent: false))

    approver = add_agent(@account, name: "Approval agent #{SecureRandom.hex(3)}")
    requester = add_new_user(@account)

    put_workspace_sr_approval_notification_template!(
      @ws1,
      agent_template: '<p>Approve: <a href="{{approval.portal_url}}">{{approval.portal_url}}</a></p>'
    )

    display_id, ticket = post_v2_service_request_ticket!(
      requester_id: requester.id,
      headers: api_v2_agent_headers
    )
    set_ticket_source_portal!(ticket, portal_orig)

    smtp_capture_setup!
    Sidekiq::Testing.inline! do
      post_private_ticket_approval!(ticket_display_id: display_id, member_id: approver.id)
    end

    body = mail_body(mail_for(approver.email))
    expect_portal_url_in_body(body, portal_orig)
    expect(body).not_to include(portal_older.host)
  end

  it 'service request approval email falls back to oldest workspace portal when no recipient or requester portal access',
     testID: 'TC-61823830' do
    impossible = impossible_email_portal_condition

    portal_oldest = create_portal_via_api_backdated!(host: unique_portal_host('apr-fb-old'),
                                                     created_at: 15.years.ago)
    portal_newer = create_portal_via_api_backdated!(host: unique_portal_host('apr-fb-new'),
                                                    created_at: 14.years.ago)

    # Extra portals first, then main (requester-only): keeps setup readable; portal PUTs
    # use fresh auth headers per +restrict_portal_to_condition_via_api!+ (see helper).
    restrict_portal_to_condition_via_api!(portal_oldest, impossible)
    restrict_portal_to_condition_via_api!(portal_newer, impossible)
    restrict_portal_to_condition_via_api!(@account.main_portal, user_type_condition(helpdesk_agent: false))

    approver = add_agent(@account, name: "Approval fb #{SecureRandom.hex(3)}")
    requester = add_new_user(@account)

    put_workspace_sr_approval_notification_template!(
      @ws1,
      agent_template: '<p>Approve: <a href="{{approval.portal_url}}">{{approval.portal_url}}</a></p>'
    )

    display_id, ticket = post_v2_service_request_ticket!(
      requester_id: requester.id,
      headers: api_v2_agent_headers
    )
    set_ticket_source_portal!(ticket, portal_newer)

    smtp_capture_setup!
    Sidekiq::Testing.inline! do
      post_private_ticket_approval!(ticket_display_id: display_id, member_id: approver.id)
    end

    body = mail_body(mail_for(approver.email))
    expect_portal_url_in_body(body, portal_oldest)
    expect(body).not_to include(portal_newer.host)
  ensure
    open_portal_login_to_all_via_api!(@account.main_portal) if @account.main_portal
  end

  # TC-61823840: same multi-portal / requester-resolution setup as other examples; drives the
  # real Ember private stack — GET .../reply-template (resolved_portal_url + rendered body),
  # then POST .../reply-document — and asserts the outbound reply email contains the
  # requester-resolved portal host (MockSmtp). Checklist completion is stubbed so the example
  # stays focused on portal URL behaviour rather than catalog checklist wiring.
  it 'document reply via private reply-template and reply-document APIs uses requester portal URL in email',
     testID: 'TC-61823840' do
    extend Catalog::ItemHelper
    extend DocumentGeneratorHelper

    portal_old = create_portal_via_api_backdated!(host: unique_portal_host('doc-req-old'), created_at: 10.years.ago)
    portal_new = create_portal_via_api_backdated!(host: unique_portal_host('doc-req-new'), created_at: 9.years.ago)
    restrict_portal_to_condition_via_api!(@account.main_portal, user_type_condition(helpdesk_agent: true))
    restrict_portal_to_condition_via_api!(portal_new, user_type_condition(helpdesk_agent: true))

    requester = add_new_user(@account)
    restore_account_context!
    service_request = create_service_request(requester_id: requester.id, workspace_id: @ws1.display_id)
    @primary_ws = @ws1

    allow_any_instance_of(Catalog::RequestedItem).to receive(:checklist_completed?).and_return(true)

    reply_en = @ws1.email_notifications.find_by(notification_type: EmailNotification::DEFAULT_REPLY_TEMPLATE)
    previous_requester_template = reply_en.requester_template
    reply_en.update_columns(
      requester_template: '<p>Document send <a href="{{ticket.url}}">{{ticket.url}}</a></p>'
    )

    @ws1.make_current
    build_doc_template(workspace_id: @ws1.display_id, state: :active, attachment: true)
    service_category = create_service_category(workspace_id: @ws1.display_id)
    catalog_item = create_service_item(
      service_category.id,
      {
        workspace_id: @ws1.display_id,
        template_id: @document.id,
        configs: { attachment_mandatory: false }
      }
    )
    catalog_requested_item = create_catalog_requested_item(
      service_request.id,
      catalog_item.id,
      0,
      Catalog::ItemConstants::ITEM_TYPE[:document]
    )
    rd = Catalog::RequestedDocument.new(
      template_id: @document.id,
      user_id: @agent.id,
      note_id: nil,
      active: true,
      requested_item_id: catalog_requested_item.id,
      account_id: @account.id
    )
    rd.save(validate: false)

    file = fixture_file_upload(
      'spec/fixtures/files/tables.docx',
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      :binary
    )
    doc_attachment = @account.attachments.build(content: file)
    doc_attachment.content_file_size = 1234
    doc_attachment.skip_virus_detection = true
    doc_attachment.save!
    doc_attachment.update!(attachable_id: rd.id, attachable_type: 'Catalog::RequestedDocument')

    smtp_capture_setup!
    # Private Ember routes verify the session cookie (same as e.g. related_tickets_parent_association_spec,
    # catalog_item_service_request_formula_spec); Basic auth alone returns 403 CSRF without HTTP_COOKIE.
    auth_headers = {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json',
      'Authorization' => generate_authorization_header(@agent),
      'HTTP_COOKIE' => generate_cookie(@agent)
    }

    get "/api/_/tickets/#{service_request.display_id}/reply-template", headers: auth_headers
    restore_account_context!
    expect(response).to have_http_status(:ok), -> { "reply-template: #{response.status} #{response.body}" }

    rt = parsed_response['reply_template']
    expect(rt).to be_present
    body_html = rt['template']
    expect(rt['resolved_portal_url']).to include(portal_old.host),
                                         "expected reply-template resolved_portal_url to use requester portal; got #{rt['resolved_portal_url'].inspect}"

    from_email = @ws1.primary_email_config&.reply_email || @account.primary_email_config.reply_email
    payload = {
      conversation: {
        body: body_html,
        cc_emails: [],
        bcc_emails: [],
        from_email: from_email,
        attachments: [doc_attachment.id],
        requested_document_attributes: {
          requested_item_id: catalog_requested_item.id,
          template_id: @document.id,
          active: 1
        }
      }
    }

    Sidekiq::Testing.inline! do
      post("/api/_/tickets/#{service_request.display_id}/reply-document",
           params: payload.to_json,
           headers: auth_headers)
    end
    restore_account_context!
    expect(response).to have_http_status(:ok),
                        -> { "reply-document: #{response.status} #{response.body}" }

    body = mail_body(mail_for(requester.email))
    expect(body).to include("#{portal_old.url_protocol}://#{portal_old.host}"),
                    "Expected reply email to use requester-resolved portal; excerpt=#{body[0..800]}"
    expect(body).not_to include(portal_new.host)
  ensure
    restore_account_context!
    reply_en&.reload&.update_columns(requester_template: previous_requester_template) if reply_en && previous_requester_template
  end

  it 'approval CC notification resolves portal URL via notify_approval_process template_metadata' do
    extend Itil::ApprovalHelper

    portal_old = create_portal_via_api_backdated!(host: unique_portal_host('apr-cc-old'), created_at: 10.years.ago)
    portal_new = create_portal_via_api_backdated!(host: unique_portal_host('apr-cc-new'), created_at: 9.years.ago)

    requester = add_new_user(@account)
    cc_user = add_new_user(@account)
    ticket = create_ticket(
      ticket_type: 'Service Request',
      requester_id: requester.id,
      workspace_id: @ws1.display_id,
      cc_emails: [cc_user.email]
    )
    approval = create_service_request_approval(approvable: ticket, status: 1)

    en = @account.email_notifications.find_or_create_by(
      notification_type: EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED_CC,
      workspace_id: @ws1.display_id
    ) do |n|
      n.requester_notification = true
      n.agent_notification = true
    end
    en.update_columns(
      requester_notification: true,
      requester_subject_template: 'Approval [{{ticket.id}}]',
      requester_template: '<p>Approval: <a href="{{ticket.url}}">{{ticket.url}}</a></p>'
    )

    smtp_capture_setup!
    EmailNotification.enable!(@account)
    Sidekiq::Testing.inline! do
      Helpdesk::TicketNotifier.notify_approval_process(
        cc_user, en, ticket, [cc_user.email], approval
      )
    end

    body = mail_body(mail_for(cc_user.email))
    expect_portal_url_in_body(body, portal_old)
    expect(body).not_to include(portal_new.host)
  end

end
