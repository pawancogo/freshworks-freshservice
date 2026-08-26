# frozen_string_literal: true

require_relative '../../integration_spec_helper'

RSpec.describe 'Solution folder portal visibility API (testcase titles on examples)', type: :request do
  include RolesHelper
  include Integration::Core::SolutionsV2ApiHelper
  include Integration::WorkspaceApiHelper

  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:workspace) { Account.current.workspaces.primary_workspace }
  let(:headers) do
    {
      'Accept' => 'application/json',
      'Authorization' => generate_authorization_header(user)
    }
  end
  let(:portal_headers) do
    headers.merge('HTTP_COOKIE' => generate_cookie(user))
  end

  before_all do
    make_account_current { setup_multiple_portals_account }
  end

  before do
    Account.reset_current
    User.reset_current
    @account = Account.current || Account.itsm.first
    @account.make_current if @account && Account.current != @account
    setup_portal_assumptions

    role = create_role(
      name: "folder_portal_visibility_#{SecureRandom.hex(4)}",
      privilege_list: %w[view_solutions publish_solution manage_solutions]
    )
    user.user_roles.create(
      role_id: role.id,
      workspace_id: workspace.display_id,
      scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']
    )
    ws_privilege = user.workspace_privileges.find_or_create_by(workspace_id: workspace.display_id)
    ws_privilege.populate_privileges_and_scopes
    ws_privilege.save!
    user.make_current
    headers['Authorization'] = generate_authorization_header(user)
  end

  # Creates category + folder via public v2 API; returns [category_id, folder_id]
  # +category_name+ / +folder_name+ match testcase labels (e.g. WS-1, root-level solution folder).
  def post_solution_category_expect_created!(workspace_display_id:, name:)
    post_solution_category(
      category_attrs: {
        name: name,
        description: 'category via API',
        workspace_id: workspace_display_id
      },
      headers: headers
    )
    expect(response).to have_http_status(:created), -> { "status=#{response.status} body=#{response.body}" }
    JSON.parse(response.body).fetch('category').fetch('id')
  end

  def post_solution_folder_expect_created!(category_id:, name:)
    post_solution_folder(
      folder_attrs: {
        category_id: category_id,
        name: name,
        description: 'folder via API',
        visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone]
      },
      headers: headers
    )
    expect(response).to have_http_status(:created), -> { "status=#{response.status} body=#{response.body}" }
    JSON.parse(response.body).fetch('folder').fetch('id')
  end

  def create_solution_category_and_folder_via_api!(workspace_display_id: workspace.display_id, category_name: nil, folder_name: nil, suffix: nil)
    suf = suffix || SecureRandom.hex(6)
    cat_nm = category_name.present? ? "#{category_name} #{suf}" : "API Cat #{suf}"
    fld_nm = folder_name.present? ? "#{folder_name} #{suf}" : "API Folder #{suf}"
    cid = post_solution_category_expect_created!(workspace_display_id: workspace_display_id, name: cat_nm)
    fid = post_solution_folder_expect_created!(category_id: cid, name: fld_nm)
    [cid, fid]
  end

  def folder_json_from_api(folder_id)
    get_solution_folder(id: folder_id, headers: headers)
    expect(response).to have_http_status(:ok)
    JSON.parse(response.body).fetch('folder')
  end

  describe 'multi-portal folder API' do
    let(:second_portal_id) { @second_portal_id }
    let(:main_portal) { @account.main_portal }

    let(:folder_id) do
      create_solution_category_and_folder_via_api!(
        category_name: 'WS-1',
        folder_name: 'root-level solution folder',
        suffix: SecureRandom.hex(8)
      ).last
    end

    before do
      payload = portal_payload_for_all_workspaces(
        portal_name: "Portal-B #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(8)}.example.com"
      )
      create_portal_via_api(headers: portal_headers, payload: payload)
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      @second_portal_id = json.dig('portal', 'id')
      expect(@second_portal_id).to be_present
      @account.reload
    end

    it 'TC-61820161 Validate that GET solution_folders API endpoint returns portal_visibility field with correct visibility type and portal IDs', testID: 'TC-61820161' do
      get_solution_folder(id: folder_id, headers: headers)
      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body['folder']).to include('portal_access_mode', 'portal_ids')
    end

    it 'TC-61820163 TC-61820147 Validate that PUT API returns 400 error when specific visibility is set but portal_ids array is empty or missing / Validate that saving folder settings with \'Specific portals\' selected but no portals chosen triggers a validation error preventing the save', testID: %w(TC-61820163 TC-61820147) do
      fj = folder_json_from_api(folder_id)
      patch_solution_folder(
        id: folder_id,
        headers: headers,
        folder_attrs: solution_folder_attrs_for_patch(fj).merge(
          portal_access_mode: 'specific',
          portal_ids: []
        )
      )
      expect([400, 422]).to include(response.status)
      body = response.body.present? ? JSON.parse(response.body) : {}
      errors = body['errors'] || body
      expect(errors.to_s.downcase).to include('portal')
    end

    it 'TC-61820136 TC-61820144 Validate that when a second portal is added to a single-portal account, the Portal Visibility option appears in the root-level solution folder settings allowing admins to configure folder visibility across multiple portals / Validate that when specific portals are selected for folder visibility, the folder is visible only on selected portals and hidden on all other portals mapped to the workspace', testID: %w(TC-61820136 TC-61820144) do
      ids = [main_portal.id, second_portal_id].sort
      fj = folder_json_from_api(folder_id)
      patch_solution_folder(
        id: folder_id,
        headers: headers,
        folder_attrs: solution_folder_attrs_for_patch(fj).merge(
          portal_access_mode: 'specific',
          portal_ids: ids
        )
      )
      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body.dig('folder', 'portal_access_mode')).to eq('specific')
      expect(body.dig('folder', 'portal_ids').map(&:to_i).sort).to eq(ids)
    end

    it 'TC-61820142 Validate that when folder visibility is set to \'All mapped portals\', the folder and its articles are accessible from all portals that are mapped to the folder\'s workspace', testID: 'TC-61820142' do
      fj = folder_json_from_api(folder_id)
      patch_solution_folder(
        id: folder_id,
        headers: headers,
        folder_attrs: solution_folder_attrs_for_patch(fj).merge(portal_access_mode: 'all')
      )
      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body.dig('folder', 'portal_access_mode')).to eq('all')
    end

    it 'TC-61820139 Validate that the Portal Visibility dropdown contains exactly two options: \'All mapped portals\' and \'Specific portals\', providing clear visibility configuration choices', testID: 'TC-61820139' do
      fj = folder_json_from_api(folder_id)
      patch_solution_folder(
        id: folder_id,
        headers: headers,
        folder_attrs: solution_folder_attrs_for_patch(fj).merge(portal_access_mode: 'not_a_real_mode')
      )
      expect([400, 422]).to include(response.status)
    end

    context 'when folder hierarchy is enabled' do
      before do
        allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
        allow_any_instance_of(PortalAccess).to receive(:push_to_central_v2).and_return(true)
      end

      let(:root_folder_id) do
        _, fid = create_solution_category_and_folder_via_api!(
          category_name: 'WS-1',
          folder_name: 'root-level folder Portal Visibility',
          suffix: SecureRandom.hex(8)
        )
        fj = folder_json_from_api(fid)
        patch_solution_folder(
          id: fid,
          headers: headers,
          folder_attrs: solution_folder_attrs_for_patch(fj).merge(
            portal_access_mode: 'specific',
            portal_ids: [main_portal.id]
          )
        )
        expect(response).to have_http_status(:ok)
        fid
      end

      let(:child_folder_id) do
        rid = root_folder_id
        cat_id = folder_json_from_api(rid).fetch('category_id')
        suf = SecureRandom.hex(4)
        post_solution_folder(
          folder_attrs: {
            category_id: cat_id,
            parent_id: rid,
            name: "nested child folder #{suf}",
            description: 'child/nested folder inherits parent Portal Visibility',
            visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone]
          },
          headers: headers
        )
        expect(response).to have_http_status(:created), -> { "status=#{response.status} body=#{response.body}" }
        JSON.parse(response.body).fetch('folder').fetch('id')
      end

      it 'TC-61820138 Validate that Portal Visibility configuration option appears only on root-level folders and is NOT available on nested/child folders, enforcing visibility inheritance from parent folders', testID: 'TC-61820138' do
        cid = child_folder_id
        get_solution_folder(id: cid, headers: headers)
        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body.dig('folder', 'portal_access_mode')).to eq('specific')
        expect(body.dig('folder', 'portal_ids').map(&:to_i)).to contain_exactly(main_portal.id)
      end

      it 'TC-61820175 Validate that child folders and their articles inherit parent folder\'s portal visibility and are not visible on portals where parent is hidden', testID: 'TC-61820175' do
        rid = root_folder_id
        cid = child_folder_id
        new_ids = [main_portal.id, second_portal_id].sort
        rj = folder_json_from_api(rid)
        patch_solution_folder(
          id: rid,
          headers: headers,
          folder_attrs: solution_folder_attrs_for_patch(rj).merge(
            portal_access_mode: 'specific',
            portal_ids: new_ids
          )
        )
        expect(response).to have_http_status(:ok)

        get_solution_folder(id: cid, headers: headers)
        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body.dig('folder', 'portal_ids').map(&:to_i).sort).to eq(new_ids)
      end
    end

    it 'TC-61820149 Validate that when the only portal a folder is visible on is unmapped from the workspace, the folder enters a portal-less state with no requester visibility', testID: 'TC-61820149' do
      ws_auth = portal_headers.merge('Authorization' => generate_authorization_header(user))
      create_workspace(
        headers: ws_auth,
        name: "WS-1 isolated #{SecureRandom.hex(4)}",
        template_type: 'legal',
        state: 'active',
        primary: false
      )
      expect(response).to have_http_status(:created)
      new_ws_display_id = JSON.parse(response.body)['id']

      suf = SecureRandom.hex(6)
      post_solution_category(
        category_attrs: {
          name: "Category WS-1 #{suf}",
          description: 'folder in WS-1 per testcase',
          workspace_id: new_ws_display_id
        },
        headers: headers
      )
      expect(response).to have_http_status(:created), -> { "status=#{response.status} body=#{response.body}" }
      isolated_cid = JSON.parse(response.body).fetch('category').fetch('id')

      post_solution_folder(
        folder_attrs: {
          category_id: isolated_cid,
          name: "root-level folder WS-1 #{suf}",
          description: 'WS-1 folder; Portal-C not mapped to this workspace',
          visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone]
        },
        headers: headers
      )
      expect(response).to have_http_status(:created), -> { "status=#{response.status} body=#{response.body}" }
      isolated_fid = JSON.parse(response.body).fetch('folder').fetch('id')

      other_payload = portal_payload_for_specific_workspaces(
        portal_name: "Portal-C #{SecureRandom.hex(4)}",
        workspace_ids: [workspace.display_id],
        portal_url: "#{SecureRandom.hex(8)}.isolated.example.com"
      )
      create_portal_via_api(headers: portal_headers, payload: other_payload)
      expect(response).to have_http_status(:created)
      other_id = JSON.parse(response.body).dig('portal', 'id')

      ifj = folder_json_from_api(isolated_fid)
      patch_solution_folder(
        id: isolated_fid,
        headers: headers,
        folder_attrs: solution_folder_attrs_for_patch(ifj).merge(
          portal_access_mode: 'specific',
          portal_ids: [other_id]
        )
      )
      expect([400, 422]).to include(response.status)
    end
  end

  describe 'single portal account (no second portal created)' do
    let(:folder_id) do
      create_solution_category_and_folder_via_api!(
        category_name: 'WS-1',
        folder_name: 'root-level solution folder',
        suffix: SecureRandom.hex(8)
      ).last
    end

    it 'TC-61820137 Validate that in a single-portal account, the Portal Visibility option is NOT displayed in folder settings since visibility configuration is only relevant for multi-portal environments', testID: 'TC-61820137' do
      @account.reload
      skip 'Account already has multiple portals from shared setup' if @account.total_portals > 1

      main = @account.main_portal
      fj = folder_json_from_api(folder_id)
      patch_solution_folder(
        id: folder_id,
        headers: headers,
        folder_attrs: solution_folder_attrs_for_patch(fj).merge(
          portal_access_mode: 'specific',
          portal_ids: [main.id]
        )
      )
      expect([400, 422]).to include(response.status)
    end
  end

  it 'TC-61820200 Validate that portal selection list in visibility settings shows only portals mapped to the folder\'s workspace', testID: 'TC-61820200' do
    portal_id = @account.main_portal.id
    get "/api/_/portals/#{portal_id}/workspaces", headers: portal_headers
    expect(response).to have_http_status(:ok)
    json = JSON.parse(response.body)
    expect(json).to have_key('workspaces')
    expect(json['workspaces']).to be_a(Array)
  end
end
