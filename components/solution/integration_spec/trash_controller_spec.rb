# frozen_string_literal: true

require 'integration_spec_helper'

# Request spec for Solution::TrashController
# Validates the full HTTP lifecycle for trash metadata API endpoint.
#
# The trash/meta endpoint is a private-only route (mounted under /api/_/solutions/)
# that returns counts of soft-deleted articles, folders, and categories. It requires:
#   1. The er_solution_soft_delete ERM flag to be enabled on the account
#   2. A private API request (not public /api/v2/)
#
# Trash counts for articles and folders are filtered by folder-level access:
# only folders the current user can see (visible_to) or manage (managed_by) are
# included via all_visible_and_managing_folders.with_deleted.
RSpec.describe 'API Solution Trash', type: :request do
  include SolutionsHelper
  include RolesHelper
  include UsersHelper
  include GroupHelper

  before_all do
    @account = make_account_current
    Workspace.primary_workspace&.make_current
    # Use an admin agent with full privileges; fall back to creating one if needed
    admin_role = @account.roles.account_admin_role
    @agent = @account.users.joins(:user_roles).where(user_roles: { role_id: admin_role.id }).first
    @agent ||= add_test_agent(@account, role: admin_role.id)
    @agent.make_current
  end

  let(:agent_user) { @agent }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(agent_user)
    }
  end

  # Helper to enable the ERM flag on the persisted account instance.
  # Uses stub because after_commit cache invalidation doesn't fire with
  # transactional fixtures, causing memcache to serve stale flag values.
  def enable_soft_delete!
    @account.make_current
    allow_any_instance_of(Account).to receive(:er_solution_soft_delete?).and_return(true)
  end

  def disable_soft_delete!
    @account.make_current
    allow_any_instance_of(Account).to receive(:er_solution_soft_delete?).and_return(false)
  end

  def auth_headers(user)
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(user)
    }
  end

  def trash_meta_path
    '/api/_/solutions/trash/meta'
  end

  def parsed_count
    JSON.parse(response.body)['count']
  end

  # Creates an agent with member_groups scope so TrashController applies folder-based article counts.
  # Pass workspace_display_id when it must be non-global: if the only WorkspacePrivilege row is for the
  # global workspace (display_id 1), Agent#all_solutions_permission falls through to true (empty
  # workspace_privileges.non_global), skipping folder scope and causing flaky in_count == out_count.
  def create_group_scoped_agent(role, group, workspace_display_id: nil)
    @account.make_current
    group_role_attrs = [{ role_id: role.id,
                          scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'],
                          group_id: group.id }]
    agent_opts = {
      role: role.id,
      user_roles_attributes: group_role_attrs,
      group_id: group.id
    }
    if workspace_display_id.present?
      agent_opts[:workspace_info] = [
        { workspace_id: workspace_display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id }] }
      ]
    end
    agent = add_test_agent(@account, **agent_opts)
    AgentGroup.find_or_create_by!(user_id: agent.agent.user_id, group_id: group.id,
                                  account_id: @account.id)
    agent.reload
  end

  after do
    Sidekiq::Worker.clear_all
  end

  describe 'GET /api/_/solutions/trash/meta' do
    # Classification: Medium Importance | Type: Happy Path
    # Scenario: account with soft-delete ERM flag enabled returns trash counts
    # Impact: ensures API exposes correct soft-deleted resource counts
    it 'returns trash counts for articles, folders, and categories', testID: 'FS-347382' do
      enable_soft_delete!
      create_soft_deleted_article(user: agent_user, deleted_by: agent_user)

      get trash_meta_path, headers: auth_headers(agent_user)
      expect(response).to have_http_status(:ok)
      expect(parsed_count).to be_present
      expect(parsed_count['articles']).to be >= 1
    ensure
      disable_soft_delete!
    end

    # Classification: Medium | Type: Edge Case
    # Scenario: soft-delete ERM flag disabled blocks access with 403
    # Impact: prevents unauthorized access to trash metadata when feature is off
    it 'returns forbidden when soft delete feature is disabled', testId: '61803635' do
      disable_soft_delete!

      get trash_meta_path, headers: auth_headers(agent_user)
      expect(response).to have_http_status(:forbidden)
    end

    # Classification: High | Type: Edge Case
    # Scenario: public API route (/api/v2/) has no trash/meta route defined
    # Impact: trash metadata is only available through private API; public path returns 404
    it 'returns not found for public API' do
      enable_soft_delete!

      get '/api/v2/solutions/trash/meta', headers: auth_headers(agent_user)
      expect(response).to have_http_status(:not_found)
    ensure
      disable_soft_delete!
    end

    # Classification: Medium | Type: Edge Case | Scenario: user with no solution privileges at all
    # Impact: validates parent/route authorization renders 403 for users without solution access (if applicable)
    it 'returns forbidden for user without trash-relevant privileges', testId: '61803593' do
      enable_soft_delete!
      no_priv_role = create_role(name: "trash_no_priv_#{SecureRandom.hex(4)}",
                                 privilege_list: %w[manage_tickets],
                                 create_new: true)
      no_priv_agent = add_test_agent(@account, role: no_priv_role.id)

      get trash_meta_path, headers: auth_headers(no_priv_agent)
      expect(response).to have_http_status(:forbidden)
    ensure
      disable_soft_delete!
    end

    # Classification: Medium | Type: Happy Path | Scenario: user with view_solutions gets all count keys
    # Impact: validates trash_meta_counts returns articles, folders, and categories for any authorized user
    it 'returns articles, folders, and categories counts for user with view_solutions privilege', testId: '61803570' do
      enable_soft_delete!
      view_only_role = create_role(name: "trash_view_only_#{SecureRandom.hex(4)}",
                                   privilege_list: %w[view_solutions manage_tickets],
                                   create_new: true)
      view_only_agent = add_test_agent(@account, role: view_only_role.id)

      get trash_meta_path, headers: auth_headers(view_only_agent)
      expect(response).to have_http_status(:ok)
      expect(parsed_count).to have_key('articles')
      expect(parsed_count).to have_key('folders')
      expect(parsed_count).to have_key('categories')
    ensure
      disable_soft_delete!
    end

    # These tests validate that trash_meta_counts filters article and folder counts
    # by trash_accessible_folders (all_visible_and_managing_folders.with_deleted).
    # An agent without visibility/manage access to a folder must NOT see counts for
    # articles or folders belonging to it.
    #
    # Agents use member_groups scope so all_solutions_permission is false,
    # forcing FolderVisibilityScope to apply group-based filtering.
    context 'with folder-level access filtering' do
      # Folder/category must live in a non-global workspace (display_id != 1). Otherwise
      # create_group_scoped_agent's WorkspacePrivilege uses GLOBAL_WORKSPACE_DISPLAY_ID,
      # which is excluded from workspace_privileges.non_global, Agent#all_solutions_permission
      # becomes true, and trash counts match for both agents (flaky in_count == out_count).
      #
      # FolderManagingScope joins managing_group_folder -> group_accesses. If managing
      # group rows are never persisted (nested updates often require User.current), SQL can
      # treat the folder as matching no_access_scopes for every agent in that workspace
      # (LEFT JOIN + group_id IS NULL), so in_count == out_count.
      prepend_before do
        @trash_filter_spec_previous_user = User.current
        @account.make_current
        Workspace.primary_workspace&.make_current
        User.current = @agent
      end

      let(:restricted_category) do
        create_category(name: unique_solution_category_name('trash_ctrl_restricted_cat'),
                        description: Faker::Lorem.sentence(word_count: 3),
                        is_default: false,
                        workspace_id: Workspace.primary_workspace_display_id)
      end
      let(:access_group) do
        create_group(@account, name: "trash_vis_#{SecureRandom.hex(4)}", create_new: true)
      end
      let(:other_group) do
        create_group(@account, name: "trash_oth_#{SecureRandom.hex(4)}", create_new: true)
      end
      let(:full_priv_list) { %w[view_solutions delete_solution manage_solutions manage_tickets] }
      let(:full_role) do
        create_role(name: "trash_grp_#{SecureRandom.hex(4)}",
                    privilege_list: full_priv_list, create_new: true)
      end

      # Folder with group-restricted visibility — only access_group can see/manage it
      let!(:restricted_folder) do
        create_folder(
          name: Faker::Lorem.unique.sentence(word_count: 2),
          description: Faker::Lorem.sentence(word_count: 3),
          visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups],
          category_id: restricted_category.id,
          # Folder#set_workspace_id only runs when User.current can access the category workspace;
          # User.current is often unset in request specs, leaving workspace_id nil and breaking
          # create_group_scoped_agent's workspace_display_id (nil → fallback WP on global →
          # empty non_global privileges → all_solutions_permission true → in_count == out_count).
          workspace_id: restricted_category.workspace_id,
          group_folder_attributes: { group_ids: [access_group.id.to_s] },
          managing_group_folder_attributes: { group_ids: [access_group.id.to_s] }
        )
      end

      let!(:deleted_article_in_restricted_folder) do
        art = create_article(
          title: Faker::Lorem.sentence(word_count: 3),
          description: Faker::Lorem.sentence(word_count: 5),
          folder_id: restricted_folder.id,
          workspace_id: restricted_folder.workspace_id,
          user_id: agent_user.id,
          status: '2',
          art_type: '1'
        )
        art.soft_delete!(agent_user)
        art
      end

      # Agent in access_group — should see articles/folders from restricted_folder
      let!(:in_group_agent) do
        create_group_scoped_agent(full_role, access_group,
                                  workspace_display_id: restricted_folder.workspace_id || Workspace.primary_workspace_display_id)
      end

      # Agent in other_group — should NOT see articles/folders from restricted_folder
      let!(:out_group_agent) do
        create_group_scoped_agent(full_role, other_group,
                                  workspace_display_id: restricted_folder.workspace_id || Workspace.primary_workspace_display_id)
      end

      before { enable_soft_delete! }

      after do
        User.current = @trash_filter_spec_previous_user if instance_variable_defined?(:@trash_filter_spec_previous_user)
        Faker::UniqueGenerator.clear
        disable_soft_delete!
      end

      # Classification: High | Type: Security | Scenario: agent in visibility group sees restricted folder articles
      # Impact: validates trash_accessible_folders includes folders user has group access to
      it 'includes article count from restricted folder for agent in access group', testId: '61803592' do
        get trash_meta_path, headers: auth_headers(in_group_agent)
        expect(response).to have_http_status(:ok)
        expect(parsed_count['articles']).to be >= 1
      end

      # Classification: High | Type: Security | Scenario: agent outside visibility group cannot see restricted articles
      # Impact: validates trash_meta_counts excludes articles in folders user has no access to
      it 'excludes article count from restricted folder for agent outside access group', testId: '61803593' do
        restricted_folder.reload
        expect(restricted_folder.managing_group_folder).to be_present
        expect(restricted_folder.managing_group_accesses).not_to be_empty
        expect(out_group_agent.agent.all_solutions_permission).to eq(false)
        expect(in_group_agent.agent.all_solutions_permission).to eq(false)

        get trash_meta_path, headers: auth_headers(out_group_agent)
        expect(response).to have_http_status(:ok)
        out_count = parsed_count['articles']

        get trash_meta_path, headers: auth_headers(in_group_agent)
        in_count = parsed_count['articles']

        expect(in_count).to be > out_count
      end

      # Classification: High | Type: Security | Scenario: admin with all_solutions_permission sees deleted folders
      # Impact: validates trash_meta_counts folder count includes soft-deleted folders when user has full access
      it 'includes deleted folder count for admin user with full access', testId: '61803570' do
        @account.make_current
        restricted_folder.soft_delete!(agent_user)

        # Admin (agent_user with entire_helpdesk scope) should see the deleted folder
        get trash_meta_path, headers: auth_headers(agent_user)
        expect(response).to have_http_status(:ok)
        expect(parsed_count['folders']).to be >= 1
      ensure
        @account.make_current
        enable_soft_delete!
        restricted_folder.reload
        restricted_folder.restore! if restricted_folder.deleted?
      end

      # Classification: Medium | Type: Feature | Scenario: with_deleted includes active folders for article counting
      # Impact: validates trash_accessible_folders uses with_deleted (not only_deleted) so deleted
      #   articles in active folders are counted when the user has access
      it 'counts deleted articles in active (non-deleted) folders for user with access', testId: '61803570' do
        expect(restricted_folder.deleted?).to be false
        expect(deleted_article_in_restricted_folder.deleted?).to be true

        get trash_meta_path, headers: auth_headers(in_group_agent)
        expect(response).to have_http_status(:ok)
        expect(parsed_count['articles']).to be >= 1
      end

      # Classification: Medium | Type: Feature | Scenario: category counts are not filtered by folder access
      # Impact: validates categories are account-wide — not tied to folder-level visibility
      it 'returns same category count regardless of folder access', testId: '61803570' do
        @account.make_current
        soft_deleted_cat = create_category(name: unique_solution_category_name('trash_ctrl_cat_count'),
                                           description: Faker::Lorem.sentence(word_count: 3),
                                           is_default: false)
        soft_deleted_cat.soft_delete!(agent_user)

        get trash_meta_path, headers: auth_headers(in_group_agent)
        in_cat = parsed_count['categories']

        get trash_meta_path, headers: auth_headers(out_group_agent)
        out_cat = parsed_count['categories']

        expect(in_cat).to eq(out_cat)
      end
    end
  end
end
