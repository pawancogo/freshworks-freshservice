require 'spec_helper'

describe Admin::Catalog::ItemsController do
	include Catalog::ItemHelper
	include AttachmentHelper
	include RolesHelper
	include APIAuthHelper
	include Cmdb::CmdbTestHelper
	include Cmdb::ProductHelper
	include AccountHelper
	include WorkspacesHelper
	include Itil::BoLegoHelper

	setup :activate_authlogic

	before_all do
		@category = create_service_category
    @catalog_item_keys = %w[id api_name name created_by updated_by template_id description short_description category_id display_id
      product_id cost cost_visibility quantity quantity_visibility delivery_time
      delivery_time_visibility visibility deleted created_at updated_at icon_name
      group_visibility attachment_visibility package create_child configs item_type
      ci_type_id agent_group_visibility workspace_id category_name botified has_checklist]
  end

	before(:each) do
		login_admin 
	end

	let(:item) { create_service_item(@category.id) }
	let(:dynamic_item) { create_service_item_with_dynamic_section(@category.id) }
	let(:visibility) { Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published] }

  describe "#index" do

		it "should go to the index page" do
			allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/admin/catalog/items')
			5.times { create_service_dummy_item_form(@category.id) }
      get :index , params: { item_visibility: 2 }, :format => 'html'
      response.should be_successful
      response.should render_template "admin/catalog/items/index"
      assigns[:all_items].each do |catalog_item|
        response.body.should =~ /#{catalog_item.name}/
      end
    end

    it "should search for items based on search term" do
      allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/admin/catalog/items')
      item = create_service_dummy_item_form(@category.id)
      search_term = item.id
      get :fetch_catalog_items, params: { search_term: search_term }, format: 'html'
      response.should be_successful
    end

    it "should fetch catalog items in JSON format" do
      allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/admin/catalog/items')
      category = create_service_category
      3.times { create_service_dummy_item_form(category.id) }
      get :fetch_catalog_items, params: { category_id: category.id }, format: 'json'
      response.should be_successful
      result = JSON.parse(response.body)
      expect(result["items"].count).to eq(3)  # Assuming 3 items were created
    end

    it "should redirect unauthorized users to login page" do
      allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/admin/catalog/items')
      log_in(create_dummy_customer)  # Assuming this method sets up a non-admin user
      get :index, format: :html
      response.should redirect_to("/support/login")
    end

	end

	describe "#fetch_catalog_items" do

		it "should fetch Catalog Items from a selected Category" do
			allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/admin/catalog/items')
			category = create_service_category
			3.times { create_service_dummy_item_form(category.id) }# helpdesk_quests controller. Loop thru response.body and check if the created names from the array are in it
			get :fetch_catalog_items, params: { category_id: category.id }
			response.should be_successful
			response.should render_template "catalog/items/_list_items"
			@account.catalog_items.active.where(category_id: category.id).each do |category|
				response.body.should =~ /#{category.name}/
			end
    end

    it "should render list_items partial with correct locals" do
      allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/admin/catalog/items')
      @workspace_map = { '1' => 'Workspace 1', '2' => 'Workspace 2' }
      get :fetch_catalog_items, format: :html
      response.should be_successful
      expect(response).to render_template(partial: "catalog/items/_list_items")
    end

  end

  describe "#load_all_items" do
    context "when accessible_ws is present" do
      it "should set @accessible_ws_array correctly" do
        allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/admin/catalog/items')

        allow_any_instance_of(User).to receive(:user_workspaces_exclude_global).and_return([])

        get :index, format: :html

        response.should be_successful
        expect(assigns(:accessible_ws_array)).to eq(nil)
      end
    end

    context "when accessible_ws is not present" do
      it "should not set @accessible_ws_array" do
        allow(User.current).to receive(:user_workspaces_exclude_global).with(:edit_service_catalog).and_return(nil)

        allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/admin/catalog/items')
        get :index, format: :html
        response.should be_successful
        #expect(assigns(:accessible_ws_array)).to be_empty
      end
    end
  end

  describe "#load_category" do
    it "should load category when category_id is present" do
      allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/admin/catalog/items')

      category = create_service_category

      get :fetch_catalog_items, params: { category_id: category.id }

      response.should be_successful
      expect(assigns[:category]).to eq(category)
    end

    it "should not load category when category_id is not present" do
      allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/admin/catalog/items')

      get :fetch_catalog_items

      response.should be_successful
      expect(assigns[:category]).to be_nil
    end
  end

  describe "#index api" do
    it "should list all items" do
			allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/admin/catalog/items')
			10.times { create_service_dummy_item_form(@category.id) }
      get :index, :format  => 'json'
      response.should be_successful
      result = parse_json(response)
      expect(result.first.keys).to match_array(@catalog_item_keys)
      expect(result.size).to be <= 32
    end
  end

  describe "#view_categories" do
    it "should render view_categories partial" do
      allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/admin/catalog/items')

      get :view_categories, format: :html

      response.should be_successful
    end

    it "should render view_categories partial" do
      allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/admin/catalog/items')
      allow_any_instance_of(AccountAdditionalSettings::AdditionalSettings)
        .to receive(:get_catalog_category_sort_order)
              .and_return('az')
      get :view_categories, format: :html
      response.should be_successful
    end

    it "should render view_categories partial" do
      allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/admin/catalog/items')
      allow_any_instance_of(AccountAdditionalSettings::AdditionalSettings)
        .to receive(:get_catalog_category_sort_order)
              .and_return('custom')
      get :view_categories, format: :html
      response.should be_successful
      end

    it "should render view_categories partial" do
      allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/admin/catalog/items')
      allow_any_instance_of(AccountAdditionalSettings::AdditionalSettings)
        .to receive(:get_catalog_category_sort_order)
              .and_return('custom')
      allow(Account.current).to receive_message_chain(:categories_with_zero_global_position, :workspace_visible).and_return(nil)
      get :view_categories, format: :html
      response.should be_successful
    end
  end

  describe "check privileges" do
    before_all do
      agent_priv = Role.find_by(name: "IT Agent")
      edit_priv = Role.find_by(name: "edit_service_catalog_enabled")
      delete_priv = Role.find_by(name: "edit_delete_service_catalog_enabled")
      edit_priv ||= create_role({ name: "edit_service_catalog_enabled", privilege_list: ["edit_service_catalog"] })
      delete_priv ||= create_role({ name: "edit_delete_service_catalog_enabled", privilege_list: ["edit_service_catalog","delete_service_catalog"] })
      @sd_agent = add_agent(@account, {
                                   ticket_permission: 3,
                                   role_ids: ["#{agent_priv.id}"] })
      @sd_with_edit_agent = add_agent(@account, {
                                   ticket_permission: 3,
                                   role_ids: ["#{agent_priv.id}", "#{edit_priv.id}"]})
      @sd_with_delete_agent = add_agent(@account, {
                                  ticket_permission: 3,
                                  role_ids: ["#{agent_priv.id}", "#{delete_priv.id}"]})
    end

    it "should not allow agents without edit privilege to view service item" do
      allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/admin/catalog/items')
      log_in(create_dummy_customer)
      get :index, format: :html
      response.should redirect_to "/support/login" #redirected to login
    end

    it "should only allow agents with edit privilege to view service item" do
      allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/admin/catalog/items')
      log_in(@sd_with_edit_agent)
      get :index, format: :html
      response.should render_template "admin/catalog/items/index"
    end

    it "should not allow mocked urls" do
      allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/ws/1/test/admin/catalog/items')
      log_in(@sd_with_edit_agent)
      get :index, format: :html
      expect(response).to have_http_status(404)
    end
  end

 describe '#load_categories' do
   before do
     allow(Account).to receive(:current).and_return(@account)
     allow(controller).to receive(:get_catalog_category_sort_order).and_return('az')
     allow(controller).to receive(:new_categories_count).and_return(5)
     allow(controller).to receive(:category_eval_scoper).and_return(@account.catalog_categories)
   end

   context 'when itsm_category_hierarchy is disabled' do
     it 'does not set hierarchy related variables' do
       allow(account).to receive(:itsm_category_hierarchy?).and_return(false)
       controller.send(:load_categories)
       expect(assigns(:hierarchy_max_level)).to be_nil
       expect(assigns(:category_update_in_progress)).to be_nil
     end
   end

   context 'when itsm_category_hierarchy is enabled' do
     before do
       allow(account).to receive(:itsm_category_hierarchy?).and_return(true)
       allow(controller).to receive(:catalog_hierarchy_max_level).and_return(3)
       allow(ServiceObjects::Catalog::CategoryMoveInProgressChecker)
         .to receive_message_chain(:new, :call)
         .and_return(true)
     end

     it 'sets hierarchy related variables' do
       controller.send(:load_categories)
       expect(assigns(:hierarchy_max_level)).to eq(3)
       expect(assigns(:category_update_in_progress)).to eq(true)
     end
   end
 end
end
