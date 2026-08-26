require 'spec_helper'

describe Support::V2::Catalog::ItemsController, type: :controller do
  include Catalog::ItemHelper
  include AttachmentHelper
  include RolesHelper
  include APIAuthHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include AccountHelper
  include WorkspacesHelper
  include Itil::BoLegoHelper
  include Helpdesk::CatalogUtility

  setup :activate_authlogic

  before(:each) do
    @category = create_service_category
    @user = add_new_user(@account)
    allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
    login_admin
    @item_filter = double("item_filter")
    allow(controller).to receive(:instance_variable_get).with(:@item_filter).and_return(@item_filter)
  end

  describe "#categories to be fetched in a-z order" do
    it "returns categories in a-z order" do
      # Perform the request to the 'categories' endpoint
      allow(controller).to receive(:current_account).and_return(@user.account)
      allow(controller).to receive(:current_user).and_return(@user)
      allow_any_instance_of(AccountAdditionalSettings::AdditionalSettings)
        .to receive(:get_catalog_category_sort_order)
              .and_return('az')
      controller_resp = controller.send(:categories)
      expect(controller_resp).not_to be_nil
    end
  end

  describe '#service request for business rules' do
    before(:each) do
      allow(controller).to receive(:current_account).and_return(@user.account)
      allow(controller).to receive(:current_user).and_return(@user)
    end

    it 'should create new SR instance for BR with requested for id and toggle on' do
      allow_any_instance_of(Account).to receive(:service_request_description?).and_return(true)
      allow_any_instance_of(Support::Catalog::Items::PlaceOrder).to receive(:build_hash).and_return({email: 'test@freshworks.com'})
      allow_any_instance_of(Support::Catalog::Items::PlaceOrder).to receive(:construct_ticket_subject).and_return('test subject build')
      allow_any_instance_of(User).to receive(:agent?).and_return(true)
      controller.instance_variable_set(:@item, @user.account.service_requests.build)
      controller.instance_variable_set(:@requester, {})
      controller.params[:requested_for_id] = @user.id
      controller.params[:requested_item_values] = { "test": 'test' }
      controller.params[:subject] = 'test subject'
      controller_resp = controller.send(:new_sr_for_br)
      expect(controller_resp).not_to be_nil

      # with private_api
      Current.private_api = true
      allow_any_instance_of(Account).to receive(:service_request_description?).and_return(false)
      controller_resp = controller.send(:new_sr_for_br)
      expect(controller_resp).not_to be_nil
    ensure
      Current.private_api = false
    end

    it 'should not create new user for BR when passing email of user when toggle is ON' do
      allow_any_instance_of(Account).to receive(:service_request_description?).and_return(true)
      allow_any_instance_of(Support::Catalog::Items::PlaceOrder).to receive(:build_hash).and_return({email: 'test@freshworks.com'})
      allow_any_instance_of(Support::Catalog::Items::PlaceOrder).to receive(:construct_ticket_subject).and_return('test subject')
      allow_any_instance_of(User).to receive(:agent?).and_return(true)
      controller.instance_variable_set(:@item, @user.account.service_requests.build)
      controller.instance_variable_set(:@requester, {})
      controller.params[:requested_item_values] = { "test": 'test'}
      controller.params[:requested_for] = 'test@service.com'
      expect_any_instance_of(User).not_to receive(:signup!)
      controller_resp = controller.send(:new_sr_for_br)
      expect(controller_resp).not_to be_nil
    end
  end

  describe "#categories to be fetched in custom order" do
    it "returns categories in custom order" do
      allow(controller).to receive(:current_account).and_return(@user.account)
      allow(controller).to receive(:current_user).and_return(@user)
      allow_any_instance_of(AccountAdditionalSettings::AdditionalSettings)
        .to receive(:get_catalog_category_sort_order)
              .and_return('custom')
      controller.send(:global_categories)
      controller_resp = controller.send(:categories)
      expect(controller_resp).not_to be_nil
    end

    it "return if flag is not turned on with global_categories" do
      allow(controller).to receive(:current_account).and_return(@user.account)
      allow(controller).to receive(:current_user).and_return(@user)
      controller.send(:global_categories)
      controller_resp = controller.send(:categories)
      expect(controller_resp).not_to be_nil
    end
    
    it "return if flag is not turned on with new categories count" do
      allow(controller).to receive(:current_account).and_return(@user.account)
      allow(controller).to receive(:current_user).and_return(@user)
      controller.send(:new_categories_count)
      controller_resp = controller.send(:categories)
      expect(controller_resp).not_to be_nil
    end

    it "checking for null categories" do
      current_account.catalog_items.destroy_all
      current_account.catalog_categories.destroy_all
      controller.send(:new_categories_count)
    end
  end

  describe '#index for multi level category hierarchy enabled' do

    before do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
      allow_any_instance_of(Account).to receive(:should_show_category_hierarchy?).and_return(true)
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
    end

    it 'list catalog hierarchy when flag is enabled' do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/#{second_level_parent_category.id}"
      third_level_parent_category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
      third_level_parent_category.save!
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      get :index, format: 'json'
      expect(response).to be_successful
    end

    it 'list catalog hierarchy when flag is enabled when there is no hierachy info' do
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
    end

    it 'list catalog hierarchy when flag is enabled when params is passed' do
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/#{second_level_parent_category.id}"
      third_level_parent_category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
      third_level_parent_category.save!
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      get :index, format: 'json', params: { category_id: parent_category.id }
      expect(response).to be_successful
    end

    it 'should list  visible categories when category hierarchy enabled' do
      category = create_service_category
      category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
      category.save
      get :index, params: { requester_email: @user.email }, format: 'json'
      expect(response).to be_successful
      parse_json(response)['categories'].should_not include(category.name)
    end

    it 'return if flag is not turned on with new categories count when category hierarchy enabled' do
      allow(controller).to receive(:current_account).and_return(@user.account)
      allow(controller).to receive(:current_user).and_return(@user)
      controller.send(:new_categories_count)
      controller_resp = controller.send(:categories)
      expect(controller_resp).not_to be_nil
    end

    it 'when account has custom order' do
      allow_any_instance_of(AccountAdditionalSettings::AdditionalSettings)
        .to receive(:get_catalog_category_sort_order)
          .and_return('custom')
      allow(User).to receive(:current).and_return(nil)
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/#{second_level_parent_category.id}"
      third_level_parent_category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
      third_level_parent_category.save!
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      ::ServiceObjects::Catalog::FetchVisibleParentService.call(
        include_draft: true,
        category_id: parent_category.id
       )
      expect(response).to be_successful
    end

    it 'when account has custom order' do
      allow_any_instance_of(AccountAdditionalSettings::AdditionalSettings)
        .to receive(:get_catalog_category_sort_order)
          .and_return('custom')
      allow(User).to receive(:current).and_return(nil)
      parent_category = create_service_category
      second_level_parent_category = create_service_category
      second_level_parent_category.ancestry = parent_category.id
      second_level_parent_category.save!
      third_level_parent_category = create_service_category
      third_level_parent_category.ancestry = "#{parent_category.id}/#{second_level_parent_category.id}"
      third_level_parent_category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
      third_level_parent_category.save!
      third_level_parent_category.reload
      second_level_parent_category.reload
      parent_category.reload
      ::ServiceObjects::Catalog::FetchVisibleParentService.call(
        include_draft: true,
        category_id: second_level_parent_category.id
       )
      expect(response).to be_successful
    end
  end

end