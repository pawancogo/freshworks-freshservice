# frozen_string_literal: true

require_relative '../../integration_spec_helper'
require_relative '../../support/mock_smtp'

# Integration: portal URL resolution for non-ticket ITIL module email
# notifications (Problem, Change, Release, Task, Contract, Purchase Order) in
# a multi-portal ITSM (non-MSP) account. Ticket coverage lives in the sibling
# spec ticket_portal_url_resolution_spec.rb.
#
# Setup contract:
#   - Portals are created via the real HTTP API (POST /api/_/portals).
#   - Email::PortalResolver runs live against the real Portal / LoginConfig
#     rows. No resolver stubbing.
#   - Only system boundaries are faked (FreshID gRPC, SSL, Kairos via
#     PortalApiHelpers#setup_portal_assumptions; SMTP via MockSmtp).
#
# Notes on rendering strategy:
#   - PCR is exercised through the full mailer (Itil::Notifier).
#   - Task / Contract / Purchase Order render their drops directly via
#     Liquid because their AR save paths depend on form / contract-type-cache
#     / vendor fixtures that are not materialized in this env. The
#     URL-resolution pipeline under test
#     (Drop#url -> BaseDrop#resolved_host_and_protocol -> Email::PortalResolver)
#     is identical either way and is exercised end-to-end.
#
# Asset module is intentionally out of scope: its seeded
# HARDWARE_ASSET_EXPIRY_NOTIFICATION template carries no URL placeholder and
# this PR introduces no asset drop change.
RSpec.describe 'ITIL module email notification portal URL resolution',
               type: :request do
  include IntegrationTestHelpers
  include UsersHelper
  include TicketHelper
  include Itil::ProblemHelper
  include Itil::ChangeHelper
  include Itil::ReleaseHelper

  let(:user)    { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { { 'Content-Type' => 'application/json', 'Accept' => 'application/json' } }
  let(:account) { Account.current }

  before_all do
    make_account_current do |account|
      setup_multiple_portals_account
      # Backfill Portal::LoginConfig for any portal that pre-existed the
      # create_portal_login_configs migration. Newer portals get this row
      # from Portal#add_default_login_config (after_save), but the seeded
      # main portal predates that callback. Without backfill,
      # UserPortalSyncWorker iterates Portal.all and crashes on
      # nil.login_config.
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
    allow_any_instance_of(Portal).to receive(:whitelisted_ip).and_return(nil)
    make_account_current
    @account = Account.current
    host! @account.full_domain
    @agent = @account.users.find_by(email: 'sample@freshservice.com') ||
             @account.users.where(helpdesk_agent: true).first!
    @ws1 = @account.workspaces.primary_workspace
    @ws1&.make_current
    # Defensive: EmailNotification#requester_notification? AND-gates the column
    # value with Thread.current["notifications_<account_id>"]. Sidekiq partner-
    # migration middleware (and a few import flows) populate this thread-local
    # with ITIL_DISABLE_NOTIFICATION-merged hashes (PROBLEM_CREATED / CHANGE_
    # CREATED / RELEASE_CREATED => requester_notification: false). If a prior
    # spec leaks that state, the requester_notification? assertion below would
    # fail with "requester notification must be enabled for 204" even though
    # update_columns persisted requester_notification=true.
    EmailNotification.enable!(@account)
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
  # HTTP request. Reinstate the per-test context so user/ticket helpers don't
  # crash on Account.current.mode being nil.
  def restore_account_context!
    @account.make_current
    host! @account.full_domain
    @ws1&.make_current
  end

  def create_portal_via_api_backdated!(host:, created_at:)
    payload = portal_payload_for_all_workspaces(
      portal_name: "Portal #{SecureRandom.hex(3)}",
      portal_url: host
    )
    create_portal_via_api(headers: headers, payload: payload)
    expect(response).to have_http_status(:created),
                        "Portal create failed: #{response.status} #{response.body}"
    portal_id = JSON.parse(response.body).dig('portal', 'id')
    portal = Portal.find(portal_id)
    portal.update_column(:created_at, created_at)
    restore_account_context!
    portal.reload
  end

  def enable_requester_module_notification!(workspace, notification_type, placeholder_key)
    en = workspace.email_notifications.find_by(notification_type: notification_type)
    en.update_columns(
      requester_notification: true,
      agent_notification: false,
      requester_subject_template: "#{placeholder_key.capitalize} created",
      requester_template: "<p>Hi, your #{placeholder_key} link is " \
                          "<a href=\"{{#{placeholder_key}.url}}\">{{#{placeholder_key}.url}}</a></p>"
    )
    en
  end

  # Build an in-memory Cmdb::Contract + Cmdb::ContractRenewal pair without
  # persisting. Persisting triggers form-field / contract-type-cache / vendor
  # callbacks that are unrelated to URL resolution. The drop only reads
  # workspace / account / url_protocol, so save is unnecessary.
  def build_unsaved_contract_renewal!(workspace:, approver:, requester: nil)
    requester ||= approver
    contract = Cmdb::Contract.new(
      name: "Contract #{SecureRandom.hex(3)}",
      contract_id: "CN-#{SecureRandom.hex(6)}",
      contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease],
      account_id: @account.id,
      workspace_id: workspace.display_id
    )
    contract.display_id = rand(1_000..9_999)

    renewal = Cmdb::ContractRenewal.new(
      account_id: @account.id,
      requester_id: requester.id,
      approver_id: approver.id,
      status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending],
      history_type: Contract::ContractConstants::HISTORY_KEYS_BY_TOKEN[:current]
    )
    renewal.define_singleton_method(:contract) { contract }
    renewal
  end

  # Build an in-memory Pom::PurchaseOrder. See build_unsaved_contract_renewal!
  # for the rationale on avoiding save.
  def build_unsaved_purchase_order!(workspace:, user:)
    po = Pom::PurchaseOrder.new(
      name: "PO #{SecureRandom.hex(3)}",
      po_number: "PO-#{SecureRandom.hex(4)}",
      account_id: @account.id,
      workspace_id: workspace.display_id,
      user_id: user.id,
      currency_code: 'USD'
    )
    po.display_id = rand(1_000..9_999)
    po
  end

  # Build an in-memory Itil::ItTask. Save calls Itil::ItTaskForm#fields which
  # hits a remote form service unavailable in this env. The drop only reads
  # journey_task?, taskable, workspace and url_protocol.
  def build_unsaved_task!(workspace:, owner:, taskable:)
    task = Itil::ItTask.new(
      account_id: @account.id,
      workspace_id: workspace.display_id,
      owner_id: owner.id,
      title: "Task #{SecureRandom.hex(3)}",
      taskable_id: taskable.id,
      taskable_type: taskable.class.name,
      taskable_display_id: taskable.display_id
    )
    task.display_id = rand(1_000..9_999)
    task
  end

  def render_via_liquid(template_str, assigns)
    Liquid::TemplateWrapper.parse(template_str).render(assigns.stringify_keys).to_s
  end

  # MockSmtp is installed lazily AFTER portal-creation HTTP calls finish.
  # Stubbing Mail::Message#delivery_method earlier interferes with the portal
  # create flow (which touches Mail::Message internals) and yields a 500.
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

  def expect_portal_url_in_body(body, portal)
    url = hrefs_in(body).first
    expect(url).to be_present, "expected an <a href> URL in body: #{body}"
    uri = URI.parse(url)
    expect(uri.host).to eq(portal.host),
                        "expected host=#{portal.host}, got #{uri.host} (url=#{url})"
    expect(uri.scheme).to eq(portal.url_protocol),
                          "expected scheme=#{portal.url_protocol}, got #{uri.scheme} (url=#{url})"
  end

  # ---------------------------------------------------------------------------
  # Test cases
  # ---------------------------------------------------------------------------

  it 'problem/change/release requester notifications resolve URL to requester accessible portal',
     testID: 'TC-61823794, TC-61823795, TC-61823796' do
    portal_old = create_portal_via_api_backdated!(host: unique_portal_host('itil-old'), created_at: 10.years.ago)
    portal_new = create_portal_via_api_backdated!(host: unique_portal_host('itil-new'), created_at: 9.years.ago)

    requester = add_new_user(@account)

    cases = [
      [create_problem(workspace_id: @ws1.display_id, requester_id: requester.id),
       Itil::EmailNotificationConstants::PROBLEM_CREATED, 'problem'],
      [create_change(workspace_id: @ws1.display_id, requester_id: requester.id),
       Itil::EmailNotificationConstants::CHANGE_CREATED,  'change'],
      [create_release(workspace_id: @ws1.display_id, requester_id: requester.id),
       Itil::EmailNotificationConstants::RELEASE_CREATED, 'release']
    ]

    cases.each do |entity, notification_type, placeholder_key|
      enable_requester_module_notification!(@ws1, notification_type, placeholder_key)
      expect(
        @ws1.email_notifications.find_by(notification_type: notification_type).reload.requester_notification?
      ).to be(true), "requester notification must be enabled for #{notification_type}"
      smtp_capture_setup!
      @mock_smtp.clear_mails

      Sidekiq::Testing.inline! do
        Itil::Notifier.notify_module_creation(notification_type, entity)
      end

      body = mail_body(mail_for(requester.email))
      expect_portal_url_in_body(body, portal_old)
      expect(body).not_to include(portal_new.host),
                          "#{placeholder_key}: unexpectedly included #{portal_new.host}: #{body}"
    end
  end

  it 'task assigned-to-agent notifications resolve URL to oldest workspace-mapped portal',
     testID: 'TC-61823794, TC-61823795, TC-61823796' do
    portal_old = create_portal_via_api_backdated!(host: unique_portal_host('task-old'), created_at: 10.years.ago)
    portal_new = create_portal_via_api_backdated!(host: unique_portal_host('task-new'), created_at: 9.years.ago)

    owner = add_agent(@account, name: "Task owner #{SecureRandom.hex(3)}")
    ticket = create_ticket(workspace_id: @ws1.display_id)
    task = build_unsaved_task!(workspace: @ws1, owner: owner, taskable: ticket)

    body = render_via_liquid(
      '<p>Task link: <a href="{{task.url}}">{{task.url}}</a></p>',
      task: Itil::TaskDrop.new(task)
    )

    expect_portal_url_in_body(body, portal_old)
    expect(body).not_to include(portal_new.host),
                        "task: unexpectedly included #{portal_new.host}: #{body}"
  end

  it 'contract expiry notifications resolve URL to oldest workspace-mapped portal',
     testID: 'TC-61823794, TC-61823795, TC-61823796' do
    portal_old = create_portal_via_api_backdated!(host: unique_portal_host('contract-old'), created_at: 10.years.ago)
    portal_new = create_portal_via_api_backdated!(host: unique_portal_host('contract-new'), created_at: 9.years.ago)

    approver = add_agent(@account, name: "Contract approver #{SecureRandom.hex(3)}")
    contract_renewal = build_unsaved_contract_renewal!(workspace: @ws1, approver: approver)

    body = render_via_liquid(
      '<p>Contract: <a href="{{contract.url}}">{{contract.url}}</a></p>',
      contract: Contract::ContractRenewalDrop.new(contract_renewal)
    )

    expect_portal_url_in_body(body, portal_old)
    expect(body).not_to include(portal_new.host),
                        "contract: unexpectedly included #{portal_new.host}: #{body}"
  end

  it 'purchase order received notifications resolve URL to oldest workspace-mapped portal',
     testID: 'TC-61823794, TC-61823795, TC-61823796' do
    portal_old = create_portal_via_api_backdated!(host: unique_portal_host('po-old'), created_at: 10.years.ago)
    portal_new = create_portal_via_api_backdated!(host: unique_portal_host('po-new'), created_at: 9.years.ago)

    approver = add_agent(@account, name: "PO approver #{SecureRandom.hex(3)}")
    purchase_order = build_unsaved_purchase_order!(workspace: @ws1, user: approver)

    body = render_via_liquid(
      '<p>PO link: <a href="{{purchaseorder.url}}">{{purchaseorder.url}}</a></p>',
      purchaseorder: Pom::PurchaseOrderDrop.new(purchase_order)
    )

    expect_portal_url_in_body(body, portal_old)
    expect(body).not_to include(portal_new.host),
                        "purchase order: unexpectedly included #{portal_new.host}: #{body}"
  end

  it 'share entity notification resolves URL to oldest accessible portal for shared users',
     testID: 'TC-61823813' do
    portal_old = create_portal_via_api_backdated!(host: unique_portal_host('share-old'), created_at: 10.years.ago)
    portal_new = create_portal_via_api_backdated!(host: unique_portal_host('share-new'), created_at: 9.years.ago)

    requester = add_new_user(@account)
    shared_user_one = add_new_user(@account)
    shared_user_two = add_new_user(@account)

    change = create_change(workspace_id: @ws1.display_id, requester_id: requester.id)

    en = @ws1.email_notifications.find_by(notification_type: Itil::EmailNotification::CC_EMAIL_ADDED_TO_CHANGE)
    en.update_columns(
      requester_notification: true,
      requester_subject_template: 'You have been added to Change [{{change.id}}]',
      requester_template: '<p>Change link: <a href="{{change.url}}">{{change.url}}</a></p>'
    )

    smtp_capture_setup!
    EmailNotification.enable!(@account)
    Sidekiq::Testing.inline! do
      Itil::Notifier.notify_cc_when_added_to_change(change, [shared_user_one.email, shared_user_two.email])
    end

    [shared_user_one, shared_user_two].each do |shared_user|
      body = mail_body(mail_for(shared_user.email))
      expect_portal_url_in_body(body, portal_old)
      expect(body).not_to include(portal_new.host),
                          "share: unexpectedly included #{portal_new.host} for #{shared_user.email}: #{body}"
    end
  end

  it 'ITIL comment to non-DB recipients resolves URL via non_user template_metadata' do
    portal_old = create_portal_via_api_backdated!(host: unique_portal_host('nondb-old'), created_at: 10.years.ago)
    portal_new = create_portal_via_api_backdated!(host: unique_portal_host('nondb-new'), created_at: 9.years.ago)

    requester = add_new_user(@account)
    change = create_change(workspace_id: @ws1.display_id, requester_id: requester.id)

    notification_type = Itil::EmailNotificationConstants::NOTE_ADDED_NOTIFICATION_FOR_CHANGES
    en = @ws1.email_notifications.find_by(notification_type: notification_type)
    # Non-DB recipients receive the agent template (return_template returns :get_template
    # when user is nil for NOTE_ADDED_NOTIFICATION_FOR_CHANGES), so set agent_template.
    en.update_columns(
      requester_notification: true,
      agent_subject_template: 'Note on Change [{{change.id}}]',
      agent_template: '<p>Change note: <a href="{{change.url}}">{{change.url}}</a></p>'
    )

    note = Itil::Note.create!(
      notable: change,
      body: 'Test note for non-db recipient',
      user_id: @agent.id,
      account_id: @account.id
    )

    non_db_email = "external-#{SecureRandom.hex(4)}@example.test"

    smtp_capture_setup!
    EmailNotification.enable!(@account)
    Sidekiq::Testing.inline! do
      Itil::Notifier.notify_itil_comment(en, change, note, { notify_emails: [non_db_email] })
    end

    body = mail_body(mail_for(non_db_email))
    expect_portal_url_in_body(body, portal_old)
    expect(body).not_to include(portal_new.host),
                        "non-db comment: unexpectedly included #{portal_new.host}: #{body}"
  end

  it 'PIR shared notification resolves URL to oldest accessible portal' do
    portal_old = create_portal_via_api_backdated!(host: unique_portal_host('pir-old'), created_at: 10.years.ago)
    portal_new = create_portal_via_api_backdated!(host: unique_portal_host('pir-new'), created_at: 9.years.ago)

    requester = add_new_user(@account)
    ticket = create_ticket(requester_id: requester.id, workspace_id: @ws1.display_id)
    sharer_user = add_new_user(@account)

    pir_en_type = Itil::EmailNotificationConstants::PIR_SHARED
    en = @ws1.email_notifications.find_by(notification_type: pir_en_type)
    en.update_columns(
      requester_notification: true,
      requester_subject_template: 'PIR shared [{{ticket.id}}]',
      requester_template: '<p>PIR link: <a href="{{ticket.url}}">{{ticket.url}}</a></p>'
    )

    pir = Helpdesk::PostIncidentReport.create!(
      ticket_id: ticket.id,
      account_id: @account.id,
      workspace_id: @ws1.display_id,
      subject: "PIR #{SecureRandom.hex(4)}",
      updated_by: @agent.id
    )

    smtp_capture_setup!
    EmailNotification.enable!(@account)
    Sidekiq::Testing.inline! do
      PostIncidentReportNotifier.send_pir_share_email(
        pir_id: pir.id,
        user_id: @agent.id,
        shared_user_ids: [sharer_user.id]
      )
    end

    body = mail_body(mail_for(sharer_user.email))
    expect_portal_url_in_body(body, portal_old)
    expect(body).not_to include(portal_new.host),
                        "pir: unexpectedly included #{portal_new.host}: #{body}"
  end
end
