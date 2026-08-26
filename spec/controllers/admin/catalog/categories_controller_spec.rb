require 'spec_helper'
describe Admin::Catalog::CategoriesController do
  include Catalog::ItemHelper
  include APIAuthHelper

	setup :activate_authlogic

	let(:category) { create_service_category }
	let(:item) { create_service_item(category.id) }

	before(:each) do
		login_admin 
	end

  before_all do
    @user = add_new_user(@account)
    @category_keys = %w[id name description visibility position created_at updated_at group_visibility agent_group_visibility workspace_id api_name created_by global_position updated_by]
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

    it "updates a Catalog Category" do
      name = Faker::Lorem.characters(number: 30)
      post :update, params: { catalog_category: {
                    name: name,
                    description: Faker::Lorem.paragraph(sentence_count: 3)
                  }, id: category.id }
      expect(category.reload.name).to eq(name)
      expect(response).to have_http_status(:ok)
      expect(parse_json(response).keys).to match_array(@category_keys)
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

    context 'when parameters are invalid' do
      it 'responds with unprocessable_entity' do
        post :update, params: { catalog_category: { name: '', description: '' }, id: category.id }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(parse_json(response)['name']).to include("can't be blank")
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

    it "deletes a default Catalog Category" do
      default_category = create_service_category(190)
      delete :destroy
      expect(response).to have_http_status(:bad_request)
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

    it 'does not allow deletion of a parent category if any child category contains items' do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
      allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/admin/catalog/categories')
      item = create_service_item(category.id)
      item.save(validate: false)
      parent_category = create_service_category
      category.ancestry = parent_category.id
      category.save!
      category.reload
      parent_category.reload
      delete :destroy, params: { id: parent_category.id }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(parse_json(response)['errors']).to include(I18n.t('catalog.category.sub_category_cant_deletion_message'))
    end
  end

	describe "#categories_reorder" do

		it "reorder category" do
			categories = @account.catalog_categories
			reorder_list = {}
			position_arr = (1..categories.size).to_a.shuffle!
			categories.each_with_index do |category, index|
				reorder_list[category.id] = position_arr[index]
      end
		  post :categories_reorder, params: { reorderlist: reorder_list.to_json , order_by: "custom"}
			expect(reorder_list).to eql categories.reload.pluck(:id, :global_position).to_h
      expect(response).to redirect_to(workspaces_admin_catalog_items_path(Workspace.primary_workspace))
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
      expect(response).to redirect_to(workspaces_admin_catalog_items_path(Workspace.primary_workspace))
    end

    it "reorder category exception case" do
      categories = @account.catalog_categories
      reorder_list = {}
      position_arr = (1..categories.size).to_a.shuffle!
      categories.each_with_index do |category, index|
        reorder_list[category.id] = position_arr[index]
      end
      post :categories_reorder, params: { reorderlist: nil , order_by: "custom"}
      expect(response).to have_http_status("204: No Content")
      end

    it "reorder category without changing order" do
      categories = @account.catalog_categories
      reorder_list = {}
      categories.each_with_index do |category, index|
        reorder_list[category.id] = 0
      end

      post :categories_reorder, params: { reorderlist: reorder_list.to_json , order_by: "custom"}
      expect(response).to redirect_to(workspaces_admin_catalog_items_path(Workspace.primary_workspace))
    end

    it "reorder category a-z " do
      categories = @account.catalog_categories
      reorder_list = {}
      position_arr = (1..categories.size).to_a
      categories.each_with_index do |category, index|
        reorder_list[category.id] = position_arr[index]
      end
      post :categories_reorder, params: { reorderlist: reorder_list.to_json , order_by: "a-z"}
      expect(response).to redirect_to(workspaces_admin_catalog_items_path(Workspace.primary_workspace))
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
      expect(response).to redirect_to(workspaces_admin_catalog_items_path(Workspace.primary_workspace))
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
      expect(response).to redirect_to(workspaces_admin_catalog_items_path(Workspace.primary_workspace))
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

    it 'reorder category without changing order' do
      categories = @account.catalog_categories
      reorder_list = {}
      categories.each do |category|
        reorder_list[category.id] = 0
      end

      post :categories_reorder, params: { reorderlist: reorder_list.to_json , order_by: 'custom'}
      expect(response).to redirect_to(workspaces_admin_catalog_items_path(Workspace.primary_workspace))
    end

    it 'reorder category a-z' do
      categories = @account.catalog_categories
      reorder_list = {}
      position_arr = (1..categories.size).to_a
      categories.each.with_index do |category, index|
        reorder_list[category.id] = position_arr[index]
      end
      post :categories_reorder, params: { reorderlist: reorder_list.to_json , order_by: 'a-z'}
      expect(response).to redirect_to(workspaces_admin_catalog_items_path(Workspace.primary_workspace))
    end
  end

  describe '#child_categories_reorder' do

    before do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
    end

    it 'reorders child categories with az order' do
      parent_category = create_service_category
      Array.new(5) do
        child = create_service_category
        child.ancestry = parent_category.id
        child.save!
        child
      end
      parent_category.reload
      put :child_categories_reorder, params: { id: parent_category.id, order_by: 'az' }

      expect(response).to redirect_to(workspaces_admin_catalog_items_path(Workspace.primary_workspace))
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

      expect(response).to redirect_to(workspaces_admin_catalog_items_path(Workspace.primary_workspace))
    end

    it 'silent reorder child categories with custom order' do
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
      put :child_categories_reorder, params: { id: parent_category.id, reorderlist: reorder_list.to_json, order_by: 'custom', reorder_slient: 'true' }

      expect(response).to redirect_to(workspaces_admin_catalog_items_path(Workspace.primary_workspace))
    end
  end

  describe '#index' do
    before do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
      allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/admin/catalog/categories')
    end

    it 'renders all parent level categories as JSON' do
      get :index, format: :json
      expect(response).to be_successful
      @account.catalog_categories.each do |category|
        expect(JSON.parse(response.body).map { |c| c['name'] }).to include(category.name)
      end
    end

    it 'renders all root level categories with custom order' do
      allow(controller).to receive(:get_catalog_category_sort_order).with(current_account).and_return('custom')
      Array.new(5) { create_service_category }
      get :index, format: :json
      expect(response).to be_successful
    end

    it 'should not allow mocked urls' do
      allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/test/admin/catalog/items')
      get :index, format: :json
      expect(response).to have_http_status(404)
    end

    it 'should not allow if flag not enabled' do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(false)
      get :index, format: :json
      expect(response).to have_http_status(403)
    end

  end

  describe '#children' do

    before do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
      allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/admin/catalog/categories')
    end

    it 'renders list all child categories with category hierarchy enabled' do
      parent_category = create_service_category
      child_category = create_service_category
      child_category.ancestry = parent_category.id
      child_category.save!
      get :children, params: { id: parent_category.id.to_i }, format: 'json'
      expect(response).to be_successful
    end

    it 'returns empty if parent does not have child' do
      parent_category = create_service_category
      get :children, params: { id: parent_category.id.to_i }, format: 'json'
      expect(response).to be_successful
    end

    it 'returns empty if parent does not exists' do
      get :children, params: { id: 101001010 }, format: 'json'
      expect(response).to be_successful
    end

    it 'return empty array when children is not present' do
      allow(controller).to receive(:fetch_children).and_return([])
      get :children, params: { id: 6 }, format: :json
      expect(response).to be_successful
    end
  end

  describe '#move_category_status' do
    it 'returns JSON with catalog_category_move_in_progress' do
      ws_id = Workspace.primary_workspace.display_id
      get :move_category_status, params: { ws_id: ws_id }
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

    describe '#move_category_status' do
      it 'returns JSON with catalog_category_move_in_progress' do
        ws_id = Workspace.primary_workspace.display_id
        get :move_category_status, params: { ws_id: ws_id }
        expect(response).to have_http_status(:ok)
      end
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
  end
end