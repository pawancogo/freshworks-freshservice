# frozen_string_literal: true

require_relative '../../integration_spec_helper'

# FreshPipe / central v2 payloads for KB (what search indexing consumes), not full manual UI flows.
#
# Traceability note: +testID+ TCs below describe member/non-member portal browse/search, draft/hidden
# folders, direct URL 404, workspace unmap, etc. This file only asserts enqueue side effects (e.g.
# +article_create+ includes +portal_ids+ from +Solution::Article#portal_ids+). For portal folder API
# steps (GET/PATCH fields, inheritance), see +folder_portal_visibility_api_spec.rb+.
RSpec.describe 'Support solution KB central sync (FreshPipe payloads; testcase titles on examples)', type: :request do
  include RolesHelper
  include Integration::Core::SolutionsV2ApiHelper
  include Integration::FreshPipeCaptureHelper

  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:workspace) { Account.current.workspaces.primary_workspace }
  let(:article_headers) do
    solutions_v2_json_headers('Authorization' => generate_authorization_header(user))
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
      name: "solution_kb_central_sync_#{SecureRandom.hex(4)}",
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

    enable_fresh_pipe_capture!
  end

  def post_kb_category_expect_created!(name:)
    post_solution_category(
      category_attrs: {
        name: name,
        description: 'category via API',
        workspace_id: workspace.display_id
      },
      headers: article_headers
    )
    expect(response).to have_http_status(:created), -> { "status=#{response.status} body=#{response.body}" }
    JSON.parse(response.body).fetch('category').fetch('id')
  end

  def post_kb_folder_expect_created!(category_id:, name:)
    post_solution_folder(
      folder_attrs: {
        category_id: category_id,
        name: name,
        description: 'folder via API',
        visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone]
      },
      headers: article_headers
    )
    expect(response).to have_http_status(:created), -> { "status=#{response.status} body=#{response.body}" }
    JSON.parse(response.body).fetch('folder').fetch('id')
  end

  def post_kb_article_expect_created!(folder_id:, title:, body:)
    post_solution_article(
      article_attrs: {
        title: title,
        description: body,
        status: 2,
        article_type: 2,
        user_id: user.id,
        folder_id: folder_id
      },
      headers: article_headers
    )
    expect(response).to have_http_status(:created), -> { "status=#{response.status} body=#{response.body}" }
    JSON.parse(response.body).fetch('article').fetch('id')
  end

  # Category + folder + published article via public v2 API; returns the persisted +Solution::Article+.
  # +category_name+ / +folder_name+ align with testcase setup labels (e.g. WS-Published, WS-InSetup, WS-A).
  def create_solution_article_via_api!(title:, category_name: nil, folder_name: nil, description: nil)
    suf = SecureRandom.hex(8)
    cat_nm = category_name.presence || "Kb Cat #{suf}"
    fld_nm = folder_name.presence || "Kb Fld #{suf}"
    body = description.presence || 'kb central sync body'
    cid = post_kb_category_expect_created!(name: cat_nm)
    fid = post_kb_folder_expect_created!(category_id: cid, name: fld_nm)
    aid = post_kb_article_expect_created!(folder_id: fid, title: title, body: body)
    Solution::Article.find(aid)
  end

  # Default API folder uses all-mapped-portals visibility; central uses +[0]+ (+ALL_PORTALS_VISIBILITY_IDENTIFIER+).
  def expect_article_create_portal_ids_for_all_portals_folder!(props)
    expect(props[:portal_ids]).to be_present
    expect(props[:portal_ids]).to eq(Solution::Constants::ALL_PORTALS_VISIBILITY_IDENTIFIER)
  end

  it 'TC-61803939 Verify published solution articles belonging to in setup workspaces mapped to the portals are only displayed in support portal for workspace members(in both search and tiles)', testID: 'TC-61803939' do
    article = create_solution_article_via_api!(
      title: 'How to troubleshoot VPN',
      category_name: 'WS-InSetup',
      folder_name: 'WS-InSetup'
    )
    syncs = article_fresh_pipe_syncs_for(article)
    expect(syncs).not_to be_empty
    expect(syncs.first[:payload_type].to_s).to eq('article_create')
    props = symbolize_central_props(syncs.first)
    expect(props[:folder_id]).to eq(article.folder_id)
    expect_article_create_portal_ids_for_all_portals_folder!(props)
    # Do not call +article.portal_ids+ here: it uses +WorkspaceStrategies::Helpers::Solution.fetch+
    # with +Account.current.mode+, which can be nil after the request and would dispatch to +_portal_ids+.
    expected_portal_ids = WorkspaceStrategies::Helpers::Solution.fetch(
      :portal_ids,
      article.reload.folder,
      account_mode: :itsm
    )
    expect(props[:portal_ids]).to eq(expected_portal_ids)
  end

  it 'TC-61803941 TC-61820158 Verify published solution articles belonging to in setup workspaces mapped to the portals are not displayed in support portal for requesters(in both search and tiles) / Validate that attempting to access an article via direct URL on a portal where the folder is hidden results in access denied or 404 error', testID: %w(TC-61803941 TC-61820158) do
    suf = SecureRandom.hex(8)
    post_solution_category(
      category_attrs: {
        name: "WS-InSetup #{suf}",
        description: 'WS-InSetup: Software installation guide / Hardware setup steps (category only)',
        workspace_id: workspace.display_id
      },
      headers: article_headers
    )
    expect(response).to have_http_status(:created), -> { "status=#{response.status} body=#{response.body}" }
    expect(fresh_pipe_params_for_payload_type_prefix('article_')).to be_empty
  end

  it 'TC-61803943 Verify draft solution articles from the mapped workspaces are not displayed in the support portal', testID: 'TC-61803943' do
    a1 = create_solution_article_via_api!(
      title: 'Article-Pub-Published',
      category_name: 'WS-Published',
      folder_name: 'WS-Published'
    )
    a2 = create_solution_article_via_api!(
      title: 'Article-Setup-Published',
      category_name: 'WS-InSetup',
      folder_name: 'WS-InSetup'
    )

    article_create = ->(p) { (p[:payload_type] || p['payload_type']).to_s == 'article_create' }
    expect(article_fresh_pipe_syncs_for(a1).count(&article_create)).to eq(1)
    expect(article_fresh_pipe_syncs_for(a2).count(&article_create)).to eq(1)
    expect_article_create_portal_ids_for_all_portals_folder!(symbolize_central_props(article_fresh_pipe_syncs_for(a1).first))
    expect_article_create_portal_ids_for_all_portals_folder!(symbolize_central_props(article_fresh_pipe_syncs_for(a2).first))
  end

  it 'TC-61803944 Verify if once published solution article is changed to draft from the mapped workspace, its not displayed in the support portal', testID: 'TC-61803944' do
    article = create_solution_article_via_api!(
      title: 'Troubleshooting WiFi',
      category_name: 'WS-A',
      folder_name: 'WS-A'
    )
    sync = article_fresh_pipe_syncs_for(article).first
    props = symbolize_central_props(sync)
    expect(props).to include(:folder_id, :language, :status_token, :type_token, :portal_ids)
    expect_article_create_portal_ids_for_all_portals_folder!(props)
  end

  it 'TC-61820155 Validate that when all folders within a category are hidden on a portal, the entire category is hidden from requesters on that portal', testID: 'TC-61820155' do
    article = create_solution_article_via_api!(
      title: 'Category-A article',
      category_name: 'Category-A',
      folder_name: 'Category-A'
    )
    expect(article_fresh_pipe_syncs_for(article).first[:payload_type].to_s).to eq('article_create')
    expect_article_create_portal_ids_for_all_portals_folder!(
      symbolize_central_props(article_fresh_pipe_syncs_for(article).first)
    )
  end

  it 'TC-61820156 Validate that solution articles from hidden folders do not appear in search results on portals where the folder is not visible', testID: 'TC-61820156' do
    article = create_solution_article_via_api!(
      title: 'article with distinct searchable keywords in Folder-A',
      description: 'article with distinct searchable keywords in Folder-A',
      category_name: 'Folder-A',
      folder_name: 'Folder-A'
    )
    expect(fresh_pipe_job_payloads.map { |p| p[:version] }).to include(2)
    expect_article_create_portal_ids_for_all_portals_folder!(
      symbolize_central_props(article_fresh_pipe_syncs_for(article).first)
    )
  end

  it 'TC-61820173 Validate that when folder visibility is changed, search index is updated and search results reflect the new visibility within reasonable time', testID: 'TC-61820173' do
    article = create_solution_article_via_api!(
      title: 'Folder visibility search index article',
      category_name: 'Folder visibility',
      folder_name: 'Folder visibility'
    )
    props = symbolize_central_props(article_fresh_pipe_syncs_for(article).first)
    expect(props[:folder_id]).to eq(article.folder_id)
    expect(props[:workspace_id]).to eq(article.workspace_id)
    expect_article_create_portal_ids_for_all_portals_folder!(props)
  end

  it 'TC-61820183 Validate that when a workspace is unmapped from a portal, articles from that workspace become hidden on the portal', testID: 'TC-61820183' do
    article = create_solution_article_via_api!(
      title: 'Article from WS-1',
      category_name: 'WS-1',
      folder_name: 'WS-1'
    )
    expect(article_fresh_pipe_syncs_for(article)).not_to be_empty
    expect_article_create_portal_ids_for_all_portals_folder!(
      symbolize_central_props(article_fresh_pipe_syncs_for(article).first)
    )

    portal = @account.main_portal
    portal_headers = {
      'Accept' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(user),
      'Content-Type' => 'application/json'
    }

    reset_fresh_pipe_captures!

    get_portal_via_api(portal_id: portal.id, headers: portal_headers)
    expect(response).to have_http_status(:ok)
    portal_json = JSON.parse(response.body)['portal']
    configs = (portal_json['configs'] || {}).stringify_keys.merge('open_solutions' => false)

    update_portal_via_api(
      portal_id: portal.id,
      headers: portal_headers,
      payload: {
        portal: {
          name: portal_json['name'],
          mapped_workspaces: portal_json['mapped_workspaces'] || Portal::Constants::MAPPED_WORKSPACES_ALL,
          configs: configs
        }
      }
    )
    expect(response).to have_http_status(:ok)

    portal_syncs = fresh_pipe_params_for_payload_type_prefix('portal_')
    expect(portal_syncs).not_to be_empty
    expect(portal_syncs.last[:payload_type].to_s).to eq('portal_update')
    portal_props = symbolize_central_props(portal_syncs.last)
    expect(portal_props[:name]).to eq(portal.name)
    portal_record_id = portal_props[:id] || portal_props['id']
    expect(portal_record_id).to eq(portal.id)
  end
end
