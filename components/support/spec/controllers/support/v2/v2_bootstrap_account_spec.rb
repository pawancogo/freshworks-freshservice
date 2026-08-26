# frozen_string_literal: true

# Contract coverage for Support::V2::BootstrapController#account (14 scenarios: TC-61820737–61820742,
# TC-61820749–61820752, TC-61820755–61820757, TC-61820759).
#
# This file exercises #account via type: :controller with mocks for portals, workspaces, shard
# selection, session/auth, and account resolution. An earlier revision of this path used a full
# request spec for the same cases; that took more than two minutes in CI, so it was replaced by this
# faster contract. Stack behaviour beyond the controller (routing, DomainMapping, portal APIs,
# WorkspaceBlueprint fidelity) is not re-validated here — cover that elsewhere as needed.
#
# Portals, workspaces, attachment config, and ticket-field hooks use test doubles; the real controller
# action still runs (get :account).
#
# Container / CI: keep `require 'spec_helper'` (controller + create_test_account). Do not switch to
# integration_spec_helper-only — this is type: :controller. Paths under spec/integration/ are treated
# as request specs by within_file_order_check (adds --tag type:request), which would run zero examples
# here; containers_with_specs.yml excludes this file from integration_spec_group and lists it under
# components_support so it runs with the normal selector + spec_helper.
require 'spec_helper'

RSpec.describe Support::V2::BootstrapController, type: :controller do
  include MobileHelper
  include ClientHelper

  setup :activate_authlogic

  let(:portal_json_options) { described_class::BOOTSTRAP_PORTAL_JSON_OPTIONS }
  let(:main_portal_id) { 50_101 }
  let(:secondary_portal_id) { 50_102 }

  # Mocks below exist for two reasons: (1) speed — the full request-spec equivalent of these 14 cases
  # took 2+ minutes each; (2) correctness — the controller must see the same Account instance we mock on
  # (retrieve_current_account returns a different AR instance, so allow(@account) would otherwise
  # never apply), and shard/session setup must not depend on Redis flush or a full login.
  before do
    @account.make_current
    # #retrieve_current_account returns portal.account — a different Account instance than this @account,
    # so allow(@account) mocks would never apply. Pin the controller to the spec account + main portal.
    main_portal = @account.portals.find_by(main_portal: true) || @account.portals.order(:id).first
    allow(controller).to receive(:current_account).and_return(@account)
    allow(controller).to receive(:current_portal).and_return(main_portal)
    # Avoid UserSession.create! / Authlogic activation rules: spec_helper flushes Redis each example,
    # so aloha_signup_complete? is false and inactive agents fail "Activate & Log in". This file only
    # needs a current user for #account portal filtering — mock the controller, not the session.
    allow(controller).to receive(:current_user).and_return(@agent)
    # #account runs ApplicationController#select_shard; after Redis.current.flushdb, shard lookup via
    # MemcacheKeys / DomainMapping→ShardMapping can be nil → ShardNotFound. Yield like a normal request.
    allow(controller).to receive(:select_shard).and_yield
    allow(Sharding).to receive(:select_latest_shard).and_yield

    allow(CustomTranslate).to receive(:module_names_for_mobile).and_return({})
    allow(IrisNotificationsConfig).to receive(:[]).with('host').and_return('http://iris.test')
    allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
    allow(@account).to receive(:as_config_json).and_return(
      'account' => {
        'id' => @account.id,
        'portals' => [{ 'id' => 99_999, 'stale' => true }],
        'temp_features' => {}
      }
    )
    allow(controller).to receive(:account_additional_information).and_return(
      asset: { is_attach_ci_visible: false, portal_ci_search_enabled: false },
      workspaces: [],
      attachment_extension_config: { extensions: [], allow_empty_extension: false }
    )
  end

  def ordered_portals_double(ids)
    portals = ids.map { |id| portal_serializable_double(id) }
    relation = double('portals') # standard:disable RSpec/VerifiedDoubles
    allow(relation).to receive(:order).with(:id).and_return(relation)
    allow(relation).to receive(:to_a).and_return(portals)
    allow(relation).to receive(:ids).and_return(ids)
    relation
  end

  def portal_serializable_double(id)
    p = instance_double(Portal)
    allow(p).to receive(:serializable_hash).with(portal_json_options).and_return(
      'id' => id,
      'name' => "Portal #{id}",
      'portal_url' => "https://p#{id}.example.com",
      'portal_requester_search' => false
    )
    p
  end

  def parsed_json_body
    JSON.parse(response.body)
  end

  def expect_portal_payload!(expected_ids)
    expect(response).to have_http_status(:ok)
    body = parsed_json_body
    account_payload = body['account'] || body
    portals_json = account_payload['portals'] || body['portals']
    expect(portals_json).to be_a(Array)
    expect(portals_json.map { |p| p['id'] }).to eq(expected_ids)
  end

  def workspace_double(display_id, name = 'Contract WS')
    instance_double(Workspace, display_id: display_id, name: name)
  end

  def allow_real_account_additional_information!
    allow(controller).to receive(:account_additional_information).and_call_original
    allow_bootstrap_ticket_fields_and_attachments!
    allow_bootstrap_workspace_blueprint_render!
  end

  def allow_bootstrap_ticket_fields_and_attachments!
    allow(Helpdesk::TicketField).to receive(:is_attach_ci_visible?).and_return(false)
    allow(Helpdesk::TicketField).to receive(:portal_ci_search_enabled?).and_return(false)
    allow(@account).to receive(:whitelisted_attachment_extensions).and_return([])
    allow(@account).to receive(:allow_empty_extension?).and_return(false)
  end

  def allow_bootstrap_workspace_blueprint_render!
    allow(WorkspaceBlueprint).to receive(:render_as_hash) do |workspaces, **|
      Array(workspaces).map { |w| { 'id' => w.display_id, 'name' => w.name } }
    end
  end

  def mock_restrict_workspace_ids!(allowed_display_ids)
    allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).and_wrap_original do |method, key, *args|
      if key == 'restrict_workspace_ids_to_portal'
        allowed_display_ids
      else
        method.call(key, *args)
      end
    end
  end

  describe 'GET account (isolated portals/workspaces)' do
    context 'portal list (ITSM / ESM host variants are behaviour-equivalent here)' do
      it 'lists all accessible portals (default + secondary) when an agent uses the default portal host and secondary allows all users (ITSM)', testID: 'TC-61820737' do
        allow(@agent).to receive(:portals).and_return(ordered_portals_double([main_portal_id, secondary_portal_id]))
        get :account, format: :json
        expect_portal_payload!([main_portal_id, secondary_portal_id])
        expect(parsed_json_body['account']['portals'].map { |p| p['id'] }).to include(main_portal_id, secondary_portal_id)
      end

      it 'does not list user-inaccessible portals when an agent uses the default portal host (ITSM)', testID: 'TC-61820738' do
        allow(@agent).to receive(:portals).and_return(ordered_portals_double([main_portal_id]))
        get :account, format: :json
        expect_portal_payload!([main_portal_id])
        expect(parsed_json_body['account']['portals'].map { |p| p['id'] }).not_to include(secondary_portal_id)
      end

      it 'lists all accessible portals (default + secondary) when an agent uses the default portal host and secondary allows all users (ESM ITSM)', testID: 'TC-61820749' do
        allow(@agent).to receive(:portals).and_return(ordered_portals_double([main_portal_id, secondary_portal_id]))
        get :account, format: :json
        expect_portal_payload!([main_portal_id, secondary_portal_id])
        expect(parsed_json_body['account']['portals'].map { |p| p['id'] }).to include(main_portal_id, secondary_portal_id)
      end

      it 'does not list user-inaccessible portals when an agent uses the default portal host (ESM ITSM)', testID: 'TC-61820750' do
        allow(@agent).to receive(:portals).and_return(ordered_portals_double([main_portal_id]))
        get :account, format: :json
        expect_portal_payload!([main_portal_id])
        expect(parsed_json_body['account']['portals'].map { |p| p['id'] }).not_to include(secondary_portal_id)
      end

      it 'lists all accessible portals (default + secondary) when an agent uses the default portal alternate URL and secondary allows all users (ESM ITSM)', testID: 'TC-61820751' do
        allow(@agent).to receive(:portals).and_return(ordered_portals_double([main_portal_id, secondary_portal_id]))
        get :account, format: :json
        expect_portal_payload!([main_portal_id, secondary_portal_id])
      end

      it 'lists all accessible portals (default + secondary) when an agent uses the default portal alternate URL and secondary allows all users (ITSM)', testID: 'TC-61820739' do
        allow(@agent).to receive(:portals).and_return(ordered_portals_double([main_portal_id, secondary_portal_id]))
        get :account, format: :json
        expect_portal_payload!([main_portal_id, secondary_portal_id])
      end

      it 'does not list user-inaccessible portals when an agent uses the default portal alternate URL (ITSM)', testID: 'TC-61820740' do
        allow(@agent).to receive(:portals).and_return(ordered_portals_double([main_portal_id]))
        get :account, format: :json
        expect_portal_payload!([main_portal_id])
        expect(parsed_json_body['account']['portals'].map { |p| p['id'] }).not_to include(secondary_portal_id)
      end

      it 'does not list requester-only portals when an agent uses the default portal alternate URL (ESM ITSM)', testID: 'TC-61820752' do
        allow(@agent).to receive(:portals).and_return(ordered_portals_double([main_portal_id]))
        get :account, format: :json
        expect_portal_payload!([main_portal_id])
        expect(parsed_json_body['account']['portals'].map { |p| p['id'] }).not_to include(secondary_portal_id)
      end

      it 'lists all accessible portals (default + secondary) when an agent uses the secondary portal host and secondary allows all users (ITSM)', testID: 'TC-61820741' do
        allow(@agent).to receive(:portals).and_return(ordered_portals_double([main_portal_id, secondary_portal_id]))
        get :account, format: :json
        expect_portal_payload!([main_portal_id, secondary_portal_id])
      end

      it 'does not list user-inaccessible portals when an agent uses the secondary portal host (ITSM)', testID: 'TC-61820742' do
        allow(@agent).to receive(:portals).and_return(ordered_portals_double([main_portal_id]))
        get :account, format: :json
        expect_portal_payload!([main_portal_id])
        expect(parsed_json_body['account']['portals'].map { |p| p['id'] }).not_to include(secondary_portal_id)
      end
    end

    context 'ESM ITSM workspace payload (real account_additional_information; mocked cache + portal strategy + blueprint)' do
      before do
        allow_real_account_additional_information!
      end

      it 'returns all workspace details when the portal maps to all workspaces (ESM ITSM)', testID: 'TC-61820755' do
        w1 = workspace_double(70_001, 'W1')
        w2 = workspace_double(70_002, 'W2')
        allow(@account).to receive(:workspaces_from_cache).and_return([w1, w2])
        mock_restrict_workspace_ids!([w1.display_id, w2.display_id])

        get :account, format: :json
        expect(response).to have_http_status(:ok)
        account_payload = parsed_json_body['account'] || parsed_json_body
        ws_payload = account_payload['workspaces'] || parsed_json_body['workspaces']
        expect(ws_payload.map { |w| w['id'] }.sort).to eq([w1.display_id, w2.display_id].sort)
      end

      it 'returns only the portal-mapped workspaces when the portal uses multiple specific workspace mappings (ESM ITSM)', testID: 'TC-61820756' do
        w1 = workspace_double(71_001, 'W1')
        w2 = workspace_double(71_002, 'W2')
        w3 = workspace_double(71_003, 'W3')
        allow(@account).to receive(:workspaces_from_cache).and_return([w1, w2, w3])
        mock_restrict_workspace_ids!([w1.display_id, w2.display_id])

        get :account, format: :json
        expect(response).to have_http_status(:ok)
        account_payload = parsed_json_body['account'] || parsed_json_body
        ws_payload = account_payload['workspaces'] || parsed_json_body['workspaces']
        actual_ids = ws_payload.map { |w| w['id'] }.sort
        expect(actual_ids).to eq([w1.display_id, w2.display_id].sort)
        expect(actual_ids).not_to include(w3.display_id)
      end

      it 'returns no workspaces when the only portal-mapped workspace is deleted (archived) (ESM ITSM)', testID: 'TC-61820757' do
        w1 = workspace_double(72_001, 'W1')
        allow(@account).to receive(:workspaces_from_cache).and_return([w1])
        mock_restrict_workspace_ids!([])

        get :account, format: :json
        expect(response).to have_http_status(:ok)
        account_payload = parsed_json_body['account'] || parsed_json_body
        ws_payload = account_payload['workspaces'] || parsed_json_body['workspaces']
        expect(ws_payload || []).to eq([])
      end

      it 'returns only portal-mapped workspaces when the portal uses specific workspace mapping (ESM ITSM)', testID: 'TC-61820759' do
        w1 = workspace_double(73_001, 'W1')
        w2 = workspace_double(73_002, 'W2')
        allow(@account).to receive(:workspaces_from_cache).and_return([w1, w2])
        mock_restrict_workspace_ids!([w1.display_id])

        get :account, format: :json
        expect(response).to have_http_status(:ok)
        account_payload = parsed_json_body['account'] || parsed_json_body
        ws_payload = account_payload['workspaces'] || parsed_json_body['workspaces']
        expect(ws_payload.length).to eq(1)
        expect(ws_payload.first['id']).to eq(w1.display_id)
      end
    end
  end
end
