# frozen_string_literal: true

require_relative '../../integration_spec_helper'

# Integration tests for support portal ticket/change forms
# - Workspace option order after reorder (following workspaces.position)
# - Primary workspace form when workspace is not displayed to requesters but portal maps to primary

RSpec.describe 'Support portal ticket and change forms (field manager)', type: :request do
  include PortalApiHelpers
  include Itil::RequesterGroupHelper
  include WorkspaceTestHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:account) { Account.current }
  # integration_spec_helper before(:each) mutates headers — must exist for all examples (e.g. Changes)
  let(:headers) { json_headers }

  before_all do
    make_account_current do
      setup_multiple_portals_account
      ensure_multi_portal_flags_asserted!
      disable_single_workspace_mode!
      Account.current.enable_support_v2 unless Account.current.support_v2_enabled?
      ensure_default_ticket_and_change_workspace_fields!
      ensure_ticket_workspace_field_visible_for_reorder_examples
    end
  end

  # setup_portal_assumptions uses RSpec stubs; must not run in before_all (per RSpec mock lifecycle).
  # Workspace API setup uses those stubs; ensure_two_itsm_* is idempotent (cheap when already satisfied).
  before do
    setup_portal_assumptions
    ensure_two_itsm_workspaces_via_api!

    # Skip Sprockets/Sass compilation during HTML responses (layouts); speeds integration examples.
    allow_any_instance_of(ActionView::Base).to receive(:stylesheet_link_tag).and_return(+'')
    allow_any_instance_of(ActionView::Base).to receive(:javascript_include_tag).and_return(+'')
  end

  def ensure_multi_portal_flags_asserted!
    ac = Account.current
    expect(ac.esm_multiple_portals_itsm?).to be true
    expect(ac.mee_multiple_portals_erm?).to be true
    expect(ac.features_included?(:multiple_portals_itsm)).to be true
  end

  def disable_single_workspace_mode!
    ac = Account.current
    ads = ac.account_additional_settings || ac.create_account_additional_settings!(additional_settings: {})
    settings = (ads.additional_settings || {}).deep_dup
    settings[:single_workspace_mode] = false
    ads.update!(additional_settings: settings)
    ac.clear_account_additional_settings_from_cache
  end

  def ensure_default_ticket_and_change_workspace_fields!
    create_workspace_ticket_field
    create_change_workspace_field
    Account.current.clear_ticket_fields_from_cache
    Account.current.clear_change_fields_from_cache
  end

  def ensure_two_itsm_workspaces_via_api!
    ac = integration_test_account
    ac.make_current
    tries = 0
    while ac.reload.itsm_workspaces.visible.active_workspaces.count < 2
      tries += 1
      raise 'Could not provision second IT workspace for portal specs' if tries > 5

      create_itsm_workspace_via_admin_api!(name: "Portal forms IT #{SecureRandom.hex(4)}", account: ac)
    end
    ac.clear_workspaces_from_cache
  end

  def integration_test_account
    Account.current || Account.find_by!(full_domain: 'localhost.freshgenie.com')
  end

  def create_itsm_workspace_via_admin_api!(name:, account: nil)
    ac = account || integration_test_account
    ac.make_current
    admin = User.find_by!(email: 'sample@freshservice.com')
    hdrs = json_headers.merge(
      'HTTP_COOKIE' => generate_cookie(admin),
      'HTTP_X_REQUESTED_WITH' => 'XMLHttpRequest'
    )
    payload = {
      workspace: { name: name, template_type: 'it', state: 'active', primary: false },
      meta: { seed_data: false },
      user_ids: [admin.id]
    }
    # /api/_/admin/workspaces is not a route; private API is /api/_/workspaces (Admin::WorkspacesController)
    post '/api/_/workspaces', params: payload, as: :json, headers: hdrs
    expect(response).to have_http_status(:created),
                        -> { "Expected 201 creating workspace, got #{response.status}: #{response.body}" }
    # Request cycle can clear Account.current; always clear cache on the account we used
    ac.make_current
    ac.clear_workspaces_from_cache
  end

  def ensure_ticket_workspace_field_visible_for_reorder_examples
    ws_field = Account.current.ticket_fields.find_by(field_type: 'default_workspace')
    raise 'missing default_workspace ticket field' if ws_field.blank?

    ws_field.update!(visible_in_portal: true, editable_in_portal: true)
    Account.current.clear_ticket_fields_from_cache
  end

  def ensure_domain_mapping
    return if DomainMapping.exists?(domain: 'localhost.freshgenie.com')

    DomainMapping.find_or_create_by!(domain: 'localhost.freshgenie.com') do |dm|
      dm.account_id = account.id
      dm.portal_id = account.main_portal_from_cache&.id
    end
  end

  def map_main_portal_only_to!(workspace_display_id)
    portal = account.main_portal_from_cache
    portal.workspace_shared_settings.where.not(workspace_id: workspace_display_id).delete_all
    unless portal.workspace_shared_settings.exists?(workspace_id: workspace_display_id)
      portal.workspace_shared_settings.create!(
        workspace_id: workspace_display_id,
        setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
        setting_id: portal.id,
        created_by: admin_user.id
      )
    end
    portal.reload
  end

  def restore_main_portal_all_workspaces_mapping!
    ac = Account.current || Account.find_by!(full_domain: 'localhost.freshgenie.com')
    ac.make_current
    portal = ac.main_portal_from_cache
    portal.workspace_shared_settings.where(
      setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
      setting_id: portal.id
    ).delete_all
    setup_main_portal_workspace_mapping(ac)
    portal.reload
    # clear_portal_cache is for model callbacks (@all_changes); do not call on a plain reload
    ac.clear_workspaces_from_cache
  end

  def primary_workspace
    account.workspaces.find_by(primary: true) ||
      account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
  end

  def build_reorderlist_reversed_by_position
    workspaces = account.itsm_workspaces.visible.order(:position).to_a
    reorderlist = {}
    idx = 0
    while idx < workspaces.size
      reorderlist[workspaces[idx].id.to_s] = workspaces.size - idx
      idx += 1
    end
    reorderlist
  end

  def apply_workspace_reorder_via_ticket_form!(reorderlist)
    # xhr-style form post: do not send Content-Type application/json or Rails/Yajl parses the body as JSON
    # Use .js so Helpdesk::ReorderUtility responds with head :ok (HTML branch needs reorder_redirect_url on the controller).
    reorder_headers = {
      'HTTP_COOKIE' => generate_cookie(admin_user),
      'HTTP_X_REQUESTED_WITH' => 'XMLHttpRequest',
      'HTTP_HOST' => 'localhost.freshgenie.com',
      'Accept' => 'text/javascript, application/javascript, */*;q=0.01'
    }
    put '/ticket_fields/workspace_reorder.js', params: { reorderlist: reorderlist.to_json }, headers: reorder_headers
    expect(response).to have_http_status(:ok)
    ac = integration_test_account
    ac.make_current # request cycle clears Account.current; cache clears need Account.current.id
    ac.clear_ticket_fields_from_cache
    ac.clear_workspaces_from_cache
  end

  def enable_rfc_for_requester_group!(requester_group_id)
    account.features.request_for_change.create unless account.features_included?(:request_for_change)

    portal = account.main_portal_from_cache
    if account.mee_multiple_portals_erm?
      portal.update!(
        configs: (portal.configs || {}).deep_merge(
          request_for_change: true,
          change_request_group_ids: [requester_group_id]
        )
      )
      portal.clear_portal_cache if portal.respond_to?(:clear_portal_cache)
    else
      ads = account.account_additional_settings_from_cache
      if ads
        ads.additional_settings[:change_request_group_ids] = [requester_group_id]
        ads.save!
      end
    end
  end

  def json_headers
    {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json',
      'HTTP_HOST' => 'localhost.freshgenie.com'
    }
  end

  describe 'Tickets' do
    before do
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)
    end

    def fetch_support_new_ticket_json
      get '/support/v2/tickets/new', headers: headers
      expect(response).to have_http_status(:ok)
      JSON.parse(response.body)
    end

    def workspace_choice_ids_from_ticket_json(json)
      return [] unless json['workspace_field'] && json['workspace_field']['choices']

      json['workspace_field']['choices'].filter_map { |choice| choice['id'] }
    end

    describe 'workspace order (field manager)' do
      it 'TC-61804001: displays workspace dropdown in reordered order on support portal ticket form', testID: 'TC-61804001' do
        ensure_ticket_workspace_field_visible_for_reorder_examples

        account.make_current
        admin_user.reload

        json_before = fetch_support_new_ticket_json
        expect(json_before['workspace_field']).to be_present
        expect(json_before['workspace_field']['choices'].to_a.size).to be >= 2

        order_before = workspace_choice_ids_from_ticket_json(json_before)
        expect(order_before.size).to be >= 2

        reorderlist = build_reorderlist_reversed_by_position
        expect(reorderlist.size).to eq(order_before.size)

        apply_workspace_reorder_via_ticket_form!(reorderlist)

        json_after = fetch_support_new_ticket_json
        order_after = workspace_choice_ids_from_ticket_json(json_after)
        expect(order_after.size).to eq(order_before.size)
        expect(order_after).to eq(order_before.reverse)
      end
    end

  end

  describe 'Changes' do
    def ensure_change_workspace_field_visible_in_portal
      ws_field = account.change_fields.find_by(field_type: 'default_workspace')
      return unless ws_field

      # Itil::ChangeField#field_options= only merges when options["meta"] is present (string key).
      fo = ws_field.read_attribute(:field_options).present? ? JSON.parse(ws_field.read_attribute(:field_options)) : {}
      fo['meta'] ||= {}
      fo['meta']['visible_in_portal'] = true
      fo['meta']['editable_in_portal'] = true
      ws_field.update!(field_options: fo)
      account.clear_change_fields_from_cache
    end

    def workspace_ids_from_change_new_html(html)
      doc = Nokogiri::HTML(html)
      sel = doc.at_css('select#itil_change_workspace_id')
      return [] unless sel

      sel.css('option').filter_map do |opt|
        v = opt['value'].to_s
        next if v.blank?

        v.to_i
      end
    end

    def html_headers_for_rfc_user(user)
      {
        'Accept' => 'text/html',
        'HTTP_HOST' => 'localhost.freshgenie.com',
        'HTTP_COOKIE' => generate_cookie(user)
      }
    end

    describe 'workspace order (field manager)' do
      it 'displays workspace dropdown in reordered order on support portal change form', testID: 'TC-61804002' do
        expect(Workspace.multi_workspace_mode?).to be true
        # main_portal maps global workspace for "all IT workspaces"; portal.it_like_workspaces_count is 0 in that mode
        expect(account.itsm_workspaces.visible.active_workspaces.count).to be >= 2

        @account = account
        account.make_current
        ensure_change_workspace_field_visible_in_portal

        requester_group = add_requester_group(account)
        rfc_requester = User.find(requester_group.requester_group_mappings.first.requester_id)
        enable_rfc_for_requester_group!(requester_group.id)

        hdrs = html_headers_for_rfc_user(rfc_requester)

        ensure_domain_mapping
        get '/support/changes/new', headers: hdrs
        expect(response).to have_http_status(:ok)
        expect(response.body).to include('itil_change_workspace_id')

        order_before = workspace_ids_from_change_new_html(response.body)
        expect(order_before.size).to be >= 2

        reorderlist = build_reorderlist_reversed_by_position

        apply_workspace_reorder_via_ticket_form!(reorderlist)

        get '/support/changes/new', headers: hdrs
        expect(response).to have_http_status(:ok)
        order_after = workspace_ids_from_change_new_html(response.body)
        expect(order_after.size).to eq(order_before.size)
        expect(order_after).to eq(order_before.reverse)
      end
    end

  end
end
