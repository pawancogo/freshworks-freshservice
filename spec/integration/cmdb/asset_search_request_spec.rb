# frozen_string_literal: true

# Request spec for GET /api/_/assets/search (private API).
# Converted from freshservice_automation/spec/ESM/API_V2/cmdb/assets/esm_asset_search_spec.rb.
# Covers: partial/full-text search, pagination, ci_type_id with sub-types and ids_to_exclude,
# trashed assets, and authorization (view_ci / manage_ci / delete_ci / no-ci-privilege).
RSpec.describe 'API Asset Search (Private)', type: :request do
  include Integration::Assets::AssetsApiHelper
  include Integration::Assets::SearchServiceStub
  include Integration::UserManagement::AgentRoleApiHelper
  include Integration::UserManagement::AgentApiHelper

  before_all do
    @account = make_account_current
  end

  let_it_be(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }
  let(:headers) { {} }

  before do
    @account.make_current
    enable_feature(:cmdb)
    stub_search_service_query
    headers['HTTP_COOKIE'] = generate_cookie(admin_user)
  end

  after do
    @account.make_current
    disable_feature(:cmdb)
  end

  xdescribe 'GET /api/_/assets/search' do
    # ──────────────────────────────────────────────
    # Partial and full-text search (ESM e.step blocks -> separate it blocks)
    # ──────────────────────────────────────────────
    context 'when searching with query (partial and full text)' do
      let(:ci_type) { create_ci_type_for_account(@account, label: "Search #{SecureRandom.hex(4)}") }

      it 'returns matching assets for each search pattern', testID: '61643944' do
        pattern_assets = create_list_of_assets(@account, ci_type, 2, name_prefix: 'Pattern')
        new_test_assets = create_list_of_assets(@account, ci_type, 2, name_prefix: 'New-test')
        assets_by_pattern = { 'Pattern' => pattern_assets, 'New-test' => new_test_assets }

        assets_by_pattern.each do |pattern, expected_assets|
          expected_ids = expected_assets.map(&:display_id)
          search_assets(query: pattern, per_page: 100, ci_type_id: ci_type.id, headers: headers)
          aggregate_failures "search for #{pattern}" do
            expect(response).to have_http_status(:ok)
            json = parse_response_body
            returned_ids = json['results'].map { |r| r['display_id'] }
            expect(returned_ids).to match_array(expected_ids)
            expect(json['meta']['count']).to eq(expected_assets.size)
            json['results'].each do |r|
              expect(r).to include('id', 'display_id', 'name')
              expect(r['name']).to include(pattern)
            end
          end
        end
      end

      it 'returns assets matching a substring of the pattern', testID: '61643944' do
        new_test_assets = create_list_of_assets(@account, ci_type, 2, name_prefix: 'New-test')
        expected_ids = new_test_assets.map(&:display_id)

        search_assets(query: 'test', per_page: 100, ci_type_id: ci_type.id, headers: headers)
        aggregate_failures do
          expect(response).to have_http_status(:ok)
          json = parse_response_body
          returned_ids = json['results'].map { |r| r['display_id'] }
          expect(returned_ids).to match_array(expected_ids)
          expect(json['meta']['count']).to eq(new_test_assets.size)
          json['results'].each do |r|
            expect(r['name'].downcase).to include('test')
          end
        end
      end

      it 'returns assets when searching by asset type name', testID: '61643944' do
        created_assets = create_list_of_assets(@account, ci_type, 2, name_prefix: "Pattern #{ci_type.label}")
        expected_ids = created_assets.map(&:display_id)

        search_assets(query: ci_type.label, per_page: 100, ci_type_id: ci_type.id, headers: headers)
        aggregate_failures do
          expect(response).to have_http_status(:ok)
          json = parse_response_body
          returned_ids = json['results'].map { |r| r['display_id'] }
          expect(returned_ids).to match_array(expected_ids)
          expect(json['meta']['count']).to eq(created_assets.size)
        end
      end

      it 'returns exactly one result for full-text search with complete asset name', testID: '61643944' do
        unique_name = "FullTextUnique #{SecureRandom.hex(6)}"
        assets = create_list_of_assets(@account, ci_type, 1, name_prefix: unique_name)
        expected_id = assets.first.display_id

        search_assets(query: unique_name, per_page: 100, headers: headers)
        aggregate_failures do
          expect(response).to have_http_status(:ok)
          json = parse_response_body
          expect(json['meta']['count']).to eq(1)
          expect(json['results'].first['display_id']).to eq(expected_id)
          expect(json['results'].first['name']).to include(unique_name)
        end
      end
    end

    # ──────────────────────────────────────────────
    # Pagination
    # ──────────────────────────────────────────────
    context 'when using per_page and page params' do
      it 'returns paginated results with correct meta count', testID: '61643945' do
        ci_type = create_ci_type_for_account(@account, label: "Page #{SecureRandom.hex(4)}")
        created_assets = create_list_of_assets(@account, ci_type, 6)
        all_expected_ids = created_assets.map(&:display_id)

        search_assets(query: nil, per_page: 2, page: 2, ci_type_id: ci_type.id, headers: headers)

        aggregate_failures do
          expect(response).to have_http_status(:ok)
          json = parse_response_body
          expect(json['results'].size).to be <= 2
          expect(json['meta']['count']).to eq(6)
          returned_ids = json['results'].map { |r| r['display_id'] }
          expect(returned_ids - all_expected_ids).to be_empty
        end
      end
    end

    # ──────────────────────────────────────────────
    # ci_type_id filtering (with sub-types) and ids_to_exclude
    # ──────────────────────────────────────────────
    context 'when filtering by ci_type_id and ids_to_exclude' do
      it 'returns assets of the given type and its sub-types', testID: '61643946' do
        parent_type = create_ci_type_for_account(@account, label: "Parent #{SecureRandom.hex(4)}")
        child_type = create_ci_type_for_account(
          @account,
          label: "Child #{SecureRandom.hex(4)}",
          description: 'Sub-type for search spec',
          parent_ci_type: parent_type.id,
          parent_id: parent_type.id
        )
        Cmdb::CiType.clear_from_cache

        parent_assets = create_list_of_assets(@account, parent_type, 2, name_prefix: 'ParentAsset')
        child_assets = create_list_of_assets(@account, child_type, 2, name_prefix: 'ChildAsset')

        search_assets(query: nil, per_page: 100, ci_type_id: parent_type.id, headers: headers)

        aggregate_failures do
          expect(response).to have_http_status(:ok)
          json = parse_response_body
          returned_ids = json['results'].map { |r| r['display_id'] }
          all_expected_ids = (parent_assets + child_assets).map(&:display_id)
          expect(returned_ids).to match_array(all_expected_ids)
          expect(json['meta']['count']).to eq(4)
        end
      end

      it 'excludes specified ids from results', testID: '61643946' do
        ci_type = create_ci_type_for_account(@account, label: "Exclude #{SecureRandom.hex(4)}")
        assets = create_list_of_assets(@account, ci_type, 3)
        exclude_id = assets.first.display_id

        search_assets(
          query: nil,
          per_page: 100,
          ci_type_id: ci_type.id,
          ids_to_exclude: exclude_id,
          headers: headers
        )

        aggregate_failures do
          expect(response).to have_http_status(:ok)
          json = parse_response_body
          display_ids = json['results'].map { |r| r['display_id'] }
          expect(display_ids).not_to include(exclude_id)
          expect(json['meta']['count']).to eq(2)
        end
      end
    end

    # ──────────────────────────────────────────────
    # Trashed (inactive) assets
    # ──────────────────────────────────────────────
    context 'when searching trashed (inactive) assets' do
      it 'returns only trashed assets when trashed=true', testID: '61643947' do
        ci_type = create_ci_type_for_account(@account, label: "Trash #{SecureRandom.hex(4)}")

        trashed_assets = %w[Pattern New-test].flat_map do |pattern|
          create_list_of_assets(@account, ci_type, 2, name_prefix: pattern)
        end
        trashed_assets.each do |ci|
          ci.update_columns(deleted: true)
        end
        trashed_ids = trashed_assets.map(&:display_id)

        search_assets(query: nil, per_page: 100, ci_type_id: ci_type.id, trashed: true, headers: headers)

        aggregate_failures do
          expect(response).to have_http_status(:ok)
          json = parse_response_body
          returned_ids = json['results'].map { |r| r['display_id'] }
          expect(returned_ids).to match_array(trashed_ids)
          expect(json['meta']['count']).to eq(trashed_ids.size)
        end
      end
    end

    # ──────────────────────────────────────────────
    # Authorization: view_ci, manage_ci, delete_ci, and no-ci-privilege
    # Uses AgentRoleApiHelper + AgentApiHelper (included at top level) to
    # create roles and agents via the private API. After creation each
    # agent's privileged_workspaces memcache is cleared so the next
    # privilege check recalculates from the DB.
    # ──────────────────────────────────────────────
    context 'when checking authorization for asset search' do
      let(:admin_headers) { { 'HTTP_COOKIE' => generate_cookie(admin_user) } }
      let(:auth_ci_type) { create_ci_type_for_account(@account, label: "Auth #{SecureRandom.hex(4)}") }
      let(:auth_assets) { create_list_of_assets(@account, auth_ci_type, 2, name_prefix: 'AuthTest') }
      let(:auth_expected_ids) { auth_assets.map(&:display_id) }

      let(:view_ci_role_id) do
        role_json = create_agent_role!(name: "view_ci_#{SecureRandom.hex(4)}",
                                       privileges: [:view_ci], headers: admin_headers)
        @account.make_current
        role_json.dig('role', 'id')
      end

      let(:manage_ci_role_id) do
        role_json = create_agent_role!(name: "manage_ci_#{SecureRandom.hex(4)}",
                                       privileges: %i[view_ci manage_ci], headers: admin_headers)
        @account.make_current
        role_json.dig('role', 'id')
      end

      let(:delete_ci_role_id) do
        role_json = create_agent_role!(name: "delete_ci_#{SecureRandom.hex(4)}",
                                       privileges: %i[view_ci manage_ci delete_ci], headers: admin_headers)
        @account.make_current
        role_json.dig('role', 'id')
      end

      let(:no_ci_role_id) do
        role_json = create_agent_role!(name: "no_ci_#{SecureRandom.hex(4)}",
                                       privileges: [:manage_tickets], headers: admin_headers)
        @account.make_current
        role_json.dig('role', 'id')
      end

      def create_agent_with_role(role_id:)
        agent_hash = create_agent!(headers: admin_headers,
                                   roles: [{ role_id: role_id, assignment_scope: 'entire_helpdesk' }])
        @account.make_current
        user = User.find(agent_hash['id'])
        user.clear_privileged_workspaces_cache
        user
      end

      let(:view_ci_user)   { create_agent_with_role(role_id: view_ci_role_id) }
      let(:manage_ci_user) { create_agent_with_role(role_id: manage_ci_role_id) }
      let(:delete_ci_user) { create_agent_with_role(role_id: delete_ci_role_id) }
      let(:no_ci_user)     { create_agent_with_role(role_id: no_ci_role_id) }

      it 'allows access for agent with view_ci privilege', testID: '61643948' do
        auth_assets # force creation
        headers.delete('HTTP_COOKIE')
        headers['Authorization'] = generate_authorization_header(view_ci_user)
        @account.make_current
        search_assets(query: 'AuthTest', per_page: 100, ci_type_id: auth_ci_type.id, headers: headers)

        aggregate_failures do
          expect(response).to have_http_status(:ok)
          json = parse_response_body
          returned_ids = json['results'].map { |r| r['display_id'] }
          expect(returned_ids).to match_array(auth_expected_ids)
          expect(json['meta']['count']).to eq(auth_assets.size)
        end
      end

      it 'allows access for agent with manage_ci privilege', testID: '61643948' do
        auth_assets # force creation
        headers.delete('HTTP_COOKIE')
        headers['Authorization'] = generate_authorization_header(manage_ci_user)
        @account.make_current
        search_assets(query: 'AuthTest', per_page: 100, ci_type_id: auth_ci_type.id, headers: headers)

        aggregate_failures do
          expect(response).to have_http_status(:ok)
          json = parse_response_body
          returned_ids = json['results'].map { |r| r['display_id'] }
          expect(returned_ids).to match_array(auth_expected_ids)
          expect(json['meta']['count']).to eq(auth_assets.size)
        end
      end

      it 'allows access for agent with delete_ci privilege', testID: '61643948' do
        auth_assets # force creation
        headers.delete('HTTP_COOKIE')
        headers['Authorization'] = generate_authorization_header(delete_ci_user)
        @account.make_current
        search_assets(query: 'AuthTest', per_page: 100, ci_type_id: auth_ci_type.id, headers: headers)

        aggregate_failures do
          expect(response).to have_http_status(:ok)
          json = parse_response_body
          returned_ids = json['results'].map { |r| r['display_id'] }
          expect(returned_ids).to match_array(auth_expected_ids)
          expect(json['meta']['count']).to eq(auth_assets.size)
        end
      end

      it 'returns 403 for agent without any CI privilege', testID: '61643948' do
        headers['HTTP_COOKIE'] = generate_cookie(no_ci_user)
        @account.make_current
        search_assets(query: 'AuthTest', per_page: 100, headers: headers)

        aggregate_failures do
          expect(response).to have_http_status(:forbidden)
          json = parse_response_body
          expect(json['code']).to eq('access_denied')
          expect(json['message']).to eq('You are not authorized to perform this action.')
        end
      end
    end
  end
end
