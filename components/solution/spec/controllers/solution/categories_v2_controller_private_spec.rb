require_relative '../../spec_helper'

module Solution
  RSpec.describe CategoriesV2Controller, type: :controller, v2_controller: true do
    routes { Solution::Engine.routes }
    include(CategoriesCommonCases)
    include SolutionsHelper
    before { setup }
    def request_params
      { :version => "_", :format => :json }
    end
    it("reorder category without reorderlist") do
      put(:reorder, construct_params({}))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("reorderlist").to(eq(response_data[:errors][0][:field]))
      expect("This field cannot be empty").to(eq(response_data[:errors][0][:message]))
    end
    it("reorder category with blank reorderlist") do
      put(:reorder, construct_params(:reorderlist => ({})))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("reorderlist").to(eq(response_data[:errors][0][:field]))
      expect("It should not be blank as this is a mandatory field").to(eq(response_data[:errors][0][:message]))
    end
    it("reorder category with invalid data type") do
      put(:reorder, construct_params(:reorderlist => "test"))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect('Unexpected/invalid field in request').to(eq(response_data[:errors][0][:message]))
    end
    it("reorder category with invalid position value") do
      put(:reorder, construct_params(:reorderlist => ({ :"1" => "test" })))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("position should be of type positive integer").to(eq(response_data[:errors][0][:message]))
    end
    it("reorder category") do
      setup_to_run
      reorderlist = {}
      random_positions = [32, 33, 34, 35]
      ind = 0
      4.times do |_i|
        category = create_category(name: "category #{Time.now.to_i}#{rand(10**8)}", description: 'desc', is_default: false, account_id: 1)
        category.save
      end
      category_ids = @account.solution_categories.limit(4).map(&:id)
      category_ids.each do |id|
        reorderlist[id.to_s] = random_positions[ind]
        ind = (ind + 1)
      end
      put(:reorder, construct_params(:reorderlist => reorderlist))
      assert_response(204)
      expect(@portal.portal_solution_categories.where(:solution_category_id => category_ids).map(&:position)).to(eq(random_positions))
    end
    it("update category with valid translations") do
      begin
        (setup_to_run
        enable_kbase_multilingual_feature
        new_translation = { @account.supported_languages.first => ({ "name" => Faker::Name.name, "description" => Faker::Lorem.paragraph }) }
        params = { "translations" => new_translation }
        put(:update, construct_params({ :id => @category.id }, params))
        assert_response(200)
        match_json(solution_category_pattern(@category.reload))
        expect((@category.translations == new_translation)).to(be_truthy))
      ensure
        disable_kbase_multilingual_feature
      end
    end
    it("update category with invalid translations") do
      begin
        (setup_to_run
        enable_kbase_multilingual_feature
        params = { "translations" => ({ "spanish" => ({ "name" => Faker::Name.name, "description" => Faker::Lorem.paragraph }) }) }
        put(:update, construct_params({ :id => @category.id }, params))
        response_data = parse_response(response.body).deep_symbolize_keys
        assert_response(400)
        expect(I18n.t("solution.new_translation.language_not_supported")).to(eq(response_data[:errors][0][:message])))
      ensure
        disable_kbase_multilingual_feature
      end
    end

    it 'should create a new category with the valid workspace_id' do
      params = {
        'name' => Faker::Name.name,
        'description' => Faker::Lorem.paragraph,
        'workspace_id' => 2,
        'translations' => {}
      }
      post(:create, construct_params({}, params))
      assert_response(201)
      response.status.should eql 201
    end

    it 'should throw invalid workspace_id error for wrong workspace id' do
      params = {
        'name' => Faker::Name.name,
        'description' => Faker::Lorem.paragraph,
        'workspace_id' => 3,
        'translations' => {}
      }
      post(:create, construct_params({}, params))
      assert_response(400)
      response.status.should eql 400
      errors = JSON.parse(response.body)['errors']
      expect(errors[0]['message']).to eql 'Invalid workspace Id'
    end

    it 'should create a new category in primary workspace when workspace id is not provided in request body and user has required access' do
      params = {
        'name' => Faker::Name.name,
        'description' => Faker::Lorem.paragraph,
        'translations' => {}
      }
      post(:create, construct_params({}, params))
      assert_response(201)
      response.status.should eql 201
      created_category = JSON.parse(response.body)['category']
      expect(created_category['workspace_id']).to eql Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    end

    it 'should throw invalid workspace_id error when workspace id is not provided in request body and user does not have access to primary workspace' do
      params = {
        'name' => Faker::Name.name,
        'description' => Faker::Lorem.paragraph,
        'translations' => {}
      }
      allow_any_instance_of(Solution::CategoryValidation).to receive(:user_accessible_workspace?).and_return(false)
      post(:create, construct_params({}, params))
      assert_response(400)
      response.status.should eql 400
      errors = JSON.parse(response.body)['errors']
      expect(errors[0]['message']).to eql 'Invalid workspace Id'
    end

    after do
      @account.disable_msp
    end

    context 'Soft Delete Actions' do
      before do
        allow_any_instance_of(Account).to receive(:er_solution_soft_delete?).and_return(true)
        stub_private_api
        @user = add_test_agent(@account).make_current
      end

      def new_category
        create_category(name: unique_solution_category_name('cat_v2_private'), description: Faker::Lorem.sentence(word_count: 3), is_default: false)
      end

      # Happy Scenario
      describe 'DELETE #destroy with soft delete enabled' do
        it 'soft deletes a category instead of permanent delete', testId: '61803452' do
          category = new_category
          delete(:destroy, construct_params(id: category.id))
          assert_response(204)
          expect(@account.solution_categories.find_by(id: category.id)).to be_nil
          expect(@account.solution_categories.only_deleted.find_by(id: category.id)).to be_present
        end
      end

      # Happy Scenario
      describe 'DELETE #permanent_delete' do
        before do
          @perm_delete_cat = new_category
          @perm_delete_cat.soft_delete!(@user)
        end

        it 'permanently deletes a soft-deleted category', testId: '61803625' do
          delete(:permanent_delete, construct_params(id: @perm_delete_cat.id))
          assert_response(204)
          expect(@account.solution_categories.with_deleted.find_by(id: @perm_delete_cat.id)).to be_nil
        end
      end

      # Edge Case
      describe 'DELETE #permanent_delete for non-deleted category' do
        it 'returns 404 for non-deleted category', testId: '61803627' do
          delete(:permanent_delete, construct_params(id: new_category.id))
          assert_response(404)
        end
      end

      # Happy Scenario
      describe 'PUT #restore' do
        before do
          @restore_cat = new_category
          @restore_cat.soft_delete!(@user)
        end

        it 'restores a soft-deleted category', testId: '61803619' do
          put(:restore, construct_params(id: @restore_cat.id))
          assert_response(200)
          expect(@account.solution_categories.find_by(id: @restore_cat.id)).to be_present
        end
      end

      # Edge Case
      describe 'PUT #restore for non-deleted category' do
        it 'returns 404 for non-deleted category', testId: '61803620' do
          put(:restore, construct_params(id: new_category.id))
          assert_response(404)
        end
      end

      # Edge Case
      context 'when feature disabled' do
        before { allow_any_instance_of(Account).to receive(:er_solution_soft_delete?).and_return(false) }

        it 'returns 403 for permanent_delete', testId: '61803635' do
          delete(:permanent_delete, construct_params(id: new_category.id))
          assert_response(403)
        end

        it 'returns 403 for restore', testId: '61803635' do
          put(:restore, construct_params(id: new_category.id))
          assert_response(403)
        end

        # Edge Case: destroy with feature disabled calls super
        it 'calls original destroy when soft delete feature is off', testId: '61811842' do
          category = new_category
          delete(:destroy, construct_params(id: category.id))
          assert_response(204)
          expect(@account.solution_categories.find_by(id: category.id)).to be_nil
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: restore response returns success
      describe 'PUT #restore response' do
        before do
          @restore_response_cat = new_category
          @restore_response_cat.soft_delete!(@user)
        end

        it 'returns success', testId: '61803619' do
          put(:restore, construct_params(id: @restore_response_cat.id))
          assert_response(200)
          expect(response.body).to be_blank
        end
      end

      # Edge Case: base_items_scope returns solution_categories for categories_v2
      describe '#base_items_scope' do
        it 'returns solution_categories from SoftDeleteSharedConcern' do
          shared_method = Solution::SoftDeleteSharedConcern.instance_method(:base_items_scope)
          result = shared_method.bind_call(controller)
          expect(result).to be_present
        end
      end
    end
  end
end
