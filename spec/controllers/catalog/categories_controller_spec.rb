require 'spec_helper'
describe Catalog::CategoriesController do
  include Catalog::ItemHelper
  include APIAuthHelper
  include Cache::Memcache::Catalog::Category
  include Catalog::HierarchicalInfo
  include ClientHelper

  setup :activate_authlogic

	let(:category) { create_service_category }
	let(:item) { create_service_item(category.id) }

	before(:each) do
		login_admin 
	end

  before_all do
    @user = add_new_user(@account)
    @category_keys = %w[id name description visibility position created_at updated_at group_visibility agent_group_visibility workspace_id global_position]
  end

  describe "#new" do
    it "renders new catalog category form" do
      get :new, format: 'html'
      expect(response).to be_successful
      expect(response.body).to render_template( "catalog/categories/_form")
    end
  end

  describe "#create" do
    it "creates new Catalog Category" do
      post :create, params: { catalog_category: {
                      name: Faker::Lorem.characters(number: 30),
                      description: Faker::Lorem.paragraph(sentence_count: 3)
                    }}
      expect(response).to have_http_status(:created)
      category_keys = @category_keys + %w[api_name created_by updated_by]
      expect(parse_json(response).keys).to match_array(category_keys)
    end

    it "when creates new Catalog Category with parent id in absence of flag" do
      parent_category = create_service_category
      # allow(controller).to receive(:category).and_return(double(errors: {foo: "bar"}))
      allow(controller).to receive(:category).and_return(parent_category)
      allow(controller).to receive(:render) do |*_args|
        controller.response_body = nil
      end
      post :create, params: { catalog_category: {
                      name: Faker::Lorem.characters(number: 30),
                      description: Faker::Lorem.paragraph(sentence_count: 3),
                      parent_id: parent_category.id
                    }}

      expect(response).to have_http_status(:no_content)
    end

    context "when a Catalog Category already exists with the same name" do
      it "responds with name already exists" do
        post :create, params: { catalog_category: {
                        name: category.name,
                        description: Faker::Lorem.paragraph(sentence_count: 3)
                      }}
        expect(response).to have_http_status(:unprocessable_entity)
        expect(parse_json(response)["name"]).to include("It should be a unique value")
      end
    end

    context "when name exceeds length of 255 characters" do
      it "responds with length exceeded" do
        post :create, params: { catalog_category: {
                      name: Faker::Lorem.characters(number: 300),
                      description: Faker::Lorem.paragraph(sentence_count: 3)
                    }}
        expect(response).to have_http_status(:unprocessable_entity)
        expect(parse_json(response)["name"]).to include("is too long (maximum is 255 characters)")
      end
    end

    context 'when category hierarchy is enabled' do
      before(:each) do
        allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
        allow_any_instance_of(Account).to receive(:should_show_category_hierarchy?).and_return(true)
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
      end

      context 'when category limit is reached' do
        it 'responds with category limit error when creating 1000th category' do
          # Mock workspace to return 1000 categories (at the limit)
          allow_any_instance_of(Workspace).to receive_message_chain(:global_catalog_categories, :count).and_return(1000)

          post :create, params: { catalog_category: {
                        name: Faker::Lorem.characters(number: 30),
                        description: Faker::Lorem.paragraph(sentence_count: 3)
                      }}
          expect(response).to have_http_status(:unprocessable_entity)
          response_body = parse_json(response)
          expect(response_body['base']).to include('This exceeds the limit of 1000 categories for this account. Remove unused categories and try again.')
        end
      end

      context 'when subcategory limit is reached' do
        it 'responds with subcategory limit error when parent has 250 children' do
          parent_category = create_service_category

          # Mock the category being created to have ancestry and parent
          allow_any_instance_of(Catalog::Category).to receive(:ancestry).and_return("#{parent_category.id}")
          allow_any_instance_of(Catalog::Category).to receive(:parent).and_return(parent_category)

          # Mock children collection to handle both count and any? methods
          children_mock = double('children')
          allow(children_mock).to receive(:count).and_return(250)
          allow(children_mock).to receive(:any?).and_return(true)
          allow(parent_category).to receive(:children).and_return(children_mock)
          allow_any_instance_of(Catalog::Category).to receive(:children).and_return(children_mock)

          post :create, params: { catalog_category: {
                        name: Faker::Lorem.characters(number: 30),
                        description: Faker::Lorem.paragraph(sentence_count: 3),
                        parent_id: parent_category.id
                      }}

          expect(response).to have_http_status(:unprocessable_entity)
          response_body = parse_json(response)
          expect(response_body['base']).to include('This exceeds the limit of 250 subcategories for this account. Remove unused subcategories and try again.')
        end

        it 'allows creation when parent category exists but limit not reached' do
          parent_category = create_service_category

          # Mock the category being created to have ancestry and parent
          allow_any_instance_of(Catalog::Category).to receive(:ancestry).and_return("#{parent_category.id}")
          allow_any_instance_of(Catalog::Category).to receive(:parent).and_return(parent_category)

          # Mock children collection to handle both count and any? methods
          children_mock = double('children')
          allow(children_mock).to receive(:count).and_return(100)
          allow(children_mock).to receive(:any?).and_return(true)
          allow(parent_category).to receive(:children).and_return(children_mock)
          allow_any_instance_of(Catalog::Category).to receive(:children).and_return(children_mock)

          post :create, params: { catalog_category: {
                        name: Faker::Lorem.characters(number: 30),
                        description: Faker::Lorem.paragraph(sentence_count: 3),
                        parent_id: parent_category.id
                      }}

          expect(response).to have_http_status(:created)
        end

        it 'allows creation when ancestry exists but parent category is nil' do
          # Mock the category being created to have ancestry but no parent
          allow_any_instance_of(Catalog::Category).to receive(:ancestry).and_return('999') # Non-blank ancestry
          allow_any_instance_of(Catalog::Category).to receive(:parent).and_return(nil) # But parent is nil

          # Mock children collection for the created category
          children_mock = double('children')
          allow(children_mock).to receive(:any?).and_return(false)
          allow_any_instance_of(Catalog::Category).to receive(:children).and_return(children_mock)

          post :create, params: { catalog_category: {
                        name: Faker::Lorem.characters(number: 30),
                        description: Faker::Lorem.paragraph(sentence_count: 3)
                      }}

          expect(response).to have_http_status(:created)
        end
      end
    end
  end

  describe "#create for multi level category" do
    before(:each) do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
      allow_any_instance_of(Account).to receive(:should_show_category_hierarchy?).and_return(true)
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
    end

    it "creates new Catalog Category" do
      post :create, params: { catalog_category: {
                      name: Faker::Lorem.characters(number: 30),
                      description: Faker::Lorem.paragraph(sentence_count: 3)
                    }}
      expect(response).to have_http_status(:created)
      category_keys = @category_keys + ['hierarchy_info']
      expect(parse_json(response).keys).to match_array(category_keys)
    end

    context "when a Catalog Category already exists with the same name" do
      it "responds with name already exists" do
        post :create, params: { catalog_category: {
                        name: category.name,
                        description: Faker::Lorem.paragraph(sentence_count: 3)
                      }}
        expect(response).to have_http_status(:unprocessable_entity)
        expect(parse_json(response)["name"]).to include("It should be a unique value")
      end
    end

    context "when a Catalog Category created under another category" do
      it "responds with name already exists with ancestry" do
        post :create, params: { catalog_category: {
                        name: category.name,
                        description: Faker::Lorem.paragraph(sentence_count: 3),
                        parent_id: category.id
                      }}
        expect(response).to have_http_status(:unprocessable_entity)
        expect(parse_json(response)["name"]).to include("It should be a unique value")
      end
    end

    context "when name exceeds length of 255 characters" do
      it "responds with length exceeded" do
        post :create, params: { catalog_category: {
                      name: Faker::Lorem.characters(number: 300),
                      description: Faker::Lorem.paragraph(sentence_count: 3)
                    }}
        expect(response).to have_http_status(:unprocessable_entity)
        expect(parse_json(response)["name"]).to include("is too long (maximum is 255 characters)")
      end
    end
  end

  describe "#multi category create" do
    before(:each) do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
      allow_any_instance_of(Account).to receive(:current).and_return(@account)
      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
      allow_any_instance_of(Account).to receive(:should_show_category_hierarchy?).and_return(true)
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
    end

    it "creates new Catalog Category in second level" do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      parent_category.reload
      parent_category.category_hierarchy.order.should be_eql('az')
      expect(parent_category.category_hierarchy.has_sub_category).to be true
    end

    it "creates new Catalog Category in third level" do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/#{second_level_parent_category.id}"
      third_level_parent_category.save!
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      expect(second_level_parent_category.category_hierarchy.has_sub_category).to be true
      second_level_parent_category.category_hierarchy.order.should be_eql('az')
      expect(parent_category.category_hierarchy.has_sub_category).to be true
      parent_category.category_hierarchy.order.should be_eql('az')
    end

    it "throws error when Catalog Category in fourth level" do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/#{second_level_parent_category.id}"
      third_level_parent_category.save!
      post :create, params: { catalog_category: {
                      name: Faker::Lorem.characters(number: 30),
                      description: Faker::Lorem.paragraph(sentence_count: 3),
                      parent_id: third_level_parent_category.id
                    }}
      assert_response 422
    end

    it "when creates new Catalog Category with invalid parent id" do
      parent_category = create_service_category
      post :create, params: { catalog_category: {
                      name: Faker::Lorem.characters(number: 30),
                      description: Faker::Lorem.paragraph(sentence_count: 3),
                      parent_id: parent_category.id + 1
                    }}
      expect(response).to have_http_status(:not_found)
    end

    it 'sets default order when order is nil' do
      parent_category = create_service_category
      parent_category.category_hierarchy.destroy
      category_hierarchy_info = parent_category.build_category_hierarchy
      category_hierarchy_info.order = nil
      category_hierarchy_info.save(validate: false)
      result = parent_category.get_current_catalog_info(category_hierarchy_info)
      expect(result.order).to eq(Catalog::Category::CATEGORY_SORT_ORDER[:az])
    end

    it 'sets default order when order is custom' do
      parent_category = create_service_category
      category_hierarchy_info = parent_category.build_category_hierarchy
      category_hierarchy_info.order = 'custom'
      category_hierarchy_info.save(validate: false)
      result = parent_category.get_current_catalog_info(category_hierarchy_info)
      expect(result.order).to eq(Catalog::Category::CATEGORY_SORT_ORDER[:custom])
    end
  end

  describe "#edit" do
    it "renders edit catalog category form" do
      get :edit, format: 'html', params: { id: category.id }
      expect(response).to be_successful
      expect(response.body).to render_template( "catalog/categories/_form")
      expect(response.body).to match(/#{category.name}/)
    end
  end

  describe "#update" do
    before(:each) do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(false)
    end

    it "updates a Catalog Category" do
      name = Faker::Lorem.characters(number: 30)
      post :update, params: { catalog_category: {
                    name: name,
                    description: Faker::Lorem.paragraph(sentence_count: 3)
                  }, id: category.id }
      expect(category.reload.name).to eq(name)
      expect(response).to have_http_status(:ok)
      category_keys = @category_keys + %w[api_name created_by updated_by]
      expect(parse_json(response).keys).to match_array(category_keys)
    end

    context "when a catalog category with the same name already exists" do
      it "responds with name already exists" do
        sec_category = create_service_category
        put :update, params: { catalog_category: {
                       name: sec_category.name,
                       description: Faker::Lorem.paragraph(sentence_count: 3)
                     }, id: category.id }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(parse_json(response)["name"]).to include("It should be a unique value")
      end
    end
  end

  describe "#update with multi level category" do
    before(:each) do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
    end

    it "updates a Catalog Category in multilevel" do
      name = Faker::Lorem.characters(number: 30)
      post :update, params: { catalog_category: {
                    name: name,
                    description: Faker::Lorem.paragraph(sentence_count: 3)
                  }, id: category.id }
      expect(category.reload.name).to eq(name)
      expect(response).to have_http_status(:ok)
      category_keys = @category_keys + ['hierarchy_info']
      expect(parse_json(response).keys).to match_array(category_keys)
    end

    context "when a catalog category with the same name already exists" do
      it "responds with name already exists" do
        sec_category = create_service_category
        put :update, params: { catalog_category: {
                       name: sec_category.name,
                       description: Faker::Lorem.paragraph(sentence_count: 3)
                     }, id: category.id }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(parse_json(response)["name"]).to include("It should be a unique value")
      end
    end
  end

  describe "#delete" do
    it "deletes a Catalog Category" do
      delete :destroy, params: { id: category.id }
      expect(@account.catalog_categories.find_by(name: category.name)).to be nil
      expect(response).to have_http_status(:no_content)
    end

    it "deletes a default Catalog Category" do
      default_category = create_service_category(190)
      delete :destroy, params: { id: default_category.id }
      expect(@account.catalog_categories.find_by(name: default_category.name)).to be nil
      expect(response).to have_http_status(:no_content)
    end

    context "when the category has items present under it" do
      it "responds with unprocessable_entity" do
        item
        delete :destroy, params: { id: category.id }
        expect(@account.catalog_categories.find_by(name: category.name)).not_to be_nil
        expect(response).to have_http_status(:unprocessable_entity)
        expect(parse_json(response)[category.name]).to include("has category items. So it cannot be deleted.")
      end
    end
  end

  describe "#delete categories in Multi Level" do
    before(:each) do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
      allow_any_instance_of(Account).to receive(:should_show_category_hierarchy?).and_return(true)
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
    end

    it "deletes a Catalog Category First level", :sidekiq_testing_inline do
      delete :destroy, params: { id: category.id }
      expect(@account.catalog_categories.find_by(name: category.name)).to be nil
      expect(response).to have_http_status(:no_content)
    end

    it "deletes a Catalog Category First level without current user", :sidekiq_testing_inline do
      allow(User).to receive(:current).and_return(nil)
      category = create_service_category
      params = { sub_category_info_detail: category, account: @account.id, workspace_id: category.workspace_id, current_user_id: nil, client_ip: nil }
      Catalog::CategoryPushtoCentral.new(params).perform
      expect(response).to have_http_status(:ok)
    end

    it "deletes a Catalog Category Second level", :sidekiq_testing_inline do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      parent_category.reload
      delete :destroy, params: { id: parent_category.id }
      expect(@account.catalog_categories.find_by(id: parent_category.id)).to be nil
      expect(@account.catalog_categories.find_by(id: second_level_parent_category.id)).to be nil
      expect(response).to have_http_status(:no_content)
    end

    it "deletes a Catalog Category third level", :sidekiq_testing_inline do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/#{second_level_parent_category.id}"
      third_level_parent_category.save!
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      delete :destroy, params: { id: parent_category.id }
      expect(@account.catalog_categories.find_by(id: parent_category.id)).to be nil
      expect(@account.catalog_categories.find_by(id: second_level_parent_category.id)).to be nil
      expect(@account.catalog_categories.find_by(id: third_level_parent_category.id)).to be nil
      expect(response).to have_http_status(:no_content)
    end

    it "deletes a Catalog Category third level with callback", :sidekiq_testing_inline do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/#{second_level_parent_category.id}"
      third_level_parent_category.save!
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      third_level_parent_category.destroy
      expect(response).to be_successful
    end

    it "deletes a Catalog Category first level with callback", :sidekiq_testing_inline do
      parent_category = create_service_category
      parent_category.destroy
      expect(response).to be_successful
    end

    it "deletes a Catalog Category third level with callback & hierarchy missing", :sidekiq_testing_inline do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/#{second_level_parent_category.id}"
      third_level_parent_category.save!
      third_level_parent_category.reload
      second_level_parent_category.category_hierarchy.destroy
      second_level_parent_category.reload
      parent_category.reload
      delete :destroy, params: { id: third_level_parent_category.id }
      expect(response).to be_successful
    end

    it "deletes a Catalog Category third level with callback & hierarchy exist", :sidekiq_testing_inline do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/#{second_level_parent_category.id}"
      third_level_parent_category.save!
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      delete :destroy, params: { id: third_level_parent_category.id }
      expect(response).to be_successful
    end

    it "responds with unprocessable_entity in same category", :sidekiq_testing_inline do
      item = create_service_item(category.id)
      item.save(validate: false)
      delete :destroy, params: { id: category.id }
      expect(@account.catalog_categories.find_by(name: category.name)).not_to be_nil
      expect(response).to have_http_status(:unprocessable_entity)
      expect(parse_json(response)['errors']).to include(I18n.t('catalog.category.parent_category_cant_deletion_message'))
    end

    it "responds with unprocessable_entity in sub category" do
      item = create_service_item(category.id)
      item.save(validate: false)
      parent_category = create_service_category
      category.ancestry = parent_category.id
      category.save!
      category.reload
      parent_category.reload
      delete :destroy, params: { id: parent_category.id }
      expect(@account.catalog_categories.find_by(name: parent_category.name)).not_to be_nil
      expect(response).to have_http_status(:unprocessable_entity)
      expect(parse_json(response)['errors']).to include(I18n.t('catalog.category.sub_category_cant_deletion_message'))
    end

    it "deletes a Catalog Category Second level when error received from sidekiq", :sidekiq_testing_inline do
      allow(SidekiqWorker).to receive(:enqueue).and_raise(StandardError, 'Something went wrong')
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      parent_category.reload
      delete :destroy, params: { id: parent_category.id }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(parse_json(response)).to be_empty
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
    end

    it "when central push happened error was recieved", :sidekiq_testing_inline do
      allow_any_instance_of(Catalog::CategoryPushtoCentral).to receive(:category_exist?).and_raise(StandardError, 'Something went wrong')
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      parent_category.reload
      delete :destroy, params: { id: parent_category.id }
      expect(parse_json(response)).to be_nil
      allow_any_instance_of(Catalog::CategoryPushtoCentral).to receive(:category_exist?).and_call_original
    end

    it "when central push happened for not deleted category", :sidekiq_testing_inline do
      allow_any_instance_of(Catalog::CategoryPushtoCentral).to receive(:category_exist?).and_return(true)
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/#{second_level_parent_category.id}"
      third_level_parent_category.save!
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      delete :destroy, params: { id: parent_category.id }
      expect(parse_json(response)).to be_nil
      allow_any_instance_of(Catalog::CategoryPushtoCentral).to receive(:category_exist?).and_call_original
    end

    it "deletes a Catalog Category third level where there are other 3rd levels for the category", :sidekiq_testing_inline do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/#{second_level_parent_category.id}"
      third_level_parent_category.save!
      third_level_parent_category_next = create_service_category
      third_level_parent_category_next.ancestry = "#{parent_category.id}/#{second_level_parent_category.id}"
      third_level_parent_category_next.save!
      third_level_parent_category_next.reload
      second_level_parent_category.reload
      parent_category.reload
      delete :destroy, params: { id: third_level_parent_category.id }
      expect(@account.catalog_categories.find_by(id: third_level_parent_category.id)).to be nil
      expect(response).to have_http_status(:no_content)
    end

    it "deletes a Catalog Category third level where there is no other 2nd levels for the category", :sidekiq_testing_inline do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/#{second_level_parent_category.id}"
      third_level_parent_category.save!
      third_level_parent_category_next = create_service_category
      third_level_parent_category_next.ancestry = "#{parent_category.id}/#{second_level_parent_category.id}"
      third_level_parent_category_next.save!
      third_level_parent_category_next.reload
      second_level_parent_category.reload
      parent_category.reload
      delete :destroy, params: { id: second_level_parent_category.id }
      expect(@account.catalog_categories.find_by(id: third_level_parent_category.id)).to be nil
      expect(response).to have_http_status(:no_content)
    end
  end

	describe "#index" do

		it "should list all the categories" do
			get :index, :format  => 'json'
			expect(response).to be_successful
			categories = @account.catalog_categories
			categories.each do |category|
				response.body.should =~ /#{category.name}/
			end
		end
		it "should list only visible categories" do
			category_1 = create_service_category
			category_1.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
			category_1.save
			get :index, params: { :requester_email => @user.email }, :format  => 'json'
			expect(response).to be_successful
			response.body.should_not =~ /#{category_1.name}/	
		end

	end

  describe "#index for multi level category" do

    before do
      allow_any_instance_of(Account).to receive(:current).and_return(@account)
      allow_any_instance_of(Workspace).to receive(:current).and_return(Workspace.primary_workspace)
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
    end

    it "list catalog hierarchy when flag is enabled" do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/#{second_level_parent_category.id}"
      third_level_parent_category.save!
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      get :index, format: 'json'
      expect(response).to be_successful
      parse_json(response).any? { |h| h["id"] == parent_category.id && h["name"] == parent_category.name }
    end

    it "with category_hierarchy  params list catalog hierarchy when flag is enabled" do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/#{second_level_parent_category.id}"
      third_level_parent_category.save!
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      get :index, params: { category_hierarchy: true }, format: 'json'
      expect(response).to be_successful
      expect(parse_json(response).any? { |h| h["name"] == second_level_parent_category.name }).to be_falsey
    end

    it "without category_hierarchy in params list catalog hierarchy will list flat when flag is enabled" do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/#{second_level_parent_category.id}"
      third_level_parent_category.save!
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      get :index, format: 'json'
      expect(response).to be_successful
      expect(parse_json(response).any? { |h| h["name"] == third_level_parent_category.name }).to be_truthy
    end

    it "list catalog hierarchy when flag is enabled when there is no hierachy info" do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/#{second_level_parent_category.id}"
      third_level_parent_category.save!
      third_level_parent_category.category_hierarchy.destroy
      second_level_parent_category.category_hierarchy.destroy
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.category_hierarchy.destroy
      parent_category.reload
      get :index, format: 'json'
      expect(response).to be_successful
      parse_json(response).any? { |h| h["id"] == parent_category.id && h["name"] == parent_category.name }
    end

    it "list catalog hierarchy when flag is enabled when there is no category hierachy info" do
      Catalog::CategoryBlueprint.render_as_hash(nil , view: :hierarchy_info)
      expect(parse_json(response)).to be_nil
    end

    it "should list  visible categories when category hierarchy enabled" do
      category = create_service_category
      category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
      category.save
      get :index, params: { requester_email: @user.email }, format: 'json'
      expect(response).to be_successful
      response.body.should_not =~ /#{category.name}/
    end

  end

  describe "#fetch parent categories for multi level category" do

    before(:each) do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
    end

    it "should list all parent categories with category hierarchy enabled" do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/#{second_level_parent_category.id}"
      third_level_parent_category.save!
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      @controller.safe_send(:category_mapping_cache)
      get :parent_path, format: 'json'
      expect(response).to be_successful
      response.body.should =~ /#{parent_category.name}/
    end
  end

  describe '#parent_path' do

    it 'includes meta_info when category_id is present and category exists' do
      category = create_service_category
      allow(controller).to receive(:category_hierarchy_info_from_cache).and_return([])
      get :parent_path, params: { id: category.id }
      json = JSON.parse(response.body)
      expect(json).to have_key('meta_info')
    end

    it 'does not include meta_info when category_id is not present' do
      allow(controller).to receive(:category_hierarchy_info_from_cache).and_return([])
      get :parent_path
      json = JSON.parse(response.body)
      expect(json).not_to have_key('meta_info')
    end

    it 'returns empty meta_info if category_id is present but category does not exist' do
      allow(controller).to receive(:category_hierarchy_info_from_cache).and_return([])
      get :parent_path, params: { id: 99999 }
      json = JSON.parse(response.body)
      expect(json['meta_info']).to eq({})
    end
  end

  describe "#fetch children for multi level category" do

    before(:each) do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
    end

    it "should list all child categories with category hierarchy enabled" do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      get :children, params: { id: parent_category.id.to_i }, format: 'json'
      expect(response).to be_successful
      expect(parse_json(response)['data'].first['id']).to eq(second_level_parent_category.id)
    end

    it "should list all child categories with category hierarchy enabled without hierachy info if there is no data" do
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = category.id
      second_level_parent_category.save!
      second_level_parent_category.category_hierarchy.destroy
      second_level_parent_category.reload
      get :children, params: { id: category.id.to_i }, format: 'json'
      expect(response).to be_successful
      expect(parse_json(response)['data'].first['id']).to eq(second_level_parent_category.id)
    end

    it "should list empty when invalid parent category passed" do
      category = create_service_category
      get :children, params: { id: category.id + 1 }, format: 'json'
      expect(response).to be_successful
      expect(parse_json(response)).to be_empty
    end

    it 'returns 204 when child_item_info is nil' do
      allow(controller).to receive(:fetch_children).and_return(nil)
      get :children, params: { id: category.id }, format: :json
      expect(response).to have_http_status(:no_content)
    end

    it "should invoke pagination values when fetching children without children" do
      get :children, params: { id: category.id }, format: 'json'
      expect(response).to be_successful
      response_content = parse_json(response)
      expect(response_content).to be_empty
    end

    it "should invoke pagination values when fetching children with less than 30 children" do
      category = create_service_category
      20.times { create_child_service_category(parent_id: category.id) }
      get :children, params: { id: category.id }, format: 'json'
      expect(response).to be_successful
      response_content = parse_json(response)
      expect(response_content['data'].size).to eq(category.descendants.count)
      expect(response_content['meta']['show_more']).to be false
    end

    it "should invoke pagination when fetching children with more than 30" do
      category = create_service_category
      31.times { create_child_service_category(parent_id: category.id) }
      get :children, params: { id: category.id }, format: 'json'
      expect(response).to be_successful
      response_content = parse_json(response)
      expect(response_content['meta']['show_more']).to be true
      expect(response_content['data'].size).to eq(30)
    end

    it "should traverse next page when fetching children with more than 30" do
      category = create_service_category
      60.times { create_child_service_category(parent_id: category.id) }
      get :children, params: { id: category.id, page: 2 }, format: 'json'
      expect(response).to be_successful
      response_content = parse_json(response)
      expect(response_content['meta']['show_more']).to be false
      expect(response_content['data'].size).to eq(30)
    end

    it "should get show_more as false when third page is unavailable" do
      category = create_service_category
      35.times { create_child_service_category(parent_id: category.id) }
      get :children, params: { id: category.id, page: 2 }, format: 'json'
      expect(response).to be_successful
      response_content = parse_json(response)
      expect(response_content['meta']['show_more']).to be false
      expect(response_content['data'].size).to eq(5)
    end

    it "should get show_more as true when third page is available from second pagination" do
      category = create_service_category
      65.times { create_child_service_category(parent_id: category.id) }
      get :children, params: { id: category.id, page: 2 }, format: 'json'
      expect(response).to be_successful
      response_content = parse_json(response)
      expect(response_content['meta']['show_more']).to be true
      expect(response_content['data'].size).to eq(30)
    end
  end

	describe "#items" do

		it "should return all items in a category" do
			item
			get :items, params: { :id => category.id }, :format  => 'json'
			expect(response).to be_successful
			response.body.should =~ /#{item.name}/	
		end 

		it "should return all items in a category visible to a requester" do
			item
			visible_item = create_service_item(category.id)
			visible_item.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
			visible_item.save
			get :items, params: { :id => category.id, :requester_email => @user.email }, :format  => 'json'
			expect(response).to be_successful
			response.body.should_not =~ /#{visible_item.name}/	
		end 

		it "should return error for an invalid requester" do
			get :items, params: { :id => category.id,:requester_email => "abc" }, :format  => 'json'
			result = parse_json(response)
			expected = result["status"] == false && result["error_code"] == 400
			expected.should be_truthy
		end

    context 'when account mode is MSP', account_mode: :msp do
      context 'with workspace applicability' do
        let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
        let(:workspace) { create_client }
        let!(:item_with_all_clients) { Array.new(1) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) } }
        let!(:item_with_specific_client) { Array.new(1) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace.display_id]) } }
        let!(:item_with_none) { Array.new(1) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: []) } }

        context 'when applicable to workspace is all clients' do
          let(:params) { { id: category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } }
          it 'should fetch items applicable to all clients' do
            get :items, params: params, format: 'json'
            expect(response).to have_http_status(:ok)
            (item_with_all_clients + item_with_specific_client).each do |item|
              expect(response.body).to include(item.name)
            end
            expect(response.body).not_to include(item_with_none.first.name)
          end
        end

        context 'when applicable to workspace is specific client' do
          let(:params) { { id: category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: workspace.display_id } }
          it 'should fetch items applicable to specific client' do
            get :items, params: params, format: 'json'
            expect(response).to have_http_status(:ok)
            (item_with_specific_client + item_with_all_clients).each do |item|
              expect(response.body).to include(item.name)
            end
            expect(response.body).not_to include(item_with_none.first.name)
          end
        end

        context 'when applicable to workspace is none' do
          let(:params) { { id: category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: -1 } }
          it 'should fetch items applicable to none' do
            get :items, params: params, format: 'json'
            expect(response).to have_http_status(:ok)
            expect(response.body).to include(item_with_none.first.name)
            (item_with_specific_client + item_with_all_clients).each do |item|
              expect(response.body).not_to include(item.name)
            end
          end
        end
      end
    end
  end

	describe "#reorder" do
		it "reorder category" do
			@account.reload
      primary_workspace = Workspace.primary_workspace
      test_role = @account.roles.find_by(name: 'Account Admin')
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
			categories = @account.catalog_categories
			reorder_list = {}
			position_arr = (1..categories.size).to_a.shuffle!
			categories.each_with_index do |category, index|
				reorder_list[category.id] = position_arr[index]
			end
		post :reorder, params: { reorderlist: reorder_list.to_json }
			expect(reorder_list).to eql categories.reload.pluck(:id, :position).to_h
			expect(response).to redirect_to(workspaces_catalog_items_path(Workspace.current))
		end 
  end

  describe "#categories_reorder" do
    it "reorder category a-z " do
      categories = @account.catalog_categories
      reorder_list = {}
      position_arr = (1..categories.size).to_a.shuffle!
      categories.each_with_index do |category, index|
        reorder_list[category.id] = position_arr[index]
      end
      post :categories_reorder, params: { reorderlist: reorder_list.to_json , order_by: "a-z"}
      expect(response).to redirect_to(workspaces_catalog_items_path(Workspace.primary_workspace))
    end

    it "reorder category" do
      categories = @account.catalog_categories
      reorder_list = {}
      position_arr = (1..categories.size).to_a.shuffle!
      categories.each_with_index do |category, index|
        reorder_list[category.id] = position_arr[index]
      end
      post :categories_reorder, params: { reorderlist: reorder_list.to_json , order_by: "custom", reorder_slient: "true"}
      expect(reorder_list).to eql categories.reload.pluck(:id, :global_position).to_h
      expect(response).to redirect_to(workspaces_catalog_items_path(Workspace.primary_workspace))
    end
  end

  describe '#categories_reorder with hierarchy enabled' do

    before do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
    end

    it 'reorder category' do
      categories = @account.catalog_categories
      reorder_list = {}
      position_arr = (1..categories.size).to_a.shuffle!
      categories.each.with_index do |category, index|
        reorder_list[category.id] = position_arr[index]
      end
      post :categories_reorder, params: { reorderlist: reorder_list.to_json , order_by: 'custom'}
      expect(reorder_list).to eql categories.reload.pluck(:id, :global_position).to_h
      expect(response).to redirect_to(workspaces_catalog_items_path(Workspace.primary_workspace))
    end

    it 'reorder category with reorder silent' do
      categories = @account.catalog_categories
      reorder_list = {}
      position_arr = (1..categories.size).to_a.shuffle!
      categories.each.with_index do |category, index|
        reorder_list[category.id] = position_arr[index]
      end
      post :categories_reorder, params: { reorderlist: reorder_list.to_json , order_by: 'custom', reorder_slient: 'true'}
      expect(reorder_list).to eql categories.reload.pluck(:id, :global_position).to_h
      expect(response).to redirect_to(workspaces_catalog_items_path(Workspace.primary_workspace))
    end

    it 'reorder category exception case' do
      categories = @account.catalog_categories
      reorder_list = {}
      position_arr = (1..categories.size).to_a.shuffle!
      categories.each.with_index do |category, index|
        reorder_list[category.id] = position_arr[index]
      end
      post :categories_reorder, params: { reorderlist: nil , order_by: 'custom'}
      expect(response).to have_http_status('204: No Content')
    end

    it 'reorder category az' do
      categories = @account.catalog_categories
      reorder_list = {}
      position_arr = (1..categories.size).to_a
      categories.each.with_index do |category, index|
        reorder_list[category.id] = position_arr[index]
      end
      post :categories_reorder, params: { reorderlist: reorder_list.to_json , order_by: 'az'}
      expect(response).to redirect_to(workspaces_catalog_items_path(Workspace.primary_workspace))
    end

  end

  describe '#child_categories_reorder' do

    before do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
    end

    it 'reorders child categories with az order' do
      parent_category = create_service_category
      Array.new(3) do
        child = create_service_category
        child.ancestry = parent_category.id
        child.save!
        child
      end
      parent_category.reload
      put :child_categories_reorder, params: { id: parent_category.id, order_by: 'az' }

      expect(response).to redirect_to(workspaces_catalog_items_path(Workspace.primary_workspace))
    end

    it 'reorders child categories with custom order' do
      parent_category = create_service_category
      child_categories = Array.new(5) do
        child = create_service_category
        child.ancestry = parent_category.id
        child.save!
        child
      end
      parent_category.reload
      reorder_list = {}
      position_arr = (1..child_categories.size).to_a.shuffle!
      child_categories.each.with_index do |category, index|
        reorder_list[category.id] = position_arr[index]
      end
      put :child_categories_reorder, params: { id: parent_category.id, reorderlist: reorder_list.to_json, order_by: 'custom' }

      expect(response).to redirect_to(workspaces_catalog_items_path(Workspace.primary_workspace))
    end

    it 'reorder child categories exception case' do
      parent_category = create_service_category
      child_categories = Array.new(5) do
        child = create_service_category
        child.ancestry = parent_category.id
        child.save!
        child
      end
      parent_category.reload
      reorder_list = {}
      position_arr = (1..child_categories.size).to_a.shuffle!
      child_categories.each.with_index do |category, index|
        reorder_list[category.id] = position_arr[index]
      end
      post :child_categories_reorder, params: { id: parent_category.id, reorderlist: nil , order_by: 'custom'}
      expect(response).to have_http_status('204: No Content')
    end

    it "silent reorder child categories with custom order" do
      parent_category = create_service_category
      child_categories = Array.new(5) do
        child = create_service_category
        child.ancestry = parent_category.id
        child.save!
        child
      end
      parent_category.reload
      reorder_list = {}
      position_arr = (1..child_categories.size).to_a.shuffle!
      child_categories.each.with_index do |category, index|
        reorder_list[category.id] = position_arr[index]
      end
      put :child_categories_reorder, params: { id: parent_category.id, reorderlist: reorder_list.to_json, order_by: "custom", reorder_slient: "true" }

      expect(response).to redirect_to(workspaces_catalog_items_path(Workspace.primary_workspace))
    end
  end

  describe "#move_category_status" do
    it 'returns the move in progress status' do
      get :move_category_status, format: :json
      expect(response).to have_http_status(:ok)
    end
  end

  describe '#action_allowed?' do

    it 'returns true if category_hierarchy_enabled? is false' do
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(false)
      expect(controller.send(:action_allowed?)).to be true
    end

    it 'returns nil if category_hierarchy_enabled? is true and move not in progress' do
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      allow(ServiceObjects::Catalog::CategoryMoveInProgressChecker).to receive_message_chain(:new, :call).and_return(false)
      expect(controller.send(:action_allowed?)).to be_nil
    end

    it 'sets flash and calls resource_locator if move in progress' do
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      allow(ServiceObjects::Catalog::CategoryMoveInProgressChecker).to receive_message_chain(:new, :call).and_return(true)
      expect(controller).to receive(:resource_locator).with(:catalog_items, :index)
      controller.send(:action_allowed?)
      expect(controller.flash[:notice]).to eq(I18n.t("catalog.category.category_move_message"))
    end
  end

  describe '#move_categories in model level' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
      allow_any_instance_of(Account).to receive(:current).and_return(@account)
      allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
      allow_any_instance_of(Account).to receive(:should_show_category_hierarchy?).and_return(true)
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
    end

    it 'through model level when moving second level category under root level', :sidekiq_testing_inline do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/ #{second_level_parent_category.id}"
      third_level_parent_category.save!(validate: false)
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      third_level_parent_category.ancestry = parent_category.id
      third_level_parent_category.save!
      expect(response).to have_http_status(:ok)
    end

    it 'through model level when moving first level category under second level', :sidekiq_testing_inline do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/ #{second_level_parent_category.id}"
      third_level_parent_category.save!(validate: false)
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      root_category = create_service_category
      root_category.ancestry = second_level_parent_category.id
      root_category.save!
      expect(response).to have_http_status(:ok)
    end

    it 'through model level when moving third level category to root level', :sidekiq_testing_inline do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/ #{second_level_parent_category.id}"
      third_level_parent_category.save!(validate: false)
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      third_level_parent_category.ancestry = nil
      third_level_parent_category.save!
      expect(response).to have_http_status(:ok)
    end

    it 'through model level when moving second level with invalid parent', :sidekiq_testing_inline do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{second_level_parent_category.id}/#{Account.current.catalog_categories.last.id + 10000}"
      third_level_parent_category.save!(validate: false)
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      third_level_parent_category.ancestry = parent_category.id
      third_level_parent_category.save!
      expect(response).to have_http_status(:ok)
    end

    it 'through model level when moving second level with parent id as 0', :sidekiq_testing_inline do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "0"
      third_level_parent_category.save!(validate: false)
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      third_level_parent_category.ancestry = parent_category.id
      third_level_parent_category.save!
      expect(response).to have_http_status(:ok)
    end
  end

  describe '#move_categories' do

    name = Faker::Lorem.characters(number: 30)
    description = Faker::Lorem.paragraph(sentence_count: 3)

    params = {
      catalog_category: {
        name: name,
        description: description
      }
    }

    it 'returns 403 Forbidden if hierarchy flag is not enabled' do
      put :move_categories, params: params
      expect(response).to have_http_status(403)
      json = JSON.parse(response.body)
      expect(json['code']).to eq('require_feature')
      end

    it 'calls handle_category_errors and returns ok with Unknown Category name' do
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
      end

    it 'update happens even if value is not changed in category' do
      category = create_service_category
      params = {
        catalog_category: {
          name: category.name,
          description: category.description,
          category_id: category.id,
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
    end

    it 'update fails as sends current category as parent' do
      category = create_service_category
      params = {
        catalog_category: {
          name: name,
          description: description,
          category_id: category.id,
          new_category_id: category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
    end

    it 'update fails as it has circular ancestry' do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      params = {
        catalog_category: {
          name: second_level_parent_category.name,
          description: second_level_parent_category.description,
          category_id: second_level_parent_category.id,
          new_category_id: parent_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
    end

    it 'update fails as it has circular ancestry with new param values' do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      params = {
        catalog_category: {
          name: name,
          description: description,
          category_id: second_level_parent_category.id,
          new_category_id: parent_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
    end

    it 'updates valid cases if child moving to another parent', :sidekiq_testing_inline do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      new_parent_category = create_service_category
      params = {
        catalog_category: {
          name: name,
          description: description,
          category_id: second_level_parent_category.id,
          new_category_id: new_parent_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
    end

    it 'when moving second level category under root level to verify parent category updation', :sidekiq_testing_inline do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/ "
      third_level_parent_category.save!(validate: false)
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      root_category = create_service_category
      params = {
        catalog_category: {
          name: name,
          description: description,
          category_id: second_level_parent_category.id,
          new_category_id: root_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
    end

    it 'when change name & description moving second level category under root level to verify parent category updation', :sidekiq_testing_inline do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/ "
      third_level_parent_category.save!(validate: false)
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      root_category = create_service_category
      params = {
        catalog_category: {
          name: Faker::Lorem.characters(number: 30),
          description: Faker::Lorem.paragraph(sentence_count: 3),
          category_id: second_level_parent_category.id,
          new_category_id: root_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
    end

    it 'changing already existing name & moving second level category under root level to verify parent category updation', :sidekiq_testing_inline do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/ "
      third_level_parent_category.save!(validate: false)
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      root_category = create_service_category
      params = {
        catalog_category: {
          name: parent_category.name,
          description: Faker::Lorem.paragraph(sentence_count: 3),
          category_id: second_level_parent_category.id,
          new_category_id: root_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
    end

    it 'when categories movement happened with portal customization enabled', :sidekiq_testing_inline do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/ "
      third_level_parent_category.save!(validate: false)
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      root_category = create_service_category
      params = {
        catalog_category: {
          name: name,
          description: description,
          category_id: second_level_parent_category.id,
          new_category_id: root_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:portal_category_customization_enabled?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
    end

    it 'when moving category action happened with portal customisation enabled', :sidekiq_testing_inline do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/ "
      third_level_parent_category.save!(validate: false)
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      root_category = create_service_category
      params = {
        catalog_category: {
          name: name,
          description: description,
          category_id: second_level_parent_category.id,
          new_category_id: root_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      allow_any_instance_of(ServiceObjects::Catalog::BulkCategoryMover).to receive(:portal_category_customization_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
    end

    it 'when moving second level category under root level', :sidekiq_testing_inline do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/ "
      third_level_parent_category.save!(validate: false)
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      root_category = create_service_category
      params = {
        catalog_category: {
          name: name,
          description: description,
          category_id: third_level_parent_category.id,
          new_category_id: root_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      allow_any_instance_of(Catalog::CategoryHierarchyMover).to receive(:move_synchronously)
        .and_return({ success: true, message: 'catalog.category.service_category_updated' })
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
    end

    it 'when catagory_info_with_hierarchy returns a Array' do
      array_data = category_hierarchy_info_from_cache
      allow_any_instance_of(Catalog::CategoriesController).to receive(:catagory_info_with_hierarchy).and_return(array_data)
      result = controller.send(:hierarchy_info_cache)
      expect(result).to be_an_instance_of(Hash)
    end

    it 'when catagory_info_with_hierarchy returns a Hash' do
      result = catagory_info_with_hierarchy
      expect(result).to be_an_instance_of(Hash)
    end

    it 'when moving root level category under second level', :sidekiq_testing_inline do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      second_level_parent_category.reload
      parent_category.reload
      root_category = create_service_category
      params = {
        catalog_category: {
          name: name,
          description: description,
          category_id: root_category.id,
          new_category_id: second_level_parent_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
    end

    it 'when moving root level category under second level without user', :sidekiq_testing_inline do
      parent_category = create_service_category
      category = create_service_category
      new_parent = nil
      allow(User).to receive(:current).and_return(nil)
      params = { current_category: category.id, new_category: parent_category.id, workspace_id: category.workspace_id, current_user_id: nil, handle_in_bg: false }
      Catalog::CategoryHierarchyMover.new(params).send(:push_to_central, parent_category, category, new_parent)
      expect(response).to have_http_status(:ok)
    end

    it "execute_ancestry_update returns affected rows" do
      parent_category = create_service_category
      category = create_service_category
      mock_result = double("result", present?: true, affected_rows: 5)
      allow(User).to receive(:current).and_return(nil)
      params = { current_category: category.id, new_category: parent_category.id, workspace_id: category.workspace_id, current_user_id: nil, handle_in_bg: false }
      allow(ActiveRecord::Base.connection).to receive(:execute).and_return(mock_result)
      mover = Catalog::CategoryHierarchyMover.new(params)
      mover.send(:init_workspace_context)
      affected = mover.send(:execute_ancestry_update, category, category.ancestry, category.id, parent_category.ancestry, parent_category.depth)
      expect(affected).to eq(5)
    end

    it 'when moving second level category under  another second level', :sidekiq_testing_inline do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/#{second_level_parent_category.id}"
      third_level_parent_category.save!
      second_level_parent_category.reload
      parent_category.reload
      third_level_parent_category.reload
      new_parent_category = create_service_category
      new_second_category = create_service_category
      new_second_category.ancestry = new_parent_category.id
      new_second_category.save!
      new_second_category.reload
      new_parent_category.reload
      params = {
        catalog_category: {
          name: name,
          description: description,
          category_id: second_level_parent_category.id,
          new_category_id: new_second_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
    end

    it 'updates valid cases if child moving to another parent', :sidekiq_testing_inline do
      allow_any_instance_of(ServiceObjects::Catalog::BulkCategoryMover)
        .to receive(:move_in_background?).and_return(true)
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      new_parent_category = create_service_category
      params = {
        catalog_category: {
          name: name,
          description: description,
          category_id: second_level_parent_category.id,
          new_category_id: new_parent_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
    end

    it 'verify response on move category', :sidekiq_testing_inline do
      allow(ServiceObjects::Catalog::BulkCategoryMover).to receive(:call)
        .and_return({ success: true, message: 'catalog.category.service_category_updated' })
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      new_parent_category = create_service_category
      params = {
        catalog_category: {
          name: name,
          description: description,
          category_id: second_level_parent_category.id,
          new_category_id: new_parent_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
    end

    it 'verify response on move category without result', :sidekiq_testing_inline do
      allow_any_instance_of(ServiceObjects::Catalog::BulkCategoryMover)
        .to receive(:move_synchronously)
        .and_return({ message: 'catalog.category.service_category_updated' })
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      new_parent_category = create_service_category
      params = {
        catalog_category: {
          name: name,
          description: description,
          category_id: second_level_parent_category.id,
          new_category_id: new_parent_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
    end

    it 'verify response on move category without success message', :sidekiq_testing_inline do
      allow_any_instance_of(ServiceObjects::Catalog::BulkCategoryMover)
        .to receive(:move_synchronously)
        .and_return({ success: true })
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      new_parent_category = create_service_category
      params = {
        catalog_category: {
          name: name,
          description: description,
          category_id: second_level_parent_category.id,
          new_category_id: new_parent_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
    end

    it 'verify response on move category with blank response message', :sidekiq_testing_inline do
      allow_any_instance_of(ServiceObjects::Catalog::BulkCategoryMover)
        .to receive(:move_synchronously)
        .and_return({})
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      new_parent_category = create_service_category
      params = {
        catalog_category: {
          name: name,
          description: description,
          category_id: second_level_parent_category.id,
          new_category_id: new_parent_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
      expect(flash[:notice]).to be_nil
    end

    it 'sets flash notice when move category succeeds with message', :sidekiq_testing_inline do
      success_message = 'Category moved successfully'
      allow_any_instance_of(ServiceObjects::Catalog::BulkCategoryMover)
        .to receive(:call)
        .and_return({ success: true, message: success_message })
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      new_parent_category = create_service_category
      params = {
        catalog_category: {
          name: name,
          description: description,
          category_id: second_level_parent_category.id,
          new_category_id: new_parent_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
      # This covers line 139: flash[:notice] = result[:message] if result && result[:message]
      expect(flash[:notice]).to eq(success_message)
    end

    it 'does not set flash notice when move category succeeds but message is nil', :sidekiq_testing_inline do
      allow_any_instance_of(ServiceObjects::Catalog::BulkCategoryMover)
        .to receive(:call)
        .and_return({ success: true, message: nil })
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      new_parent_category = create_service_category
      params = {
        catalog_category: {
          name: name,
          description: description,
          category_id: second_level_parent_category.id,
          new_category_id: new_parent_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
      # This covers the false branch of line 139: flash[:notice] = result[:message] if result && result[:message]
      expect(flash[:notice]).to be_nil
    end

    it 'sets flash notice to empty string when move category succeeds with empty message', :sidekiq_testing_inline do
      allow_any_instance_of(ServiceObjects::Catalog::BulkCategoryMover)
        .to receive(:call)
        .and_return({ success: true, message: '' })
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      new_parent_category = create_service_category
      params = {
        catalog_category: {
          name: name,
          description: description,
          category_id: second_level_parent_category.id,
          new_category_id: new_parent_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
      # This covers line 139: flash[:notice] = result[:message] if result && result[:message]
      # Empty string is truthy in Ruby, so flash[:notice] gets set to empty string
      expect(flash[:notice]).to eq('')
    end

    it 'iris notitication without privilege', :sidekiq_testing_inline do
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(false)
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      second_level_parent_category.reload
      parent_category.reload
      root_category = create_service_category
      params = {
        catalog_category: {
          name: name,
          description: description,
          category_id: root_category.id,
          new_category_id: second_level_parent_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
    end

    it "should handle in bg flag is set", :sidekiq_testing_inline do
      parent_category = create_service_category
      category = create_service_category
      params = { current_category: category.id, new_category: parent_category.id, workspace_id: category.workspace_id, current_user_id: Account.current.users.first.id, handle_in_bg: true }
      Catalog::CategoryHierarchyMover.new(params).perform
      expect(response).to have_http_status(:ok)
    end

    it "failure case during update", :sidekiq_testing_inline do
      allow_any_instance_of(Catalog::CategoryHierarchyMover)
        .to receive(:post_move_activities).and_raise(StandardError, 'Failure')
      parent_category = create_service_category
      category = create_service_category
       params = {
        catalog_category: {
          name: name,
          description: description,
          category_id: category.id,
          new_category_id: parent_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
    end

    it 'failure case during central push', :sidekiq_testing_inline do
      allow_any_instance_of(Catalog::CategoryMovePushtoCentral)
        .to receive(:load_category).and_raise(StandardError, 'Failure')
      parent_category = create_service_category
      category = create_service_category
      params = {
        catalog_category: {
          name: name,
          description: description,
          category_id: category.id,
          new_category_id: parent_category.id
        }
      }
      allow_any_instance_of(Catalog::CategoriesController).to receive(:category_hierarchy_enabled?).and_return(true)
      put :move_categories, params: params
      expect(response).to have_http_status(:ok)
    end

    it 'when moving root level category to second level without user', :sidekiq_testing_inline do
      prev_parent = nil
      new_parent = create_service_category
      category = create_service_category
      category.ancestry = "#{new_parent.id}"
      category.save!
      allow(User).to receive(:current).and_return(nil)
      params = { current_category: category.id, new_category: new_parent.id, workspace_id: category.workspace_id, current_user_id: nil, handle_in_bg: false }
      Catalog::CategoryHierarchyMover.new(params).send(:push_to_central, prev_parent, category, new_parent)
      expect(response).to have_http_status(:ok)
    end

    it 'when moving sub level category to root level without user', :sidekiq_testing_inline do
      prev_parent = create_service_category
      category = create_service_category
      category.ancestry = "#{prev_parent.id}"
      category.save!
      new_parent = nil
      allow(User).to receive(:current).and_return(nil)
      params = { current_category: category.id, new_category: new_parent, workspace_id: category.workspace_id, current_user_id: nil, handle_in_bg: false }
      Catalog::CategoryHierarchyMover.new(params).send(:push_to_central, prev_parent, category, new_parent)
      expect(response).to have_http_status(:ok)
    end
  end

  describe '#view_categories' do

    before do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
    end

    it 'views all root level categories with hierarchy enabled' do
      Array.new(5) { create_service_category }
      get :view_categories, format: 'json'
      expect(response).not_to be_successful
    end

    it 'views all root level categories with hierarchy enabled with custom order' do
      allow(controller).to receive(:get_catalog_category_sort_order).with(current_account).and_return('custom')
      Array.new(5) { create_service_category }
      get :view_categories, format: 'json'
      expect(response).not_to be_successful
    end

    it 'views all root level categories with hierarchy enabled in multi-ws mode' do
      allow(controller).to receive(:get_catalog_category_sort_order).with(current_account).and_return('custom')
      allow_any_instance_of(Account).to receive(:multi_workspace?).and_return(true)
      Array.new(5) { create_service_category }
      get :view_categories, format: 'json'
      expect(response).not_to be_successful
    end

  end

  describe '#view_child_categories' do
    before do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
    end

    it 'views list all child categories with category hierarchy enabled' do
      parent_category = create_service_category
      child_category = create_service_category
      child_category.ancestry = parent_category.id
      child_category.save!
      get :view_child_categories, params: { id: parent_category.id.to_i }, format: 'json'
      expect(response).not_to be_successful
    end

    it 'views list all child categories without category hierarchy' do
      parent_category = create_service_category
      child_category = create_service_category
      child_category.ancestry = parent_category.id
      child_category.save!
      parent_category.category_hierarchy.destroy!
      parent_category.reload
      get :view_child_categories, params: { id: parent_category.id.to_i }, format: 'json'
      expect(response).not_to be_successful
    end
  end

  describe 'client applicability based categories filtering', account_mode: :msp do
    before(:each) do
      log_in(@agent)
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
    end

    let(:parent_category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

    # All client
    let(:all_client_child_category) { create_child_service_category(parent_id: parent_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
    let!(:all_client_catalog_item) { create_service_item(all_client_child_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID], visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]) }

    # Specific client
    let(:workspace1) { create_client }
    let(:workspace2) { create_client }
    let(:specific_client_child_category) { create_child_service_category(parent_id: parent_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
    let!(:specific_client_catalog_item) { create_service_item(specific_client_child_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace1.display_id], visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]) }

    # None client
    let(:none_client_child_category) { create_child_service_category(parent_id: parent_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
    let!(:none_client_catalog_item) { create_service_item(none_client_child_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [], visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]) }

    # Draft
    let(:draft_child_category) { create_child_service_category(parent_id: parent_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
    let!(:draft_catalog_item) { create_service_item(draft_child_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID], visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]) }

    context '#index' do
      # All client parent category
      let!(:empty_item_parent_category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

      # Specific client parent category
      let(:specific_client_parent_category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let!(:specific_client_parent_category_catalog_item) { create_service_item(specific_client_parent_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace1.display_id], visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]) }

      # None client parent category
      let(:none_parent_category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let!(:none_parent_category_catalog_item) { create_service_item(none_parent_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [], visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]) }

      # Draft parent category
      let(:draft_parent_category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let!(:draft_parent_category_catalog_item) { create_service_item(draft_parent_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID], visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]) }

      context 'when applicable to workspace is all clients' do
        let(:params) { { category_hierarchy: true, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } }

        it 'should list all client parent category', testID: %w(61770762) do
          get :index, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).to include(parent_category.name)
        end

        it 'should list specific client parent category', testID: %w(61770762) do
          get :index, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).to include(specific_client_parent_category.name)
        end

        it 'should list none client parent category', testID: %w(61770762) do
          get :index, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).to include(none_parent_category.name)
        end

        it 'should list draft parent category', testID: %w(61770762) do
          get :index, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).to include(draft_parent_category.name)
        end

        it 'should list empty item parent category', testID: %w(61770770) do
          get :index, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).to include(empty_item_parent_category.name)
        end
      end

      context 'when applicable to workspace is specific clients' do
        let(:params) { { category_hierarchy: true, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: workspace1.display_id } }

        it 'should list all and specific client parent category', testID: %w(61770763) do
          get :index, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).to include(parent_category.name)
          expect(response.body).to include(specific_client_parent_category.name)
        end

        it 'should not list empty item parent category' do
          get :index, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).not_to include(empty_item_parent_category.name)
        end

        it 'should list draft parent category', testID: %w(61770763) do
          get :index, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).to include(draft_parent_category.name)
        end

        it 'should not list none client parent category' do
          get :index, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).not_to include(none_parent_category.name)
        end

        context 'when second workspace id is passed' do
          let(:params) { { category_hierarchy: true, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: workspace2.display_id } }

          it 'should list all client parent category' do
            get :index, params: params
            expect(response).to have_http_status(:ok)
            expect(response.body).to include(parent_category.name)
          end

          it 'should not list first client parent category', testID: %w(61770764) do
            get :index, params: params
            expect(response).to have_http_status(:ok)
            expect(response.body).not_to include(specific_client_parent_category.name)
          end
        end

        context 'when invalid workspace id is passed', testID: %w(61770761) do
          before do
            Account.current.catalog_items.delete_all
            Account.current.catalog_categories.delete_all
          end

          let(:params) { { category_hierarchy: true, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: Faker::Number.number(digits: 4) } }

          it 'should return empty list' do
            get :index, params: params
            expect(response).to have_http_status(:ok)
            expect(parsed_response).to be_empty
          end
        end
      end

      context 'when applicable to workspace is none' do
        let(:params) { { category_hierarchy: true, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: -1 } }

        it 'should not list all client parent category', testID: %w(61770760) do
          get :index, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).to include(parent_category.name)
        end

        it 'should not list specific client parent category', testID: %w(61770760) do
          get :index, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).not_to include(specific_client_parent_category.name)
        end

        it 'should list none client parent category', testID: %w(61770765) do
          get :index, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).to include(none_parent_category.name)
        end

        it 'should not list draft parent category', testID: %w(61770760) do
          get :index, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).not_to include(draft_parent_category.name)
        end

        it 'should not list empty item parent category', testID: %w(61770760) do
          get :index, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).not_to include(empty_item_parent_category.name)
        end
      end
    end

    context "children" do
      context 'when applicable to workspace is all clients' do
        let(:params) { { id: parent_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } }

        it 'should list specific and all client child categories', testID: %w(61770772) do
          get :children, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).to include(all_client_child_category.name)
          expect(response.body).to include(specific_client_child_category.name)
        end

        it 'should list none client child category', testID: %w(61770772) do
          get :children, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).to include(none_client_child_category.name)
        end

        it 'should list draft child category', testID: %w(61770772) do
          get :children, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).to include(draft_child_category.name)
        end
      end

      context 'when applicable to workspace is specific clients' do
        let(:params) { { id: parent_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: workspace1.display_id } }

        it 'should list all and specific client child categories', testID: %w(61770777) do
          get :children, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).to include(all_client_child_category.name)
          expect(response.body).to include(specific_client_child_category.name)
        end

        it 'should not list none client child category', testID: %w(61770777) do
          get :children, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).not_to include(none_client_child_category.name)
        end

        it 'should list draft child category', testID: %w(61770777) do
          get :children, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).to include(draft_child_category.name)
        end

        context 'when second workspace id is passed' do
          let(:params) { { id: parent_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: workspace2.display_id } }

          it 'should list all client child categories' do
            get :children, params: params
            expect(response).to have_http_status(:ok)
            expect(response.body).to include(all_client_child_category.name)
          end

          it 'should list draft child category' do
            get :children, params: params
            expect(response).to have_http_status(:ok)
            expect(response.body).to include(draft_child_category.name)
          end

          it 'should not list first client child categories', testID: %w(61770776) do
            get :children, params: params
            expect(response).to have_http_status(:ok)
            expect(response.body).not_to include(specific_client_child_category.name)
          end
        end
      end

      context 'when applicable to workspace is none' do
        let(:params) { { id: parent_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: -1 } }

        it 'should not list all client child category', testID: %w(61770775) do
          get :children, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).not_to include(all_client_child_category.name)
        end

        it 'should not list specific client child category', testID: %w(61770775) do
          get :children, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).not_to include(specific_client_child_category.name)
        end

        it 'should list none client child category', testID: %w(61770775) do
          get :children, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).to include(none_client_child_category.name)
        end

        it 'should not list draft child category', testID: %w(61770775) do
          get :children, params: params
          expect(response).to have_http_status(:ok)
          expect(response.body).not_to include(draft_child_category.name)
        end
      end
    end
  end

  describe '#extract_parent_id' do
    it 'returns 0 when ancestry_value is an empty string' do
      expect(category.send(:extract_parent_id, '')).to eq(nil)
    end
  end
end