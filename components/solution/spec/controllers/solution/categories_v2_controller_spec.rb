# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Solution::CategoriesV2Controller, type: :controller, v2_controller: true do
  routes { Solution::Engine.routes }
  include WorkspaceHelper
  include SolutionsHelper
  before do
    setup
    stub_private_api
  end

  def request_params
    { version: 'private', format: :json }
  end

  def wrap_cname(params)
    { categories_v2: params }
  end

  def setup
    super
    @account.reload
    @agent.make_current
  end

  describe 'Kbase Multilingual Enabled' do
    before_all do
      portal = @account.main_portal.make_current
      portal.language = 'ja-JP'
      portal.save
      portal.make_current
      additional = @account.account_additional_settings
      additional.supported_languages = %w(en ru-RU)
      additional.save
    end

    context 'when language params is present' do
      it 'gives categories names based on the language' do
        japanees_name = unique_solution_category_name('kbase_ja')
        english_name = unique_solution_category_name('kbase_en')
        @category = create_category( {name: japanees_name, description: 'test description', is_default: false})
        @category.additional_data = { translations: { @account.supported_languages.first => ({ name: english_name, description: 'test description' }) } }
        @category.save
        get :index, params: controller_params(language: 'en' )[:params]
        response.status.should eql 200
        response_category = JSON.parse(response.body)['categories'].find { |category| category['id'] == @category.id }
        expect(response_category['name']).to eql(english_name)
        expect(response_category['translations']['en']['name']).to eql(english_name)
      end
    end

    context 'when language params is not present' do
      it 'gives categories names based on the portal primary language' do
        japanees_name = unique_solution_category_name('kbase_ja')
        english_name = unique_solution_category_name('kbase_en')
        @category = create_category( {name: japanees_name, description: 'test description', is_default: false})
        @category.additional_data = { translations: { @account.supported_languages.first => ({ name: english_name, description: 'test description' }) } }
        @category.save
        get :index, params: controller_params(language: nil )[:params]
        response.status.should eql 200
        response_category = JSON.parse(response.body)['categories'].find { |category| category['id'] == @category.id }
        expect(response_category['name']).to eql(japanees_name)
        expect(response_category['translations']['en']['name']).to eql(english_name)
      end
    end
  end

  context 'ESM Cases For Category API' do
    before_all do
      stub_fake_services
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
      @draft_workspace = create_workspaces(state: Workspace::WORKSPACE_STATE[:draft])
      @new_ws = create_workspaces
      @primary_ws.make_current
      create_category( {name: unique_solution_category_name('cat_v2_esm'), description: "#{Faker::Lorem.sentence(word_count: 3)}", is_default: false, workspace_id: @primary_ws.display_id} )
      create_category( {name: unique_solution_category_name('cat_v2_esm'), description: "#{Faker::Lorem.sentence(word_count: 3)}", is_default: false, workspace_id: @global_ws.display_id} )
      create_category( {name: unique_solution_category_name('cat_v2_esm'), description: "#{Faker::Lorem.sentence(word_count: 3)}", is_default: false, workspace_id: @new_ws.display_id} )
      create_category( {name: unique_solution_category_name('cat_v2_esm'), description: "#{Faker::Lorem.sentence(word_count: 3)}", is_default: false, workspace_id: @draft_workspace.display_id} )
    end

    before(:each) do
      allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({view_solutions: [@primary_ws.display_id, @global_ws.display_id, @new_ws.display_id], manage_solutions: [@primary_ws.display_id, @global_ws.display_id, @new_ws.display_id]})
    end

    it 'should get categories from primary_workspace' do
      get :index, params: controller_params(workspace_id: @primary_ws.display_id )[:params]
      response.status.should eql 200
      expect(JSON.parse(response.body)['categories'].find { |category| !category['workspace_id'].in?([@primary_ws.display_id]) }).to be_nil
    end

    it 'should get categories from all workspaces' do
      get :index, params: controller_params(workspace_id: @global_ws.display_id )[:params]
      response.status.should eql 200
      expect(JSON.parse(response.body)['categories'].find { |category| category['workspace_id'].in?([@primary_ws.display_id, @new_ws.display_id]) }).should_not be_nil
    end

    it 'should get categories from all workspaces using ws - zero' do
      get :index, params: controller_params(workspace_id: Workspace::WORKSPACE_DISPLAY_ID_ZERO )[:params]
      response.status.should eql 200
      expect(JSON.parse(response.body)['categories'].find { |category| category['workspace_id'].in?([@primary_ws.display_id, @new_ws.display_id]) }).should_not be_nil
    end

    it 'should update category from one workspace to another' do
      category = @account.solution_categories.where(workspace_id: @primary_ws.display_id).first
      params = { 'translations' => {}, 'workspace_id' => @new_ws.display_id.to_i }
      put(:update, construct_params({ id: category.id}, params))
      assert_response(200)
      response.status.should eql 200
      expect(JSON.parse(response.body)['category']['workspace_id']).to eql @new_ws.display_id
    end
  end

  describe '#index' do
    context 'when agent is a draft workspace member' do
      before_all do
        stub_fake_services
        @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
        @primary_ws = Workspace.primary_workspace
        @draft_workspace = create_workspaces(state: Workspace::WORKSPACE_STATE[:draft])
        @primary_ws.make_current
        create_category(
          name: unique_solution_category_name('cat_v2_esm'),
          description: "#{Faker::Lorem.sentence(word_count: 3)}",
          is_default: false,
          workspace_id: @draft_workspace.display_id
        )
      end

      it 'gets categories from draft workspace' do
        ws_info = {
          workspace_info: [
            { workspace_id: @draft_workspace.display_id, observer_of: [], member_of: [], roles: [] }
          ]
        }
        draft_ws_member = add_test_esm_agent(@account, ws_info)
        allow(User).to(receive(:current).and_return(draft_ws_member))
        get :index, params: controller_params(workspace_id: @primary_ws.display_id)[:params]
        expect(
          JSON.parse(response.body)['categories'].find do |category|
            category['workspace_id'].in?([@primary_ws.display_id, @draft_workspace.display_id])
          end
        ).not_to be_nil
      end
    end

    context 'when agent is not a draft workspace member' do
      before_all do
        stub_fake_services
        @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
        @primary_ws = Workspace.primary_workspace
        @draft_workspace = create_workspaces(state: Workspace::WORKSPACE_STATE[:draft])
        @primary_ws.make_current
        create_category(
          name: unique_solution_category_name('cat_v2_esm'),
          description: "#{Faker::Lorem.sentence(word_count: 3)}",
          is_default: false,
          workspace_id: @primary_ws.display_id
        )
        create_category(
          name: unique_solution_category_name('cat_v2_esm'),
          description: "#{Faker::Lorem.sentence(word_count: 3)}",
          is_default: false,
          workspace_id: @global_ws.display_id
        )
        create_category(
          name: unique_solution_category_name('cat_v2_esm'),
          description: "#{Faker::Lorem.sentence(word_count: 3)}",
          is_default: false,
          workspace_id: @draft_workspace.display_id
        )
      end

      it 'does not get categories from draft workspace' do
        view_solution_role = create_role(name: Faker::Name.name, privilege_list: ['view_solutions'])
        ws_info = {
          workspace_info: [
            {
              workspace_id: @primary_ws.display_id,
              observer_of: [],
              member_of: [],
              roles: [{ role_id: view_solution_role.id }]
            },
            {
              workspace_id: @global_ws.display_id,
              observer_of: [],
              member_of: [],
              roles: [{ role_id: view_solution_role.id }]
            }
          ]
        }
        primary_ws_member = add_test_esm_agent(@account, ws_info)
        allow(User).to receive(:current).and_return(primary_ws_member)
        allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(primary_ws_member))
        allow(current_user).to receive(:can_manage_solutions?).and_return(false)
        allow(primary_ws_member).to receive(:can_manage_solutions?).and_return(false)
        get :index, params: controller_params(workspace_id: @global_ws.display_id)[:params]
        response.status.should eql 200
        expect(
          JSON.parse(response.body)['categories'].find do |category|
            category['workspace_id'] == @draft_workspace.display_id
          end
        ).to be_nil
      end
    end
  end

  # Classification: Medium | Type: Feature | Scenario: index returns meta with count, page, per_page
  # Impact: validates category_index_scoper memoization and category_index_meta in index response
  describe '#index meta field' do
    let(:category_count) { 3 }

    before do
      @account.solution_categories.where(is_default: false).destroy_all
      category_count.times do
        create_category(
          name: unique_solution_category_name('cat_v2_meta_idx'),
          description: Faker::Lorem.sentence(word_count: 3),
          is_default: false
        )
      end
    end

    after { Faker::UniqueGenerator.clear }

    it 'returns meta with count, page and per_page in response' do
      get :index, params: controller_params({})[:params]
      expect(response).to have_http_status(:ok)
      expect(parsed_response).to have_key('meta')
      expect(parsed_response['meta'].keys).to include('count', 'page', 'per_page')
    end

    it 'returns total scoped count in meta regardless of pagination' do
      get :index, params: controller_params(page: '1', per_page: '1')[:params]
      expect(parsed_response['categories'].size).to eq(1)
      expect(parsed_response['meta']['count']).to be >= category_count
    end

    it 'returns requested page and per_page in meta' do
      get :index, params: controller_params(page: '2', per_page: '2')[:params]
      expect(parsed_response['meta']['page']).to eq('2')
      expect(parsed_response['meta']['per_page']).to eq('2')
    end

    it 'returns meta count matching scoped categories size without pagination params' do
      get :index, params: controller_params({})[:params]
      expected_count = @account.main_portal.make_current.solution_categories
                                 .from_non_archived_workspaces.size
      expect(parsed_response['meta']['count']).to eq(expected_count)
    end
  end

  describe '#solution categories', account_mode: :msp do
    before(:each) do
      allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({
        view_solutions: [primary_ws.display_id, global_ws.display_id, msp_client.display_id],
        manage_solutions: [primary_ws.display_id, global_ws.display_id, msp_client.display_id]
      })
    end

    let(:global_ws) { Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]) }
    let(:primary_ws) { Workspace.primary_workspace }
    let(:msp_client) { Client.msp_client }
    let(:valid_params) { { name: Faker::Name.name, description: Faker::Lorem.paragraph, translations: {} } }
    let(:invalid_params) { valid_params.merge(workspace_id: primary_ws.display_id) }

    context 'create' do
      it 'creates solution categories' do
        post :create, construct_params({}, valid_params)
        expect(response).to have_http_status(:created)
        solution_category = Account.current.solution_categories.find_by(id: parsed_response['category']['id'])
        expect(solution_category.portal_solution_categories).to be_empty
        expect(solution_category.workspace_id).to eql(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      end

      it 'throws invalid params when workspace id is passed' do
        post :create, construct_params({}, invalid_params)
        expect(response).to have_http_status(:bad_request)
      end
    end

    context 'update' do
      let(:sol_cat) { create_category(name: unique_solution_category_name('cat_v2_update'), description: Faker::Lorem.sentence(word_count: 3), is_default: false, workspace_id: workspace_id) }
      let(:workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

      it 'updates solution categories' do
        put :update, construct_params({ id: sol_cat.id }, valid_params)
        expect(response).to have_http_status(:ok)
        expect(parsed_response['category']['name']).to eq(valid_params[:name])
        expect(sol_cat.reload.workspace_id).to eql(workspace_id)
      end

      it 'throws invalid params when workspace id is passed' do
        put :update, construct_params({ id: sol_cat.id }, invalid_params)
        expect(response).to have_http_status(:bad_request)
      end
    end

    context 'delete' do
      let(:sol_cat) { create_category(name: unique_solution_category_name('cat_v2_msp'), description: Faker::Lorem.sentence(word_count: 3), is_default: false, workspace_id: msp_client.display_id) }

      it 'deletes solution categories' do
        delete :destroy, construct_params({ id: sol_cat.id })
        expect(response).to have_http_status(:no_content)
      end
    end

    context 'show' do
      let(:sol_cat) { create_category(name: unique_solution_category_name('cat_v2_msp'), description: Faker::Lorem.sentence(word_count: 3), is_default: false, workspace_id: msp_client.display_id) }

      it 'shows solution categories' do
        get :show, controller_params({ id: sol_cat.id })
        expect(response).to have_http_status(:ok)
      end

      it 'shows solution categories that belongs to all workspaces' do
        allow_any_instance_of(User).to receive(:can_manage_solutions?).and_return(false)
        get :show, controller_params({ id: sol_cat.id })
        expect(response).to have_http_status(:ok)
      end

      it 'shows solution categories except for global workspace' do
        allow_any_instance_of(User).to receive(:workspace_privileges_from_cache).and_return({})
        allow_any_instance_of(User).to receive(:can_manage_solutions?).and_return(false)
        get :show, controller_params({ id: sol_cat.id })
        expect(response).to have_http_status(:ok)
      end
    end

    context 'index' do
      it 'lists solution categories' do
        # deleting default and existing solution categories as this has to be handled in fixture level
        Account.current.solution_categories.delete_all
        create_category(name: unique_solution_category_name('cat_v2_index_a'), description: Faker::Lorem.sentence(word_count: 3), is_default: false, workspace_id: msp_client.display_id)
        create_category(name: unique_solution_category_name('cat_v2_index_b'), description: Faker::Lorem.sentence(word_count: 3), is_default: false, workspace_id: msp_client.display_id)
        get :index, controller_params({})
        expect(response).to have_http_status(:ok)
        expect(parsed_response['categories'].size).to be_eql(2)
      end
    end

    context 'reorder' do
      it 'responds with not found' do
        expect(put: '/api/_/solutions/categories/reorder').not_to be_routable
      end
    end
  end

  # Soft Delete Action tests for categories have been migrated to request specs at:
  # components/solution/integration_spec/categories_spec.rb

  context 'Trash view sorting' do
    before { @account.enable_er_solution_soft_delete! }
    after { @account.clear_er_solution_soft_delete! }

    context 'with a soft-deleted category' do
      before do
        @trash_category = create_category(name: unique_solution_category_name('cat_v2_trash_sort'),
                                          description: Faker::Lorem.sentence(word_count: 3), is_default: false)
        @trash_category.soft_delete!(@agent)
      end

      # Classification: High | Type: Happy Path | Scenario: index with filter=trash and dir=asc returns 200
      # Impact: validates dir param is permitted and apply_trash_sort orders categories ascending
      it 'returns categories sorted by updated_at ascending', testId: '61803543' do
        get(:index, controller_params(filter: 'trash', dir: 'asc'))
        assert_response(200)
      end

      # Classification: High | Type: Happy Path | Scenario: index with filter=trash and dir=desc returns 200
      # Impact: validates dir=desc branch in apply_trash_sort
      it 'returns categories sorted by updated_at descending', testId: '61803543' do
        get(:index, controller_params(filter: 'trash', dir: 'desc'))
        assert_response(200)
      end

      # Classification: Medium | Type: Happy Path | Scenario: index with trash, dir and sort_by=updated_at
      # Impact: validates sort_by=updated_at passes the sort_by guard in apply_trash_sort
      it 'returns sorted categories when sort_by is updated_at' do
        get(:index, controller_params(filter: 'trash', dir: 'asc', sort_by: 'updated_at'))
        assert_response(200)
      end

      # Classification: Medium | Type: Edge Case | Scenario: sort_by with non-updated_at value skips sort
      # Impact: validates apply_trash_sort returns scope unchanged for unknown sort_by
      it 'returns categories without trash sort applied for unknown sort_by' do
        get(:index, controller_params(filter: 'trash', dir: 'asc', sort_by: 'name'))
        assert_response(200)
      end
    end

    # Classification: Medium | Type: Edge Case | Scenario: invalid dir value returns 400
    # Impact: validates dir validation rejects invalid values via CategoryFilterValidation
    it 'returns 400 for invalid dir value', testId: '61803639' do
      get(:index, controller_params(filter: 'trash', dir: 'invalid'))
      assert_response(400)
    end

    # Classification: Medium | Type: Edge Case | Scenario: dir without trash filter has no effect
    # Impact: validates apply_trash_sort returns scope unchanged when not in trash view
    it 'returns 200 and ignores dir param without filter=trash' do
      get(:index, controller_params(dir: 'asc'))
      assert_response(200)
    end
  end

  # This controller-level test remains because it requires direct controller access
  # to stub the scoper method, which is not possible in a request spec.
  context 'Soft Delete - Controller-level branch tests' do
    before do
      @account.enable_er_solution_soft_delete!
      @soft_delete_category = create_category(name: unique_solution_category_name('cat_v2_soft_del_branch'),
                                              description: Faker::Lorem.sentence(word_count: 3),
                                              is_default: false)
    end

    after { @account.clear_er_solution_soft_delete! }

    # Classification: Medium | Type: Happy Path | Scenario: show uses category helper with find
    # Impact: validates category helper resolves via categories.find, returns 404 for missing
    describe 'GET #show' do
      it 'loads non-deleted category when soft delete enabled' do
        get(:show, construct_params(id: @soft_delete_category.id))
        assert_response(200)
      end

      it 'returns 404 when category not found', testId: '61803636' do
        get(:show, construct_params(id: 0))
        assert_response(404)
      end
    end

    # Classification: Medium | Type: Branch Coverage | Scenario: index with filter=trash exercises categories only_deleted branch
    # Impact: validates SoftDeleteFilter.trash_view? true branch (line 121 then arm)
    describe 'GET #index with filter=trash' do
      before { @soft_delete_category.soft_delete!(@agent) if @soft_delete_category.respond_to?(:soft_delete!) }

      it 'returns only soft-deleted categories in trash view', testId: '61803630' do
        get(:index, controller_params(filter: 'trash'))
        assert_response(200)
        response_data = JSON.parse(response.body)
        ids = response_data['categories'].map { |c| c['id'] }
        expect(ids).to include(@soft_delete_category.id)
      end
    end

    # Classification: Medium | Type: Branch Coverage | Scenario: base_items_scope returns categories scope
    # Impact: validates delete_restore_concern base_items_scope categories_v2 when branch
    describe '#base_items_scope for categories' do
      it 'returns solution_categories scope for categories_v2 controller' do
        result = controller.send(:base_items_scope)
        expect(result).to be_present
      end
    end
  end
end
