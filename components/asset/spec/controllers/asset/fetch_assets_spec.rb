require_relative("../../spec_helper")
require(Rails.root.join("components/cmdb/spec/helpers/cmdb/cmdb_test_helper.rb"))
require(Rails.root.join("components/cmdb/spec/helpers/cmdb/product_helper.rb"))
require(Rails.root.join('components/ticket/spec/helpers/ticket/requested_items_test_helper.rb'))
module Asset
  RSpec.describe AssetsController, type: :controller, v2_controller: true, sidekiq_testing_inline: true do
    routes { Asset::Engine.routes }
    include(Asset::AssetsTestHelper)
    include(JsonPattern)
    include(DepartmentsTestHelper)
    include(Ticket::RequestedItemsTestHelper)
    before do
      setup
      common_setup
    end
    def common_setup
      @custom_hw_ci_type = create_ci_type(:parent_ci_type => @account.ci_types.hardware.id, :ancestry => 3, :ancestry_depth => 1)
      @product = create_itil_product(:ci_type_id => @custom_hw_ci_type.id)
      @category = create_service_category
      @service_item = create_service_item(@category.id)
      @service_request = get_ticket(create_service_request)
      @requested_item = create_catalog_requested_item(@service_request.id, @service_item.id, 1)
      create_config_items
      stub_private_api
    end
    def create_config_items
      @item_name = "asset_#{Time.now.to_i}"
      @item1 = create_config_item(:name => (@item_name + "_1"), :ci_type_id => @custom_hw_ci_type.id, :requester_id => @agent.id, :level_field_attributes => ({ "asset_state_#{@account.ci_types.hardware.id}" => ("#{Cmdb::CmdbHelper::IN_STOCK}") }))
      @item2 = itil_create_product_asset(:id => @product.id, :category_id => @product.category_id, :ci_type_id => @product.ci_type_id, :requester_id => @agent.id)
      @item3 = create_config_item(:name => (@item_name + "_3"), :ci_type_id => @custom_hw_ci_type.id, :requester_id => @agent.id, :level_field_attributes => ({ "asset_state_#{@account.ci_types.hardware.id}" => ("#{Cmdb::CmdbHelper::IN_USE}") }))
    end
    def wrap_cname(params = {})
      { :asset => params }
    end
    def hardware_type
      @account.ci_types.hardware
    end
    it("fulfill assets with ci type") do
      get(:index, controller_params(:filter_type => "fulfill_filter", :ci_type_id => @custom_hw_ci_type.id, :ticket_id => @service_request.display_id))
      assert_response(200)
      expect(1).to(eq(JSON.parse(response.body)["assets"].size))
      expect(@item1.name).to(eq(JSON.parse(response.body)["assets"].first["name"]))
    end
    it("fulfill assets with search term") do
      begin
        (allow(Cmdb::ConfigItem).to(receive(:search_ci).and_return(@account.config_items.where(:id => @item1.id).paginate(:page => 1, :per_page => 30)))
        get(:index, controller_params(:filter_type => "fulfill_filter", :ci_type_id => @custom_hw_ci_type.id, :ticket_id => @service_request.display_id, :search_term => (@item_name)))
        assert_response(200)
        expect(1).to(eq(JSON.parse(response.body)["assets"].size)))
      ensure

      end
    end
    it("fulfill assets with ci type and product id") do
      @item2.update(:level_field_attributes => ({ "asset_state_#{hardware_type.id}" => (Cmdb::CmdbHelper::IN_STOCK) }))
      get(:index, controller_params(:filter_type => "fulfill_filter", :ci_type_id => @custom_hw_ci_type.id, :ticket_id => @service_request.display_id, :product_id => @product.id))
      assert_response(200)
      expect(1).to(eq(JSON.parse(response.body)["assets"].size))
      expect(@item2.name).to(eq(JSON.parse(response.body)["assets"].first["name"]))
    end
    it("fulfill assets without any in stock items") do
      @item1.update(:level_field_attributes => ({ "asset_state_#{hardware_type.id}" => (Cmdb::CmdbHelper::IN_USE) }))
      @item2.update(:level_field_attributes => ({ "asset_state_#{hardware_type.id}" => (Cmdb::CmdbHelper::IN_USE) }))
      @item3.update(:level_field_attributes => ({ "asset_state_#{hardware_type.id}" => (Cmdb::CmdbHelper::IN_USE) }))
      get(:index, controller_params(:filter_type => "fulfill_filter", :ci_type_id => @custom_hw_ci_type.id, :ticket_id => @service_request.display_id))
      assert_response(200)
      expect(0).to(eq(JSON.parse(response.body)["assets"].size))
    end
    it("fulfill assets do not fetch already associated asset") do
      update_asset_state([[@item1, Cmdb::CmdbHelper::IN_USE], [@item2, Cmdb::CmdbHelper::IN_STOCK], [@item3, Cmdb::CmdbHelper::IN_STOCK]])
      create_cmdb_request(:item => (@item2), :requestable => (@service_request))
      @item3.update(:level_field_attributes => ({ "asset_state_#{hardware_type.id}" => (Cmdb::CmdbHelper::IN_STOCK) }))
      get(:index, controller_params(:filter_type => "fulfill_filter", :ci_type_id => @custom_hw_ci_type.id, :ticket_id => @service_request.display_id))
      assert_response(200)
      expect(1).to(eq(JSON.parse(response.body)["assets"].size))
      expect(@item3.name).to(eq(JSON.parse(response.body)["assets"].first["name"]))
    end
    it("fulfill assets fetch already associated asset to some other service request") do
      update_asset_state([[@item1, Cmdb::CmdbHelper::IN_USE], [@item2, Cmdb::CmdbHelper::IN_STOCK], [@item3, Cmdb::CmdbHelper::IN_STOCK]])
      create_cmdb_request(:item => (@item2), :requestable => (@service_request))
      @service_request2 = create_service_request
      @requested_item2 = create_catalog_requested_item(@service_request2, @service_item.id, 1)
      @item3.update(:level_field_attributes => ({ "asset_state_#{hardware_type.id}" => (Cmdb::CmdbHelper::IN_STOCK) }))
      get(:index, controller_params(:filter_type => "fulfill_filter", :ci_type_id => @custom_hw_ci_type.id, :ticket_id => (@service_request2)))
      assert_response(200)
      expect(2).to(eq(JSON.parse(response.body)["assets"].size))
    end
    it("fulfill assets fetch assets of all states for search") do
      begin
        (update_asset_state([[@item1, Cmdb::CmdbHelper::IN_STOCK], [@item3, Cmdb::CmdbHelper::IN_USE]])
        allow(Cmdb::ConfigItem).to(receive(:search_ci).and_return(@account.config_items.where(:id => ([@item1.id, @item3.id])).paginate(:page => 1, :per_page => 30)))
        get(:index, controller_params(:filter_type => "fulfill_filter", :ci_type_id => @custom_hw_ci_type.id, :ticket_id => @service_request.display_id, :search_term => (@item_name)))
        assert_response(200)
        expect(2).to(eq(JSON.parse(response.body)["assets"].size)))
      ensure

      end
    end
    it("fulfill assets fetch assets of all states for search with exact match") do
      begin
        (update_asset_state([[@item1, Cmdb::CmdbHelper::IN_STOCK], [@item3, Cmdb::CmdbHelper::IN_STOCK]])
        allow(Cmdb::ConfigItem).to(receive(:search_ci).and_return(@account.config_items.where(:id => @item1.id).paginate(:page => 1, :per_page => 30)))
        get(:index, controller_params(:filter_type => "fulfill_filter", :ci_type_id => @custom_hw_ci_type.id, :ticket_id => @service_request.display_id, :search_term => ("<#{@item_name}_1>")))
        assert_response(200)
        expect(1).to(eq(JSON.parse(response.body)["assets"].size)))
      ensure

      end
    end
    it("fulfill assets do not fetch assets already associated in search") do
      begin
        (cmdb_request = create_cmdb_request(:item => (@item1), :requestable => (@service_request))
        allow(Cmdb::ConfigItem).to(receive(:search_ci).and_return(@account.config_items.where(:id => @item3.id).paginate(:page => 1, :per_page => 30)))
        get(:index, controller_params(:filter_type => "fulfill_filter", :ci_type_id => @custom_hw_ci_type.id, :ticket_id => @service_request.display_id, :search_term => (@item_name)))
        cmdb_request.destroy
        assert_response(200)
        expect(1).to(eq(JSON.parse(response.body)["assets"].size)))
      ensure

      end
    end
    it("fulfill assets search with location name") do
      begin
        (location = create_location
        @item1.update(:location_id => location.id)
        allow(Cmdb::ConfigItem).to(receive(:search_ci).and_return(@account.config_items.where(:id => @item1.id).paginate(:page => 1, :per_page => 30)))
        get(:index, controller_params(:filter_type => "fulfill_filter", :ci_type_id => @custom_hw_ci_type.id, :ticket_id => @service_request.display_id, :search_term => location.name))
        assert_response(200)
        expect(1).to(eq(JSON.parse(response.body)["assets"].size)))
      ensure

      end
    end
    it("fulfill assets search with department name") do
      begin
        (dept = create_itil_department
        @item1.update(:department_id => dept.id)
        allow(Cmdb::ConfigItem).to(receive(:search_ci).and_return(@account.config_items.where(:id => @item1.id).paginate(:page => 1, :per_page => 30)))
        get(:index, controller_params(:filter_type => "fulfill_filter", :ci_type_id => @custom_hw_ci_type.id, :ticket_id => @service_request.display_id, :search_term => dept.name))
        assert_response(200)
        expect(1).to(eq(JSON.parse(response.body)["assets"].size)))
      ensure

      end
    end
    it("fulfill assets fetch consumables with quantity more than zero") do
      consumable_before_all
      get(:index, controller_params(:filter_type => "fulfill_filter", :ci_type_id => @custom_cons_ci_type.id, :ticket_id => @service_request.display_id))
      assert_response(200)
      expect(1).to(eq(JSON.parse(response.body)["assets"].size))
    end
    it("fetch assets with ticket") do
      begin
        (assets_with_requester
        get(:index, controller_params(@params))
        assert_response(200))
      ensure
        stub_public_api
      end
    end
    it("fetch assets with requester assets") do
      begin
        (assets_with_requester
        get(:index, controller_params(@params))
        res = parse_response(@response.body)
        assert_response(200)
        expect(2).to(eq(res.count)))
      ensure
        stub_public_api
      end
    end
    it("fetch assets with ci types") do
      begin
        (test_ci_type = create_ci_type(:parent_ci_type => 1, :ancestry => 1, :ancestry_depth => 1)
        ticket = create_ticket
        assets = []
        2.times do
          (assets << create_config_item(:name => ("#{Faker::Lorem.words(number: 1).join}"), :ci_type_id => test_ci_type.id, :usage_type => Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.invert["permanent"]))
        end
        get(:index, controller_params(:filter_type => "ticket_filter", :ticket_id => ticket.display_id, :ci_type_id => test_ci_type.id))
        res = parse_response(@response.body)
        assert_response(200)
        expect(2).to(eq(res.count)))
      ensure
        stub_public_api
      end
    end
    it("fetch assets with ci types and requester id") do
      begin
        (assets_with_requester_id_and_ci_type
        get(:index, controller_params(@params_hash))
        res = parse_response(@response.body)
        assert_response(200)
        expect(2).to(eq(res.count)))
      ensure
        stub_public_api
      end
    end
    it("fetch assets with search term") do
      begin
        (search_ci_items
        get(:index, controller_params(:filter_type => "ticket_filter", :ticket_id => @ticket.display_id, :search_term => @item.name))
        res = parse_response(@response.body)
        assert_response(200)
        expect(1).to(eq(res["assets"].count)))
      ensure
        stub_public_api
      end
    end
    it("loaner assets with invalid ticket id") do
      begin
        (get(:index, controller_params(:filter_type => "loaner_filter", :ticket_id => "asdkf"))
        assert_response(400)
        res = parse_response(@response.body)
        expect("It should be of type Positive Integer").to(eq(res["errors"].first["message"])))
      ensure
        stub_public_api
      end
    end
    it("loaner assets with incident id") do
      begin
        (@ticket = create_ticket
        get(:index, controller_params(:filter_type => "loaner_filter", :ticket_id => @ticket.display_id))
        res = parse_response(@response.body)
        expect("There is no valid ticket which corresponds to the given id: #{@ticket.display_id}").to(eq(res["errors"].first["message"]))
        assert_response(400))
      ensure
        stub_public_api
      end
    end
    it("fulfill assets without view ci privilege") do
      begin
        (allow_any_instance_of(User).to receive(:privilege?).with(:view_ci, nil, options: { workspace_id: nil, account_level_access: false }).and_return(false)
        get(:index, controller_params(:filter_type => "fulfill_filter"))
        assert_response(403)
        match_json(request_error_pattern(:access_denied)))
      ensure

      end
    end
    it("fetch assets sr") do
      asset_with_loaner_and_requester(true)
      tic = create_service_request
      get(:index, controller_params(:filter_type => "ticket_filter", :ticket_id => tic))
      res = parse_response(@response.body)
      asset_display_ids = (res['assets'] || []).map { |a| a['display_id'] }
      expect(asset_display_ids).not_to include(@loaner_asset.display_id)
    end
    it("fetch assets ticket") do
      asset_with_loaner_and_requester
      tic = create_ticket
      get(:index, controller_params(:filter_type => "ticket_filter", :ticket_id => tic.display_id))
      res = parse_response(@response.body)
      expect(true).to(eq(res.to_s.include?(@loaner_asset.name)))
    end
    it("fetch assets with mkp") do
      asset_with_loaner_and_requester
      get(:index, controller_params(:filter_type => "ticket_filter", :requester_id => @sample_user_first.id, :source => "mkp"))
      res = parse_response(@response.body)
      expect(true).to(eq(res.to_s.include?(@loaner_asset1.name)))
    end
    after do
      (@custom_hw_ci_type.destroy and (@product.destroy and (@item1.destroy and (@item2.destroy and @item3.destroy))))
    end
    private
    def asset_with_loaner_and_requester(service_request = false)
      @account.config_items.delete_all
      create_config_item(:name => ("#{Faker::Lorem.words(number: 1).join}"), :ci_type_id => hardware_type.id, :usage_type => Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.invert["permanent"])
      @loaner_asset = create_config_item(:name => ("#{Faker::Lorem.words(number: 1).join}"), :ci_type_id => hardware_type.id, :usage_type => Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.invert["loaner"])
      create_asset_requester(service_request)
    end
    def create_asset_requester(service_request)
      @sample_user_first = add_new_user(@account, :name => Faker::Name.name, :email => (("sample_rm_p1_" + Time.zone.now.to_i.to_s) + "@sampledomain.com"))
      create_config_item(:name => ("#{Faker::Lorem.words(number: 1).join}"), :user_id => @sample_user_first.id, :ci_type_id => hardware_type.id, :usage_type => Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.invert["permanent"])
      @loaner_asset1 = create_config_item(:name => ("#{Faker::Lorem.words(number: 1).join}"), :user_id => @sample_user_first.id, :ci_type_id => hardware_type.id, :usage_type => Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.invert["loaner"])
    end
    def consumable_before_all
      create_consumable_product
      create_service_items
      create_consumable_test_items
    end
    def create_consumable_product
      @consumable_ci_type = @account.ci_types.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:consumable])
      @custom_cons_ci_type = create_ci_type(:parent_ci_type => @consumable_ci_type.id, :ancestry => @consumable_ci_type.id, :ancestry_depth => 1)
      @product = create_itil_product(:ci_type_id => @custom_cons_ci_type.id)
    end
    def create_service_items
      @category = create_service_category
      @service_item = create_service_item(@category.id)
      @service_request = get_ticket(create_service_request)
      @item_name = "asset_#{Time.now.to_i}"
      @requested_item = create_catalog_requested_item(@service_request.id, @service_item.id, 1)
    end
    def create_consumable_test_items
      @item_name = "asset_#{Time.now.to_i}"
      @item1 = create_config_item(:name => (@item_name + "_1"), :ci_type_id => @custom_cons_ci_type.id, :requester_id => @agent.id, :level_field_attributes => ({ "quantity_#{@consumable_ci_type.id}" => 40 }))
      @item2 = itil_create_product_asset(:id => @product.id, :category_id => @product.category_id, :ci_type_id => @product.ci_type_id, :requester_id => @agent.id, :level_field_attributes => ({ "quantity_#{@consumable_ci_type.id}" => 0 }))
      @item3 = create_config_item(:name => (@item_name + "_3"), :ci_type_id => @custom_cons_ci_type.id, :requester_id => @agent.id)
    end
    def search_ci_items
      test_ci_type = create_ci_type(:parent_ci_type => 1, :ancestry => 1, :ancestry_depth => 1)
      sample_user_first = add_new_user(@account, :name => Faker::Name.name, :email => (("sample_rm_p1_" + Time.zone.now.to_i.to_s) + "@sampledomain.com"))
      @ticket = create_ticket(:requester_id => sample_user_first.id)
      @item = create_config_item(name: Faker::Lorem.characters(number: 12), user_id: sample_user_first.id, ci_type_id: test_ci_type.id, usage_type: Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.invert['permanent'])
      allow(Cmdb::ConfigItem).to receive(:search_ci).and_return(@account.config_items.where(id: @item.id).paginate(page: 1, per_page: 30))
    end
    def assets_with_requester_id_and_ci_type
      test_ci_type = create_ci_type(:parent_ci_type => 1, :ancestry => 1, :ancestry_depth => 1)
      sample_user_first = add_new_user(@account, :name => Faker::Name.name, :email => (("sample_rm_p1_" + Time.zone.now.to_i.to_s) + "@sampledomain.com"))
      ticket = create_ticket(:requester_id => sample_user_first.id)
      2.times do
        create_config_item(:name => ("#{Faker::Lorem.words(number: 1).join}"), :user_id => sample_user_first.id, :ci_type_id => test_ci_type.id, :usage_type => Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.invert["permanent"])
      end
      @params_hash = { :filter_type => "ticket_filter", :ticket_id => ticket.display_id, :requester_id => sample_user_first.id, :ci_type_id => test_ci_type.id }
    end
    def assets_with_requester
      sample_user_first = add_new_user(@account, :name => Faker::Name.name, :email => (("sample_rm_p1_" + Time.zone.now.to_i.to_s) + "@sampledomain.com"))
      ticket = create_ticket(:requester_id => sample_user_first.id)
      assets = []
      2.times do
        (assets << create_config_item(:name => ("#{Faker::Lorem.words(number: 1).join}"), :user_id => sample_user_first.id, :ci_type_id => hardware_type.id, :usage_type => Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.invert["permanent"]))
      end
      @params = { :filter_type => "ticket_filter", :ticket_id => ticket.display_id, :requester_id => sample_user_first.id }
    end
    def update_asset_state(list = [])
      list.each do |item|
        item[0].update(:level_field_attributes => ({ "asset_state_#{hardware_type.id}" => item[1] }))
      end
    end
  end
end
