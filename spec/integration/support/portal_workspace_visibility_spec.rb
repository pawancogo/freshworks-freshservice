# frozen_string_literal: true

require_relative '../../integration_spec_helper'

# Integration tests for support portal workspace visibility: items in portal-mapped workspaces
# appear in portal lists; moving to an unmapped workspace hides them (from_portal_workspaces).
#
# Run by module, for example:
#   bundle exec rspec spec/integration/support/portal_workspace_visibility_spec.rb:79   # Tickets
#   bundle exec rspec spec/integration/support/portal_workspace_visibility_spec.rb -e "Changes"
#   bundle exec rspec spec/integration/support/portal_workspace_visibility_spec.rb -e "Service catalog"
#   bundle exec rspec spec/integration/support/portal_workspace_visibility_spec.rb -e "Announcements"

RSpec.describe 'Support Portal Workspace Visibility', type: :request do
  include PortalApiHelpers
  include TicketHelper
  include Itil::ChangeHelper
  include Itil::RequesterGroupHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) do
    {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json',
      'HTTP_HOST' => 'localhost.freshgenie.com'
    }
  end

  let(:account) { Account.current }

  before_all do
    make_account_current do
      setup_multiple_portals_account
      Account.current.enable_support_v2 unless Account.current.support_v2_enabled?
    end
  end

  before do
    @account = account
    setup_portal_assumptions
    headers['HTTP_COOKIE'] = generate_cookie(requester)
    ensure_domain_mapping
  end

  # Ensure DomainMapping exists for support v2 routing
  def ensure_domain_mapping
    return if DomainMapping.exists?(domain: 'localhost.freshgenie.com')
    DomainMapping.find_or_create_by!(domain: 'localhost.freshgenie.com') do |dm|
      dm.account_id = account.id
      dm.portal_id = account.main_portal_from_cache&.id
    end
  end

  # RFC on support portal requires portal configs + requester in an allowed group
  # (see Support::ChangesController#can_access_change).
  def enable_portal_request_for_change_for_requester!(requester_user)
    current_account = account
    current_account.make_current
    enable_request_for_change_feature!(current_account)

    requester_group = add_manual_requester_group(
      current_account,
      requester_id: [requester_user.id],
      name_prefix: "portal_ws_vis_rfc_#{SecureRandom.hex(4)}_"
    )

    configure_request_for_change_access!(current_account, requester_group)
    requester_user.reload
    requester_group
  end

  def enable_request_for_change_feature!(current_account)
    return if current_account.features_included?(:request_for_change)

    current_account.features.request_for_change.create
  end

  def configure_request_for_change_access!(current_account, requester_group)
    return configure_request_for_change_via_portal!(current_account, requester_group) if current_account.mee_multiple_portals_erm?

    configure_request_for_change_via_account_settings!(current_account, requester_group)
  end

  def configure_request_for_change_via_portal!(current_account, requester_group)
    portal = current_account.main_portal_from_cache
    portal.update!(
      configs: (portal.configs || {}).deep_merge(
        request_for_change: true,
        change_request_group_ids: [requester_group.id]
      )
    )
    portal.clear_portal_cache if portal.respond_to?(:clear_portal_cache)
  end

  def configure_request_for_change_via_account_settings!(current_account, requester_group)
    additional_settings = current_account.account_additional_settings ||
                          current_account.create_account_additional_settings!(additional_settings: {})
    settings = (additional_settings.additional_settings || {}).deep_dup
    settings[:change_request_group_ids] = [requester_group.id]
    additional_settings.update!(additional_settings: settings)
    current_account.clear_account_additional_settings_from_cache
  end

  # FactoryBot agent creates use UserCreateService; with multi-portal ITSM enabled that can call
  # FreshID user create (User#freshid_v2_create_user?) and portal sync callbacks. Integration
  # tests stub FreshID portal HTTP but not user-org APIs — skip FID create and no-op sync.
  def stub_support_portal_agent_freshid_side_effects!
    allow_any_instance_of(User).to receive(:sync_portal_mappings_with_freshid).and_return(true)
    allow_any_instance_of(User).to receive(:sync_portal_mappings_with_search_service).and_return(true)
    # Factory/slim agent creates still run UserCreateService; skip_freshid on the model is not always enough.
    allow_any_instance_of(User).to receive(:freshid_v2_create_user?).and_return(false)
    allow_any_instance_of(User).to receive(:create_freshid_v2_user).and_return(true)
    # user_roles after_add → touch_role_change_for_add → collect_role_changes uses usr_role.role.
    # Role is default_scoped to Account.current; in some callback timings Account.current can mismatch
    # and belongs_to :role resolves nil → NoMethodError on role.id. Skip for portal visibility examples.
    allow_any_instance_of(User).to receive(:touch_role_change_for_add).and_return(nil)
    allow_any_instance_of(User).to receive(:touch_role_change_for_remove).and_return(nil)
  end

  # Bare FactoryBot user+helpdesk_agent often fails in create_agent (agent.save!) without roles/schedules.
  # add_agent matches production-style setup used across the suite.
  def create_support_portal_test_agent!(account, email_prefix)
    account.make_current
    it_role = account.roles.find_by(name: 'IT Agent') || account.roles.find_by(name: 'Account Admin')
    raise 'no IT Agent or Account Admin role for create_support_portal_test_agent!' unless it_role

    add_agent(
      account,
      email: "#{email_prefix}_#{SecureRandom.hex(6)}@example.test",
      role: it_role.id,
      agent: true
    )
  end

  # WorkspacesHelper#add_agent_to_workspace only passes role_id + workspace_id (no scope) and creates an ad-hoc Role;
  # Use a full role_hash (scope + group_id) like add_agent. Pass +account+ explicitly so Account.current matches.
  def grant_agent_workspace_access!(user, account:, workspace_display_id:)
    account.make_current
    role = account.roles.find_by(name: 'IT Agent') || account.roles.find_by(name: 'Account Admin')
    raise 'grant_agent_workspace_access!: missing IT Agent / Account Admin role' unless role

    RoleAssignmentService::Create.new(
      role_hash: {
        role_id: role.id,
        workspace_id: workspace_display_id,
        scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'],
        group_id: nil
      },
      user_obj: user
    ).call
    user.workspace_privileges.find_or_create_by!(workspace_id: workspace_display_id)
    user.reload
    user.clear_cache if user.respond_to?(:clear_cache)
  end

  # Configure main portal to map only the target workspace.
  def configure_portal_for_workspace_only(portal, workspace_display_id)
    # Remove global and other workspace mappings
    portal.workspace_shared_settings.where.not(workspace_id: workspace_display_id).delete_all
    # Ensure our workspace is mapped
    return if portal.workspace_shared_settings.exists?(workspace_id: workspace_display_id)

    portal.workspace_shared_settings.create!(
      workspace_id: workspace_display_id,
      setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
      setting_id: portal.id,
      created_by: admin_user.id
    )
  end

  def create_workspace_via_api!(name)
    create_workspace_with_state_via_api!(name, state: 'active')
  end

  def create_workspace_with_state_via_api!(name, state:)
    admin_headers = headers.dup
    admin_headers['HTTP_COOKIE'] = generate_cookie(admin_user)
    payload = {
      workspace: { name: name, template_type: 'legal', state: state },
      meta: { seed_data: false },
      user_ids: [admin_user.id]
    }
    post '/api/_/workspaces', params: payload, as: :json, headers: admin_headers
    return nil unless response.status == 201
    ws_id = JSON.parse(response.body)['workspace']['id']
    Account.current.workspaces.find_by(display_id: ws_id)
  end

  def ensure_non_global_workspace!(name_prefix:)
    workspace = account.workspaces.visible.active_workspaces.where.not(template_type: Workspace::TEMPLATE_TYPE[:global]).first
    return workspace if workspace.present?

    create_workspace_with_state_via_api!("#{name_prefix} #{SecureRandom.hex(4)}", state: 'active')
  end

  describe 'Tickets' do
    let(:requester) { add_new_user(account) }

    describe 'when workspace is mapped to the portal' do
      it 'displays ticket raised in a portal-mapped workspace', testID: 'TC-61803953' do
        visible_workspaces = account.workspaces.visible.where.not(template_type: Workspace::TEMPLATE_TYPE[:global])
        if visible_workspaces.empty?
          create_workspace_via_api!("WS #{SecureRandom.hex(4)}")
          visible_workspaces = account.workspaces.reload.visible.where.not(template_type: Workspace::TEMPLATE_TYPE[:global])
        end
        workspace = visible_workspaces.first
        skip 'Requires a non-global workspace' if workspace.blank?

        ws_id = workspace.display_id
        configure_portal_for_workspace_only(account.main_portal, ws_id)

        ticket = create_ticket(
          requester_id: requester.id,
          workspace_id: ws_id,
          subject: "Mapped portal workspace ticket #{SecureRandom.hex(4)}"
        )

        get '/support/v2/tickets', headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        ticket_ids = json['tickets']&.map { |t| (t['display_id'] || t['id']).to_s } || []
        expect(ticket_ids).to include(ticket.display_id.to_s)
      end
    end

    describe 'when ticket is moved to an unmapped workspace' do
      it 'ticket no longer visible on portal after move to unmapped workspace', testID: 'TC-61803925' do
        visible_workspaces = account.workspaces.visible.where.not(template_type: Workspace::TEMPLATE_TYPE[:global])
        if visible_workspaces.size < 2
          create_workspace_via_api!("WS #{SecureRandom.hex(4)}")
          visible_workspaces = account.workspaces.reload.visible.where.not(template_type: Workspace::TEMPLATE_TYPE[:global])
        end
        workspace_one = visible_workspaces.first
        workspace_two = visible_workspaces.second
        skip 'Requires at least 2 non-global workspaces' if workspace_two.blank?

        main_portal = account.main_portal
        ws1_id = workspace_one.display_id
        ws2_id = workspace_two.display_id

        # Map main portal only to workspace 1
        configure_portal_for_workspace_only(main_portal, ws1_id)

        # Create ticket in workspace 1 (mapped to portal)
        ticket = create_ticket(
          requester_id: requester.id,
          workspace_id: ws1_id,
          subject: "Visibility test #{SecureRandom.hex(4)}"
        )

        # List tickets via support portal – ticket should be visible
        get '/support/v2/tickets', headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        ticket_ids = json['tickets']&.map { |t| (t['display_id'] || t['id']).to_s } || []
        expect(ticket_ids).to include(ticket.display_id.to_s)

        # Move ticket to workspace 2 (not mapped to portal)
        ticket.update!(workspace_id: ws2_id)

        # List tickets again – ticket should NOT be visible
        get '/support/v2/tickets', headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        ticket_ids_after = json['tickets']&.map { |t| (t['display_id'] || t['id']).to_s } || []
        expect(ticket_ids_after).not_to include(ticket.display_id.to_s)
      end
    end
  end

  describe 'Changes' do
    let(:requester) { add_new_user(account) }

    before do
      account.make_current
      # index uses render_response(JSON) only when support_v2_enabled?; legacy branch is HTML-only → 406 for JSON Accept.
      allow_any_instance_of(Account).to receive(:support_v2_enabled?).and_return(true)
      enable_portal_request_for_change_for_requester!(requester)
    end

    describe 'when workspace is mapped to the portal' do
      it 'displays change raised in a portal-mapped workspace', testID: 'TC-61803956' do
        visible_workspaces = account.workspaces.visible.where.not(template_type: Workspace::TEMPLATE_TYPE[:global])
        if visible_workspaces.empty?
          create_workspace_via_api!("WS #{SecureRandom.hex(4)}")
          visible_workspaces = account.workspaces.reload.visible.where.not(template_type: Workspace::TEMPLATE_TYPE[:global])
        end
        workspace = visible_workspaces.first
        skip 'Requires a non-global workspace' if workspace.blank?

        ws_id = workspace.display_id
        configure_portal_for_workspace_only(account.main_portal, ws_id)

        change = create_change(requester_id: requester.id, workspace_id: ws_id)

        get '/support/changes', headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        change_ids = json['changes']&.map { |c| (c['display_id'] || c['id']).to_s } || []
        expect(change_ids).to include(change.display_id.to_s)
      end
    end

    describe 'when change is moved to an unmapped workspace' do
      it 'change no longer visible on portal after move to unmapped workspace', testID: 'TC-61803930' do
        visible_workspaces = account.workspaces.visible.where.not(template_type: Workspace::TEMPLATE_TYPE[:global])
        if visible_workspaces.size < 2
          create_workspace_via_api!("WS #{SecureRandom.hex(4)}")
          visible_workspaces = account.workspaces.reload.visible.where.not(template_type: Workspace::TEMPLATE_TYPE[:global])
        end
        workspace_one = visible_workspaces.first
        workspace_two = visible_workspaces.second
        skip 'Requires at least 2 non-global workspaces' if workspace_two.blank?

        main_portal = account.main_portal
        ws1_id = workspace_one.display_id
        ws2_id = workspace_two.display_id

        configure_portal_for_workspace_only(main_portal, ws1_id)

        change = create_change(requester_id: requester.id, workspace_id: ws1_id)

        get '/support/changes', headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        change_ids = json['changes']&.map { |c| (c['display_id'] || c['id']).to_s } || []
        expect(change_ids).to include(change.display_id.to_s)

        change.update!(workspace_id: ws2_id)

        get '/support/changes', headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        change_ids_after = json['changes']&.map { |c| (c['display_id'] || c['id']).to_s } || []
        expect(change_ids_after).not_to include(change.display_id.to_s)
      end
    end
  end

  describe 'Service catalog' do
    before { stub_support_portal_agent_freshid_side_effects! }

    describe 'published service items in draft workspaces (support portal)' do
      include ::Catalog::ItemHelper
      include RolesHelper
      include WorkspacesHelper

      let(:requester) { add_new_user(account) }

      def create_draft_workspace_via_api!(name)
        create_workspace_with_state_via_api!(name, state: 'draft')
      end

      def catalog_item_names_from_response
        json = JSON.parse(response.body)
        items = json.dig('items', 'catalog_items') || []
        items.map { |i| i['name'] }
      end

      it 'requesters do not see published service items from draft workspaces (tiles and search)', testID: 'TC-61803934' do
        workspace_one = create_draft_workspace_via_api!("PortalDraftA #{SecureRandom.hex(4)}")
        workspace_two = create_draft_workspace_via_api!("PortalDraftB #{SecureRandom.hex(4)}")
        skip 'Could not create draft workspaces for portal visibility test' if workspace_one.blank? || workspace_two.blank?

        [workspace_one, workspace_two].each do |ws|
          ws.reload
          ws.update!(state: Workspace::WORKSPACE_STATE[:draft]) unless ws.draft?
        end

        ws1_id = workspace_one.display_id
        ws2_id = workspace_two.display_id
        configure_portal_for_workspace_only(account.main_portal, ws1_id)

        category_ws1 = create_service_category(nil, account_id: account.id, workspace_id: ws1_id)
        item_ws1 = create_service_item(category_ws1.id, workspace_id: ws1_id,
                                       name: "ReqNoDraft #{SecureRandom.hex(6)}")

        category_ws2 = create_service_category(nil, account_id: account.id, workspace_id: ws2_id)
        item_ws2 = create_service_item(category_ws2.id, workspace_id: ws2_id,
                                       name: "ReqNoDraft2 #{SecureRandom.hex(6)}")

        headers['HTTP_COOKIE'] = generate_cookie(requester)

        get '/support/v2/catalog/items', headers: headers
        expect(response).to have_http_status(:ok)
        names = catalog_item_names_from_response
        expect(names).not_to include(item_ws1.name)
        expect(names).not_to include(item_ws2.name)

        get '/support/v2/catalog/items', params: { search_term: item_ws1.name }, headers: headers
        expect(response).to have_http_status(:ok)
        expect(catalog_item_names_from_response).not_to include(item_ws1.name)

        get '/support/v2/catalog/items', params: { search_term: item_ws2.name }, headers: headers
        expect(response).to have_http_status(:ok)
        expect(catalog_item_names_from_response).not_to include(item_ws2.name)
      end

      it 'agents with workspace access see mapped draft workspace items (tiles and search)', testID: 'TC-61803932' do
        workspace_one = create_draft_workspace_via_api!("PortalDraftC #{SecureRandom.hex(4)}")
        workspace_two = create_draft_workspace_via_api!("PortalDraftD #{SecureRandom.hex(4)}")
        skip 'Could not create draft workspaces for portal visibility test' if workspace_one.blank? || workspace_two.blank?

        [workspace_one, workspace_two].each do |ws|
          ws.reload
          ws.update!(state: Workspace::WORKSPACE_STATE[:draft]) unless ws.draft?
        end

        ws1_id = workspace_one.display_id
        ws2_id = workspace_two.display_id
        configure_portal_for_workspace_only(account.main_portal, ws1_id)

        category_ws1 = create_service_category(nil, account_id: account.id, workspace_id: ws1_id)
        item_ws1 = create_service_item(category_ws1.id, workspace_id: ws1_id,
                                       name: "AgVisWS1 #{SecureRandom.hex(6)}")

        category_ws2 = create_service_category(nil, account_id: account.id, workspace_id: ws2_id)
        item_ws2 = create_service_item(category_ws2.id, workspace_id: ws2_id,
                                       name: "AgVisWS2 #{SecureRandom.hex(6)}")

        agent_user = create_support_portal_test_agent!(account, 'portal_catalog_agent')
        grant_agent_workspace_access!(agent_user, account: account, workspace_display_id: ws1_id)
        agent_user.clear_cache

        headers['HTTP_COOKIE'] = generate_cookie(agent_user)

        get '/support/v2/catalog/items', headers: headers
        expect(response).to have_http_status(:ok)
        names = catalog_item_names_from_response
        expect(names).to include(item_ws1.name)
        expect(names).not_to include(item_ws2.name)

        get '/support/v2/catalog/items', params: { search_term: item_ws1.name }, headers: headers
        expect(response).to have_http_status(:ok)
        expect(catalog_item_names_from_response).to include(item_ws1.name)

        get '/support/v2/catalog/items', params: { search_term: item_ws2.name }, headers: headers
        expect(response).to have_http_status(:ok)
        expect(catalog_item_names_from_response).not_to include(item_ws2.name)
      end
    end
  end

  describe 'Announcements' do
    describe 'announcements moved to unmapped workspace are hidden from portal' do
      let(:requester) { add_new_user(account) }

      before do
        enable_feature(:forums) unless account.features_included?(:forums)
      end

      def announcement_titles_from_portal_index
        json = JSON.parse(response.body)
        (json['announcements'] || []).map { |a| a['title'] }
      end

      it 'announcement no longer visible on portal after move to unmapped workspace', testID: 'TC-61803950' do
        visible_workspaces = account.workspaces.visible.where.not(template_type: Workspace::TEMPLATE_TYPE[:global])
        if visible_workspaces.size < 2
          create_workspace_via_api!("WS #{SecureRandom.hex(4)}")
          visible_workspaces = account.workspaces.reload.visible.where.not(template_type: Workspace::TEMPLATE_TYPE[:global])
        end
        workspace_one = visible_workspaces.first
        workspace_two = visible_workspaces.second
        skip 'Requires at least 2 non-global workspaces' if workspace_two.blank?

        ws1_id = workspace_one.display_id
        ws2_id = workspace_two.display_id

        configure_portal_for_workspace_only(account.main_portal, ws1_id)

        title = "AnnUnmap #{SecureRandom.hex(6)}"
        announcement = FactoryBot.create(:announcement,
                                         user: admin_user,
                                         workspace_id: ws1_id,
                                         title: title,
                                         visibility: Itil::Announcement::VISIBILITY_BY_SYMBOL[:everyone],
                                         visible_in_portal: true,
                                         planned_start_date: Time.zone.now - 1.hour,
                                         planned_end_date: Time.zone.now + 1.day)
        FactoryBot.create(:post, user: admin_user, topic: announcement, body_html: 'Portal workspace move test')

        headers['HTTP_COOKIE'] = generate_cookie(requester)
        get '/support/v2/announcements', headers: headers
        expect(response).to have_http_status(:ok)
        expect(announcement_titles_from_portal_index).to include(title)

        announcement.update!(workspace_id: ws2_id)

        get '/support/v2/announcements', headers: headers
        expect(response).to have_http_status(:ok)
        expect(announcement_titles_from_portal_index).not_to include(title)
      end
    end

    describe 'announcements on support portal (mapped workspace + audience)' do
      include Itil::AnnouncementHelper
      include Itil::RequesterGroupHelper
      include GroupHelper
      include RolesHelper
      include WorkspacesHelper

      let(:requester) { add_new_user(account) }

      before do
        enable_feature(:forums) unless account.features_included?(:forums)
        # Multi-portal ITSM: agent UserCreateService + workspace assignment can hit FreshID / search.
        stub_support_portal_agent_freshid_side_effects!
      end

      def ensure_active_workspace_for_announcements!
        ensure_non_global_workspace!(name_prefix: 'AnnVis')
      end

      def announcement_titles_from_index
        json = JSON.parse(response.body)
        (json['announcements'] || []).map { |a| a['title'] }
      end

      def create_active_announcement!(workspace_display_id:, title:, visibility:, **opts)
        ann = FactoryBot.create(:announcement,
                                user: admin_user,
                                workspace_id: workspace_display_id,
                                title: title,
                                visibility: visibility,
                                visible_in_portal: true,
                                planned_start_date: Time.zone.now - 1.hour,
                                planned_end_date: Time.zone.now + 1.day)
        FactoryBot.create(:post, user: admin_user, topic: ann, body_html: opts[:body_html] || 'Integration announcement body')
        if opts[:requester_group_ids].present?
          ann.group_accessibles = opts[:requester_group_ids]
          ann.save!
        end
        if opts[:agent_group_ids].present?
          ann.agent_group_accessibles = opts[:agent_group_ids]
          ann.save!
        end
        ann
      end

      it 'shows everyone-targeted announcements to requesters and agents when workspace is mapped', testID: 'TC-61803946' do
        workspace = ensure_active_workspace_for_announcements!
        skip 'Could not resolve an active non-global workspace' if workspace.blank?

        ws_id = workspace.display_id
        configure_portal_for_workspace_only(account.main_portal, ws_id)

        title = "AnnEveryone #{SecureRandom.hex(6)}"
        create_active_announcement!(
          workspace_display_id: ws_id,
          title: title,
          visibility: Itil::Announcement::VISIBILITY_BY_SYMBOL[:everyone]
        )

        headers['HTTP_COOKIE'] = generate_cookie(requester)
        get '/support/v2/announcements', headers: headers
        expect(response).to have_http_status(:ok)
        expect(announcement_titles_from_index).to include(title)

        agent_user = create_support_portal_test_agent!(account, 'ann_everyone_agent')
        grant_agent_workspace_access!(agent_user, account: account, workspace_display_id: ws_id)
        agent_user.clear_cache

        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        get '/support/v2/announcements', headers: headers
        expect(response).to have_http_status(:ok)
        expect(announcement_titles_from_index).to include(title)
      end
    end
  end
end
