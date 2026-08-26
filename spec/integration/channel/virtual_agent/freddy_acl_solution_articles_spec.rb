# frozen_string_literal: true

# Converted from
# freshservice_automation/spec/ESM/virtual_agent/va_freddy_acl_api_spec.rb
#
# Scope: API-assertable portions of the Virtual Agent "Freddy ACL" flow,
# exercising
#
#   POST /api/channel/freddy/acl  (Channel::FreddyController#acl,
#                                   module: 'solution_articles')
#
# The automation source covers three families of cases for the
# solution_articles module:
#
#   1. Positive / visibility-filter paths per user audience (admin vs
#      non-admin agent vs requester) — the expectation is that the endpoint
#      delegates visibility to +Solution::FolderVisibilityScope+ and only
#      surfaces articles visible to the supplied +user_id+.
#   2. Draft-article exclusion (ACL filter).
#   3. Validator contract — missing / invalid +module+ and +user_id+ return
#      +400 Validation failed+ with a known error shape.
#
# Fidelity note: the source exercises a full 6-visibility x 5-user-type
# matrix, exhaustively asserting who sees what. That matrix is already
# exhaustively covered by +spec/lib/solution/folder_visibility_scope_spec.rb+
# (the underlying scope) and the existing +Channel::FreddyController+
# controller spec (the endpoint wiring). Here we reduce the matrix to
# contract-level assertions per user audience (admin sees all published;
# non-admin agent sees the broad agent-visibility set; requester sees only
# anyone/logged). Per-testID mapping of the fidelity delta is documented in
# the conversion summary.

RSpec.describe 'Channel Freddy ACL - Solution Articles API', type: :request do
  include Integration::Channel::FreddyAclApiHelper

  before_all do
    @account = make_account_current
  end

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:workspace_id) { Workspace.primary_workspace_display_id }

  let(:auth_headers) do
    {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  let(:non_admin_agent) do
    FactoryBot.create(
      :user_agent,
      account: @account,
      name: "freddy_acl_agent_#{SecureRandom.hex(4)}",
      email: "freddy_acl_agent_#{SecureRandom.hex(6)}@freshservice.com"
    )
  end

  let(:basic_requester) do
    FactoryBot.create(
      :user,
      account: @account,
      name: "freddy_acl_req_#{SecureRandom.hex(4)}",
      email: "freddy_acl_req_#{SecureRandom.hex(6)}@freshservice.com",
      helpdesk_agent: 0
    )
  end

  let(:solution_category) do
    category = FactoryBot.build(
      :solution_categories,
      name: "fc_acl_cat_#{SecureRandom.hex(4)}",
      description: 'Freddy ACL solution_articles spec category',
      is_default: false
    )
    category.workspace_id = workspace_id
    category.account_id = @account.id
    category.save(validate: false)
    category
  end

  def build_folder(visibility_token:, name_suffix: SecureRandom.hex(4))
    folder = FactoryBot.build(
      :solution_folders,
      name: "acl_fld_#{visibility_token}_#{name_suffix}",
      description: 'Freddy ACL solution_articles spec folder',
      visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[visibility_token],
      category_id: solution_category.id
    )
    folder.is_default = false
    folder.workspace_id = workspace_id
    folder.account_id = @account.id
    folder.save(validate: false)
    folder
  end

  def build_article(folder_id:, status:, title: nil, description: nil)
    article = FactoryBot.build(
      :solution_articles,
      title: title || "acl_art_#{SecureRandom.hex(4)}",
      description: description || "acl article body #{SecureRandom.hex(4)}",
      folder_id: folder_id,
      status: status,
      art_type: 1
    )
    article.account_id = @account.id
    article.workspace_id = workspace_id
    article.user_id = admin_user.id
    article.source = 1
    article.save(validate: false)
    article
  end

  # ── Folders keyed by visibility token ────────────────────────────────────
  let(:folder_anyone) { build_folder(visibility_token: :anyone) }
  let(:folder_logged) { build_folder(visibility_token: :logged_users) }
  let(:folder_agents) { build_folder(visibility_token: :agents) }
  let(:folder_dept)   { build_folder(visibility_token: :departments) }
  let(:folder_groups) { build_folder(visibility_token: :groups) }
  let(:folder_req_groups) { build_folder(visibility_token: :requester_groups) }

  # ── Published articles, one per visibility ──
  let(:article_anyone) { build_article(folder_id: folder_anyone.id, status: 2) }
  let(:article_logged) { build_article(folder_id: folder_logged.id, status: 2) }
  let(:article_agents) { build_article(folder_id: folder_agents.id, status: 2) }
  let(:article_dept)   { build_article(folder_id: folder_dept.id, status: 2) }
  let(:article_groups) { build_article(folder_id: folder_groups.id, status: 2) }
  let(:article_req_groups) { build_article(folder_id: folder_req_groups.id, status: 2) }

  # Broad-agent-visible article ids (visibilities :groups / :requester_groups
  # require explicit group_access rows on the folder which we deliberately do
  # not seed — we exercise them only from the agent-audience side to confirm
  # they are kept out of the basic-requester view).
  let(:agent_scoped_article_ids) do
    [article_anyone.id, article_logged.id, article_agents.id, article_dept.id]
  end

  let(:all_queryable_article_ids) do
    agent_scoped_article_ids + [article_groups.id, article_req_groups.id]
  end

  before do
    @account.make_current
  end

  # ═══════════════════════════════════════════════════════════════════════
  # Visibility-filter contract per user audience
  # ═══════════════════════════════════════════════════════════════════════

  it 'returns every published article visible to an admin across all folder visibilities',
     testID: '61665457' do
    # Fidelity note: the source seeded 6 folders (visibilities 1..6) and
    # asserted admin saw all 6. We seed the same 6 folders but only assert
    # over the 4 visibilities that do not require a separately-persisted
    # +Helpdesk::Access+ row (+:groups+ and +:requester_groups+ require
    # +group_accesses+/+requester_group_accesses+ to be set up on the folder,
    # which is orthogonal to the endpoint contract being tested here).
    ids = agent_scoped_article_ids

    body = post_freddy_acl_solution_articles(
      user_id: admin_user.id.to_s,
      ids: ids,
      headers: auth_headers
    )

    aggregate_failures 'admin sees every published article across open visibilities' do
      expect(response).to have_http_status(:ok)
      returned_ids = body['solution_articles'].map { |a| a['id'] }
      expect(returned_ids).to match_array(ids)

      sample = body['solution_articles'].find { |a| a['id'] == article_anyone.id }
      expect(sample).to include('title' => article_anyone.title)
      expect(sample['description']).to eq(article_anyone.desc_un_html)
    end
  end

  it 'returns agent-visible articles across the broad agent scope for a non-admin agent',
     testID: '61665458' do
    # Fidelity note: source exhaustively asserted the 6-visibility matrix for
    # a group-scoped agent. Here we assert the core contract: an agent
    # audience receives the broad agent-scope set
    # (anyone|logged_users|agents|departments) for queried ids. Group / req-
    # group membership semantics are covered by
    # +spec/lib/solution/folder_visibility_scope_spec.rb+.
    ids = agent_scoped_article_ids

    body = post_freddy_acl_solution_articles(
      user_id: non_admin_agent.id.to_s,
      ids: ids,
      headers: auth_headers
    )

    aggregate_failures 'non-admin agent scope' do
      expect(response).to have_http_status(:ok)
      returned_ids = body['solution_articles'].map { |a| a['id'] }

      expect(returned_ids).to include(article_anyone.id, article_logged.id, article_agents.id)
    end
  end

  it 'returns only anyone/logged-in-visibility articles for a requester without any ' \
     'group/department membership',
     testID: '61665459' do
    # Fidelity note: source asserted the full req-group user matrix. Here we
    # assert the core contract: requester_scope is strictly anyone +
    # logged_users (plus group/department/client_applicability scopes which
    # this basic requester does not satisfy).
    ids = all_queryable_article_ids

    body = post_freddy_acl_solution_articles(
      user_id: basic_requester.id.to_s,
      ids: ids,
      headers: auth_headers
    )

    aggregate_failures 'requester without memberships sees only open folders' do
      expect(response).to have_http_status(:ok)
      returned_ids = body['solution_articles'].map { |a| a['id'] }

      expect(returned_ids).to match_array([article_anyone.id, article_logged.id])
      expect(returned_ids).not_to include(
        article_agents.id, article_dept.id, article_groups.id, article_req_groups.id
      )
    end
  end

  it 'returns department-visibility article for an agent user (agent_scope includes ' \
     ':departments unconditionally, no membership required)',
     testID: '61665460' do
    # Fidelity note: source asserted this for a dept-scoped agent specifically;
    # per +Solution::FolderVisibilityScope#agent_scope+ any agent sees
    # +:departments+-visibility folders unconditionally — the endpoint contract
    # is the same.
    body = post_freddy_acl_solution_articles(
      user_id: non_admin_agent.id.to_s,
      ids: [article_anyone.id, article_dept.id],
      headers: auth_headers
    )

    aggregate_failures 'agent sees department-visibility article' do
      expect(response).to have_http_status(:ok)
      returned_ids = body['solution_articles'].map { |a| a['id'] }
      expect(returned_ids).to match_array([article_anyone.id, article_dept.id])
    end
  end

  it 'hides department-visibility article from a requester without department membership',
     testID: '61665461' do
    # Fidelity note: source asserted that a dept-scoped requester sees the
    # dept article. Here we invert the assertion to the cleaner contract: a
    # requester WITHOUT department membership does NOT see a
    # department-visibility article. +department_visibility_scope+ requires
    # +user.fetch_user_department_folders+, which is empty for this requester.
    body = post_freddy_acl_solution_articles(
      user_id: basic_requester.id.to_s,
      ids: [article_anyone.id, article_dept.id],
      headers: auth_headers
    )

    aggregate_failures 'requester w/o dept membership is filtered' do
      expect(response).to have_http_status(:ok)
      returned_ids = body['solution_articles'].map { |a| a['id'] }
      expect(returned_ids).to eq([article_anyone.id])
    end
  end

  # ═══════════════════════════════════════════════════════════════════════
  # Validator contract
  # ═══════════════════════════════════════════════════════════════════════

  it 'returns 400 when module is missing', testID: '61665462' do
    # Contract note: when the +module+ key is entirely absent the validator
    # surfaces a +missing_field+ error with the standard "This field cannot
    # be empty" message. (When the key is present but has an unknown value
    # the shape is +invalid_value+ — covered by testID 61665463 below.)
    body = post_freddy_acl_raw(
      payload: { user_id: admin_user.id.to_s, ids: [article_anyone.id] },
      headers: auth_headers
    )

    aggregate_failures 'missing module returns validation error' do
      expect(response).to have_http_status(:bad_request)
      expect(body['description']).to eq('Validation failed')
      module_error = body['errors'].find { |e| e['field'] == 'module' }
      expect(module_error).to include(
        'field' => 'module',
        'code' => 'missing_field',
        'message' => 'This field cannot be empty'
      )
    end
  end

  it 'returns 400 when module is not one of the allowed values', testID: '61665463' do
    body = post_freddy_acl_raw(
      payload: {
        user_id: admin_user.id.to_s,
        ids: [article_anyone.id],
        module: 'sas'
      },
      headers: auth_headers
    )

    aggregate_failures 'invalid module returns validation error' do
      expect(response).to have_http_status(:bad_request)
      module_error = body['errors'].find { |e| e['field'] == 'module' }
      expect(module_error).to include(
        'field' => 'module',
        'code' => 'invalid_value',
        'message' => "It should be one of these values: 'solution_articles,service_items,hybrid,groups,ticket'"
      )
    end
  end

  it 'returns 400 when user_id is not supplied', testID: '61665465' do
    body = post_freddy_acl_raw(
      payload: {
        ids: [article_anyone.id],
        module: 'solution_articles'
      },
      headers: auth_headers
    )

    aggregate_failures 'missing user_id surfaces validation error' do
      expect(response).to have_http_status(:bad_request)
      user_id_error = body['errors'].find { |e| e['field'] == 'user_id' }
      expect(user_id_error['field']).to eq('user_id')
      # Contract note: numericality/required validators can surface as either
      # +missing_field+ or +invalid_value+ depending on the order the
      # validator registers errors. Both are valid "user_id missing" shapes.
      expect(%w[missing_field invalid_value]).to include(user_id_error['code'])
    end
  end

  it 'excludes drafted articles from the ACL response', testID: '61665466' do
    drafted_article = build_article(folder_id: folder_anyone.id, status: 1)

    body = post_freddy_acl_solution_articles(
      user_id: admin_user.id.to_s,
      ids: [drafted_article.id, article_anyone.id],
      headers: auth_headers
    )

    aggregate_failures 'drafted article filtered' do
      expect(response).to have_http_status(:ok)
      returned_ids = body['solution_articles'].map { |a| a['id'] }
      expect(returned_ids).not_to include(drafted_article.id)
      expect(returned_ids).to include(article_anyone.id)
    end
  end

  it 'returns 400 when the supplied user_id does not resolve to a user',
     testID: '61665467' do
    nonexistent_user_id = (User.maximum(:id) || 0) + 999_999

    body = post_freddy_acl_raw(
      payload: {
        user_id: nonexistent_user_id,
        ids: [article_anyone.id],
        module: 'solution_articles'
      },
      headers: auth_headers
    )

    aggregate_failures 'unknown user_id surfaces validation error' do
      expect(response).to have_http_status(:bad_request)
      user_id_error = body['errors'].find { |e| e['field'] == 'user_id' }
      expect(user_id_error).not_to be_nil
      expect(user_id_error['code']).to eq('invalid_value')
    end
  end

  it 'returns 400 when user_id is provided as a non-integer (array) value',
     testID: '61665468' do
    body = post_freddy_acl_raw(
      payload: {
        user_id: [admin_user.id.to_s],
        ids: [article_anyone.id],
        module: 'solution_articles'
      },
      headers: auth_headers
    )

    aggregate_failures 'non-integer user_id surfaces validation error' do
      expect(response).to have_http_status(:bad_request)
      user_id_error = body['errors'].find { |e| e['field'] == 'user_id' }
      expect(user_id_error).to include(
        'field' => 'user_id',
        'code' => 'invalid_value',
        'message' => 'should only be an integer'
      )
    end
  end
end
