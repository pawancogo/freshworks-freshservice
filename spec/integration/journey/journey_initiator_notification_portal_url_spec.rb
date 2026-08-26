# frozen_string_literal: true

require_relative '../../integration_spec_helper'
require_relative '../../support/mock_smtp'

# Integration: POST /api/channel/employee_journeys/notification/send (JRN_INITIATED) renders
# {{journey.support_portal_url}} using portal resolution for the journey initiator (requester).
#
# - Single-portal / no recipient host: URL uses the account host (Journeys::JourneyDrop).
# - Multi-portal ITSM: URL uses the resolved portal host for the requester + journey workspace.
RSpec.describe 'Journey initiator notification portal URL (JRN_INITIATED)', type: :request do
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

  def ensure_initiator_template_with_portal_placeholder!
    gw = @account.global_workspace_from_cache
    en = Itil::EmailNotification.find_by(
      account_id: @account.id,
      workspace_id: gw.display_id,
      notification_type: Itil::EmailNotificationConstants::JRN_INITIATED
    )
    return unless en

    en.update_columns(
      requester_notification: true,
      requester_subject_template: 'Journey started {{journey.id}}',
      requester_template: '<p>Track your request: {{journey.support_portal_url}}</p>'
    )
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

  def post_journey_initiated!(journey_id:)
    post(
      notification_path,
      params: {
        type: Itil::EmailNotificationConstants::JRN_INITIATED,
        ids: journey_id.to_s,
        entity_type: 'journey_request'
      }.to_json,
      headers: headers
    )
  end

  describe 'POST /api/channel/employee_journeys/notification/send (journey_request, JRN_INITIATED)' do
    before do
      make_account_current
      teardown_multi_portal_itsm_account_setup!
      @agent = Account.current.users.find_by(email: 'sample@freshservice.com') ||
              Account.current.users.where(helpdesk_agent: true).first!
      enable_feature(:journeys)
      ensure_initiator_template_with_portal_placeholder!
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

    context 'when ITSM multi-portal metadata is not applied (single portal or metadata skipped)' do
      let(:requester) { add_new_user(@account, helpdesk_agent: false) }
      let(:workspace) { @account.workspaces.primary_workspace }
      let(:journey_display_id) { 80_000 + rand(500) }

      before do
        group = create_group(@account, { name: "journey_jrn_grp_#{SecureRandom.hex(4)}" })
        group.agent_groups.create(user_id: @agent.id, group_id: group.id)

        @journey_record = Journey.new(
          id: journey_display_id,
          account_id: @account.id,
          title: 'Portal URL integration journey',
          owner_id: @agent.id,
          requester_id: requester.id,
          requested_for_id: requester.id,
          group_id: group.id,
          workspace_id: workspace.display_id,
          display_id: journey_display_id,
          human_display_id: "JR-#{journey_display_id}",
          status: 'open'
        )
        allow(Journeys::ApiHelper).to receive(:fetch_journey_requests)
          .with(journey_display_id.to_s, false)
          .and_return([@journey_record])
      end

      it 'sends the initiator email with support URL on the account host', testID: 'TC-61819357' do
        Sidekiq::Testing.inline! do
          post_journey_initiated!(journey_id: journey_display_id)
        end

        expect(response).to have_http_status(:accepted)
        mail = @mock_smtp.delivered_mails.find { |m| m.to&.include?(requester.email) }
        expect(mail).to be_present
        body = mail.html_part&.body&.to_s || mail.body.to_s
        expected = "#{@account.url_protocol}://#{@account.host}/support/journey_requests/#{journey_display_id}"
        expect(body).to include(expected)
      end
    end

    # Multi-portal: Itil::Notifier passes resolve_template_metadata (registers[:recipient_host]) into Liquid;
    # Journeys::JourneyDrop#support_portal_url reads that host when esm_multiple_portals_itsm? is on.
    context 'when multiple portals ITSM is enabled and the requester maps to a secondary portal' do
      let(:requester) { add_new_user(@account, helpdesk_agent: false) }
      let(:workspace) { @account.workspaces.primary_workspace }
      let(:journey_display_id) { 81_000 + rand(500) }
      let(:secondary_host) { "secondary-journey-#{SecureRandom.hex(4)}.example.test" }

      before do
        make_account_current do
          setup_multiple_portals_account
        end
        host! @account.full_domain

        # setup_multiple_portals_account maps the main portal to the global workspace; that adds the main
        # portal ID to every workspace's portal_ids_with_global_mapping. For this example we need the
        # journey workspace to resolve only to the secondary portal (otherwise :requester picks oldest).
        WorkspaceSharedSetting.where(
          account_id: @account.id,
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal]
        ).delete_all

        @secondary_portal = Portal.create!(
          name: "Journey URL portal #{SecureRandom.hex(4)}",
          account_id: @account.id,
          portal_url: secondary_host,
          main_portal: false,
          ssl_enabled: false,
          language: 'en'
        )

        # Requester resolves to portals they are explicitly mapped to (specific access).
        UserPortalMapping.create!(account_id: @account.id, user_id: requester.id, portal_ids: [@secondary_portal.id])

        # Journey workspace is only served by the secondary portal so :requester resolution picks it.
        WorkspaceSharedSetting.where(account_id: @account.id, workspace_id: workspace.display_id).delete_all
        WorkspaceSharedSetting.create!(
          account_id: @account.id,
          workspace_id: workspace.display_id,
          setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
          setting_id: @secondary_portal.id,
          created_by: @agent.id
        )

        # portal_ids_with_global_mapping is memoized on the Workspace instance; it was computed on first
        # use (before we rewrote mappings) and would otherwise keep stale portal IDs for Email::PortalResolver.
        workspace.instance_variable_set(:@portal_ids_with_global_mapping, nil)
      end

      it 'resolves initiator template metadata to the secondary portal host for requester + workspace', testID: 'TC-61819357' do
        expect(Account.current.multiple_portals_itsm_enabled?).to be(true)

        req = requester.reload
        ws = workspace.reload
        ws.instance_variable_set(:@portal_ids_with_global_mapping, nil)
        expect(ws.portal_ids_with_global_mapping).to include(@secondary_portal.id)

        meta = WorkspaceStrategies::Helpers::PlaceholderMethods.fetch(
          'resolve_template_metadata',
          req,
          workspace: ws,
          resolution_type: :requester,
          requester: req
        )
        expect(meta.dig(:registers, :recipient_host)).to eq(secondary_host)

        resolved = Email::PortalResolver.resolve(
          resolution_type: :requester,
          recipient: req,
          workspace: ws,
          requester: req
        )
        expect(resolved&.id).to eq(@secondary_portal.id)

        journey = Journey.new(display_id: journey_display_id, workspace_id: ws.display_id)
        allow(journey).to receive(:workspace).and_return(ws)
        drop = Journeys::JourneyDrop.new(journey)
        ctx = Liquid::Context.new({}, {}, meta[:registers] || {})
        drop.context = ctx
        expect(drop.support_portal_url).to eq("#{@account.url_protocol}://#{secondary_host}/support/journey_requests/#{journey_display_id}")
      end
    end
  end
end
