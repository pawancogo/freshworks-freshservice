require_relative '../../spec_helper'
require("#{Rails.root}/spec/support/itil/approval_helper.rb")
require("#{Rails.root}/spec/support/business_rule_helper.rb")
require(Rails.root.join('components/multi_lingual/spec/helpers/multi_lingual/translations_helper.rb'))
module Ticket
  RSpec.describe RequestItemsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::Catalog::ItemHelper)
    include(::Catalog::ApiItemsTestHelper)
    include(::Itil::ApprovalHelper)
    include(::BusinessRuleHelper)
    include(::Cmdb::CmdbTestHelper)
    include(::Cmdb::ProductHelper)
    include(::ControllerTestHelper)
    include(::TicketHelper)
    include(::WorkspacesHelper)
    include(::ClientHelper)
    include MultiLingual::TranslationsHelper
    REQUESTER_SCOPE_CASES = { "not_visible_and_not_mandatory" => ({ :required => false, :visible_in_portal => "false" }), "not_visible_and_mandatory" => ({ :required => true, :visible_in_portal => "false" }), "visible_and_not_mandatory" => ({ :required => false, :visible_in_portal => "true" }), "visible_and_mandatory" => ({ :required => true, :visible_in_portal => "true" }) }
    before do
      setup
    end
    before_all do
      @category = create_service_category
      @category_ten_items = create_service_category
      10.times { create_service_item(@category_ten_items.id) }
      @permanent_item = create_service_item(@category.id, :item_type => 1, :attachment_visibility => true)
      @loaner_item = create_service_item(@category.id, :item_type => 2)
      @attachment_item = create_service_item(@category.id, :attachment_visibility => true, :attachment_mandatory => "true")
      @item_with_additional = create_service_item_with_additional_items(@category.id)
      @item_with_dynamic_fields = create_service_item_with_dynamic_section(@category.id)
      @item_with_multiselect_dropdown_field = create_service_item_with_multiselect_dropdown_field(@category.id)
      @item_with_nested_fields = create_service_item_with_custom_nested_fields(@category.id)
      @item_with_mandatory_nested_fields = create_service_item_with_custom_nested_fields(@category.id, :required => true)
      @item_with_multiselect_lookup_field = create_service_item_with_multiselect_lookup_field(@category.id)
      @test_agent = add_test_agent
      @requester = add_new_user(@account)
    end
    def wrap_cname(params)
      { :request_item => params }
    end
    it("catalog category index private unsupported params") do
      begin
        (stub_private_api
        get(:categories, controller_params(:test1 => 1, :test2 => "a"))
        assert_response(400)
        match_json([bad_request_error_pattern(:test1, :invalid_field, :message => "Unexpected/invalid field in request"), bad_request_error_pattern(:test2, :invalid_field, :message => "Unexpected/invalid field in request")]))
      ensure
        stub_public_api
      end
    end
    it("catalog category index private invalid data type") do
      begin
        (stub_private_api
        get(:categories, controller_params(:filter => ([4])))
        assert_response(400)
        match_json([bad_request_error_pattern(:filter, :datatype_mismatch, :expected_data_type => (String), :given_data_type => (Array), :prepend_msg => :input_received)]))
      ensure
        stub_public_api
      end
    end
    it("catalog category index private") do
      begin
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_problems manage_problems edit_problems])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        (stub_private_api
        categories = @account.catalog_categories.visible.visible_categories(@agent)
        count = categories.size
        get(:categories, controller_params)
        assert_response(200)
        categories_response = JSON.parse(response.body)["service_categories"]
        categories_response.each do |cat_response|
          saved_category = categories.detect { |x| (x.id == cat_response["id"]) }
          expect(saved_category).to(be_truthy)
          expect(cat_response).to match_json_expression(category_pattern(saved_category))
        end
        expect(categories_response.size).to(eq(count)))
      ensure
        stub_public_api
      end
    end
    it("permanent non bundle catalog category index private") do
      begin
        (stub_private_api
        category = create_service_category
        category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        category.save
        create_service_item(category.id, :item_type => Catalog::ItemConstants::ITEM_TYPE[:loaner])
        create_service_item_with_additional_items(category.id, false, create_service_category.id)
        categories = @account.catalog_categories.visible.visible_categories(@agent).restrict_loaner_and_bundle
        get(:categories, controller_params(:filter => "permanent_non_bundle"))
        assert_response(200)
        categories_response = JSON.parse(response.body)["service_categories"]
        expect(false).to(eq(categories_response.map { |c| c["id"] }.include?(category.id)))
        expect(categories_response.size).to(eq(categories.size)))
      ensure
        stub_public_api
      end
    end
    it("non bundle catalog category index private") do
      begin
        (stub_private_api
        category = create_service_category
        category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        category.save
        create_service_item_with_additional_items(category.id, false, create_service_category.id)
        categories = @account.catalog_categories.visible.visible_categories(@agent).restrict_bundle
        get(:categories, controller_params(:filter => "non_bundle"))
        assert_response(200)
        categories_response = JSON.parse(response.body)["service_categories"]
        expect(false).to(eq(categories_response.map { |c| c["id"] }.include?(category.id)))
        expect(categories_response.size).to(eq(categories.size)))
      ensure
        stub_public_api
      end
    end
    it("non create child catalog category index private") do
      begin
        (stub_private_api
        category = create_service_category
        category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        category.save
        create_service_item_with_additional_items(category.id, true, create_service_category.id)
        categories = @account.catalog_categories.visible.visible_categories(@agent).restrict_create_child
        get(:categories, controller_params(:filter => "non_create_child"))
        assert_response(200)
        categories_response = JSON.parse(response.body)["service_categories"]
        expect(false).to(eq(categories_response.map { |c| c["id"] }.include?(category.id)))
        expect(categories_response.size).to(eq(categories.size)))
      ensure
        stub_public_api
      end
    end
    it('category index with workspace id') do
      begin
        stub_private_api

        @workspace = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, primary: true)
        category = create_service_category(nil, workspace_id: @workspace.display_id)
        create_service_item(category.id, {workspace_id: @workspace.display_id})
        get(:categories, controller_params(workspace_id: @workspace.display_id))
        assert_response(200)
      ensure
        stub_public_api
      end
    end
    it('category index without workspace id') do
      begin
        stub_private_api

        @workspace = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, primary: true)
        category = create_service_category(nil, workspace_id: @workspace.display_id)
        create_service_item(category.id, {workspace_id: @workspace.display_id})
        get(:categories, controller_params())
        assert_response(200)
      ensure
        stub_public_api
      end
    end

    it('load categories from draft workspaces when workspace preview is enabled') do
      begin
        stub_private_api
        draft_ws_id = 3
        @draft_workspace = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], display_id: draft_ws_id, primary: false)
        ws_info = {
          workspace_info: [
            { workspace_id: @draft_workspace.display_id, observer_of: [], member_of: [], roles: [] }
          ]
        }
        draft_ws_member = add_test_esm_agent(@account, ws_info)
        draft_ws_member.make_current
        allow(User).to receive(:current).and_return(draft_ws_member)
        allow(Ticket::RequestedItemsController).to receive(:current_user).and_return(draft_ws_member)
        category = create_service_category(nil, workspace_id: @draft_workspace.display_id)
        create_service_item(category.id, {workspace_id: @draft_workspace.display_id})
        get(:categories, controller_params())
        expect(JSON.parse(response.body)['service_categories'].pluck('workspace_id')).to include(draft_ws_id)
      ensure
        stub_public_api
      end
    end
    context 'include draft categories in index api with include=draft query param' do
      it('should show draft categories as well with include draft query param for categories index') do
        begin
          stub_private_api
          category = create_service_category
          category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
          category.save
          categories = @account.catalog_categories_v2.all_accessible_categories.visible_categories(@agent)
          get(:categories, controller_params(include: 'draft'))
          assert_response(200)
          categories_response = JSON.parse(response.body)['service_categories']
          expect(true).to(eq(categories_response.map { |c| c['id'] }.include?(category.id)))
          expect(categories_response.size).to(eq(categories.size))
        ensure
          stub_public_api
        end
      end
      it('should not show draft categories as well with include draft query param for categories index') do
        begin
          stub_private_api
          category = create_service_category
          category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
          category.save
          categories = @account.catalog_categories_v2.visible.visible_categories(@agent)
          get(:categories, controller_params)
          assert_response(200)
          categories_response = JSON.parse(response.body)['service_categories']
          expect(categories_response.size).to(eq(categories.size))
        ensure
          stub_public_api
        end
      end
      it('should throw bad request with include query param as nil for categories index') do
        begin
          stub_private_api
          category = create_service_category
          category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
          category.save
          get(:categories, controller_params(include: nil))
          assert_response(400)
        ensure
          stub_public_api
        end
      end
      it('should throw bad request with include query param as random text for categories index') do
        begin
          stub_private_api
          category = create_service_category
          category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
          category.save
          get(:categories, controller_params(include: 'blabla'))
          assert_response(400)
        ensure
          stub_public_api
        end
      end
      it('without hierarchy catalog items api response by category private') do
        begin
          stub_private_api
          get(:index, controller_params(category_id: @category_ten_items.id))
          assert_response(200)
          parsed_response = JSON.parse(response.body)
          expect(parsed_response.keys).to match_array(%w[service_items meta])
        ensure
          stub_public_api
        end
      end
    end

    context 'Multi Level Catalog Categoris Cases' do
      before do
        allow_any_instance_of(Account).to receive(:current).and_return(@account)
        allow_any_instance_of(Workspace).to receive(:current).and_return(Workspace.primary_workspace)
        allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
        allow_any_instance_of(Account).to receive(:should_show_category_hierarchy?).and_return(true)
        allow_any_instance_of(Account).to receive(:should_show_hierarchy?).and_return(true)
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
      end

      it('multi level catalog category index private') do
        @category = create_service_category
        @category_ten_items = create_service_category
        10.times { create_service_item(@category_ten_items.id) }
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_problems manage_problems edit_problems])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        stub_private_api
        categories = @account.catalog_categories.visible.visible_categories(@agent)
        count = categories.size
        get(:categories, controller_params)
        assert_response(200)
        categories_response = JSON.parse(response.body)['service_categories']
        categories_response.each do |cat_response|
          saved_category = categories.detect { |x| (x.id == cat_response['id']) }
          expect(saved_category).to(be_truthy)
        end
        expect(categories_response.size).to(eq(count))
        ensure
          stub_public_api
      end

      it('Multi level catalog items by category private when category is passed') do
        stub_private_api
        @category_ten_items = create_service_category
        10.times { create_service_item(@category_ten_items.id) }
        get(:index, controller_params(category_id: @category_ten_items.id))
        assert_response(200)
        expect((JSON.parse(response.body)['service_items'].count == 10)).to(be_truthy)
        ensure
          stub_public_api
      end

      it 'returns pagination values correctly when fetching less than 30 children' do
        category = create_service_category
        category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
        category.save!
        20.times { create_child_service_category(parent_id: category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s) }
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_problems manage_problems edit_problems])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        stub_private_api

        get :children, params: { id: category.id }, format: :json

        expect(response).to be_successful
        response_content = JSON.parse(response.body)
        expect(response_content['data'].size).to eq(category.descendants.count)
        expect(response_content['meta']['show_more']).to be false
        ensure
          stub_public_api
      end

      it 'invokes pagination when fetching more than 30 children' do
        category = create_service_category
        category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
        category.save!
        stub_private_api
        31.times { create_child_service_category(parent_id: category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s) }

        get :children, params: { id: category.id }, format: :json

        expect(response).to be_successful
        response_content = JSON.parse(response.body)
        expect(response_content['meta']['show_more']).to be true
        expect(response_content['data'].size).to eq(30)
        ensure
          stub_public_api
      end

      it 'traverses next page when fetching more than 30 children' do
        category = create_service_category
        category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
        category.save!
        category.reload
        65.times { create_child_service_category(parent_id: category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s) }
        category.reload

        get :children, params: { id: category.id, page: 1 }, format: :json
        expect(response).to be_successful
        response_content = JSON.parse(response.body)
        expect(response_content['meta']['show_more']).to be true
        expect(response_content['data'].size).to eq(30)
        ensure
          stub_public_api
      end

      it 'returns show_more as false when third page is unavailable' do
        category = create_service_category
        category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
        category.save!
        35.times { create_child_service_category(parent_id: category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s) }

        get :children, params: { id: category.id, page: 2 }, format: :json

        expect(response).to be_successful
        response_content = JSON.parse(response.body)
        expect(response_content['meta']['show_more']).to be false
        expect(response_content['data'].size).to eq(5)
        ensure
          stub_public_api
      end

      it 'returns show_more as true when third page is available from second pagination' do
        category = create_service_category
        category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
        category.save!
        65.times { create_child_service_category(parent_id: category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s) }

        get :children, params: { id: category.id, page: 2 }, format: :json

        expect(response).to be_successful
        response_content = JSON.parse(response.body)
        expect(response_content['meta']['show_more']).to be true
        expect(response_content['data'].size).to eq(30)
        ensure
          stub_public_api
      end

      it 'should translate categories v2 private api when multilevel category enabled' do
        stub_private_api
        test_category = create_service_category
        test_category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
        test_category.save!
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(false)
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:translations_supported?).and_return(true)
        get(:categories, controller_params())
        assert_response(200)
        expect(JSON.parse(response.body)['service_categories']).to include(hash_including('name' => test_category.translated_name))
        ensure
          stub_public_api
      end

      it 'should translate categories v2 private api when multilevel category enabled with subcategory info' do
        stub_private_api
        test_category = create_service_category
        test_category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
        test_category.save!
        create_child_service_category(parent_id: test_category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s)
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(false)
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:translations_supported?).and_return(true)
        get(:categories, controller_params())
        assert_response(200)
        expect(JSON.parse(response.body)['service_categories']).to include(hash_including('name' => test_category.translated_name))
        ensure
          stub_public_api
      end

      it 'should show categories v2 private api when multilevel category enabled with subcategory info' do
        stub_private_api
        test_category = create_service_category
        test_category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
        test_category.save!
        create_child_service_category(parent_id: test_category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s)
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(false)
        get(:categories, controller_params())
        assert_response(200)
        expect(JSON.parse(response.body)['service_categories']).to include(hash_including('name' => test_category.translated_name))
        ensure
          stub_public_api
      end

      it 'includes category_hierarchy in params' do
        stub_private_api
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(false)

        get :categories, controller_params(category_hierarchy: true)
        expect(response).to have_http_status(:ok)
      ensure
        stub_public_api
      end

      it 'includes category_hierarchy in params without show hierarchy' do
        stub_private_api
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(false)
        allow_any_instance_of(Account).to receive(:should_show_hierarchy?).and_return(false)

        get :categories, controller_params(category_hierarchy: true)
        expect(response).to have_http_status(:ok)
      ensure
        stub_public_api
      end

      it 'does not include category_hierarchy in params' do
        stub_private_api

        get :categories, controller_params()
        expect(response).to have_http_status(:ok)
      ensure
        stub_public_api
      end

      it 'does not include category_hierarchy in params without show hierarchy' do
        stub_private_api
        allow_any_instance_of(Account).to receive(:should_show_hierarchy?).and_return(false)

        get :categories, controller_params()
        expect(response).to have_http_status(:ok)
      ensure
        stub_public_api
      end

      it 'does not include parent_id and order not present in public api view' do
        category = create_service_category
        allow(category).to receive(:category_hierarchy).and_return(nil)
        options = { category_hierarchy: true }
        result = Catalog::CategoryBlueprint.render_as_hash(category, view: :public_api, root: :service_categories, **options)

        expect(result).to have_key(:service_categories)
      end

      it 'does not include parent_id with category id in public api view' do
        category = create_service_category
        number = Faker::Number.number(digits: 10)
        options = { parent_ids: [number], category_hierarchy: true }
        result = Catalog::CategoryBlueprint.render_as_hash(category, view: :public_api, root: :service_categories, **options)

        expect(result).to have_key(:service_categories)
      end

      it 'does not include parent_id and order not present in private api view' do
        category = create_service_category
        allow(category).to receive(:category_hierarchy).and_return(nil)
        options = { category_hierarchy: true, category_translation_contexts: Catalog::Category.preload_category_translations(category) }
        result = Catalog::CategoryBlueprint.render_as_hash(category, view: :private_api, root: :service_categories, **options)

        expect(result).to have_key(:service_categories)
      end

      it 'does not include parent_id with category id in private api view' do
        category = create_service_category
        number = Faker::Number.number(digits: 10)
        options = { parent_ids: [number], category_hierarchy: true, category_translation_contexts: Catalog::Category.preload_category_translations(category) }
        result = Catalog::CategoryBlueprint.render_as_hash(category, view: :private_api, root: :service_categories, **options)

        expect(result).to have_key(:service_categories)
      end
    end

    it("show item private") do
      begin
        stub_private_api
        item = @account.catalog_items.first
        get(:show, controller_params(:id => item.id))
        assert_response(200)
        item_response = JSON.parse(response.body)
        item_pattern = private_item_pattern(item).stringify_keys
        item_pattern['service_item']['icon_url'] = item_response['service_item']['icon_url']
        expect(item_response).to match_json_expression(item_pattern)
      ensure
        stub_public_api
      end
    end
    it("show item private with requested for lookup enabled") do
      begin
        stub_private_api
        @account.enable_api_requested_for_lookup!
        item = @account.catalog_items.first
        get(:show, controller_params(:id => item.id))
        assert_response(200)
        item_response = JSON.parse(response.body)
        item_pattern = private_item_pattern(item).stringify_keys
        item_pattern['service_item']['icon_url'] = item_response['service_item']['icon_url']
        expect(item_response).to match_json_expression(item_pattern)
      ensure
        (stub_public_api
        @account.clear_api_requested_for_lookup!)
      end
    end
    it("show item with nested field private") do
      stub_private_api
      item = create_service_item_with_custom_nested_fields(@category.id)
      get(:show, controller_params(:id => item.id))
      assert_response(200)
      item_response = JSON.parse(response.body)
      item_pattern = private_item_pattern(item).stringify_keys
      item_pattern['service_item']['icon_url'] = item_response['service_item']['icon_url']
      expect(item_response).to match_json_expression(item_pattern)
    end
    it("show item with dynamic section field private") do
      stub_private_api
      allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(false)
      item = create_service_item_with_dynamic_section(@category.id)
      get(:show, controller_params(id: item.display_id))
      assert_response(200)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response.dig('service_item', 'custom_fields')).not_to be_nil
      expected_fields = private_item_pattern(item).stringify_keys.dig('service_item', 'custom_fields')
      actual_fields = parsed_response.dig('service_item', 'custom_fields')
      expected_fields.each do |key, value|
        expect(actual_fields).to include(key => value)
      end
    end
    it("show draft item with preview view private") do
      begin
        stub_private_api
        item = create_service_item(@category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft])
        get(:show, controller_params(id: item.id, view: 'preview'))
        assert_response(200)
        item_response = JSON.parse(response.body)
        item_pattern = private_item_pattern(item).stringify_keys
        item_pattern['service_item']['icon_url'] = item_response['service_item']['icon_url']
        expect(item_response).to match_json_expression(item_pattern)
      ensure
        stub_public_api
      end
    end
    it("show item when requested item is accessible") do
      begin
        stub_private_api
        item = create_service_item(@category.id, agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: ({ group_id: Account.current.groups.sample.id }))
        create_service_request(:item_id => item.id)
        service_request = Account.current.tickets.last
        user = add_test_agent(Account.current, role: Account.current.roles.find_by(name: 'IT Agent').id)
        service_request.update(:responder => user)
        login_as(user)
        get(:show, controller_params(:id => item.id, :requested_item_id => service_request.requested_catalog_items.first.id))
        assert_response(200)
      ensure
        stub_public_api
      end
    end
    it("show item when item is not accessible") do
      begin
        stub_private_api
        item = create_service_item(@category.id, agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: ({ group_id: Account.current.groups.sample.id }))
        user = add_test_agent(Account.current, role: Account.current.roles.find_by(name: 'IT Agent').id)
        login_as(user)
        get(:show, controller_params(:id => item.id))
        assert_response(403)
      ensure
        stub_public_api
      end
    end
    it("show item when item is not accessible and invalid requested item id") do
      begin
        stub_private_api
        item = create_service_item(@category.id, agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: ({ group_id: Account.current.groups.sample.id }))
        user = add_test_agent(Account.current, role: Account.current.roles.find_by(name: 'IT Agent').id)
        login_as(user)
        get(:show, controller_params(:id => item.id, :requested_item_id => (Account.current.requested_catalog_items.last.id + 100)))
        assert_response(404)
      ensure
        stub_public_api
      end
    end
    it("show shouldnt show draft item without preview view private") do
      begin
        (stub_private_api
        item = create_service_item(@category.id, :visibility => Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft])
        get(:show, controller_params(:id => item.id))
        assert_response(404))
      ensure
        stub_public_api
      end
    end
    it("handle show request for missing item") do
      begin
        (stub_private_api
        get(:show, construct_params(:id => 99999))
        assert_response(404))
      ensure
        stub_public_api
      end
    end
    it("catalog items index invalid data type") do
      begin
        (stub_private_api
        get(:index, controller_params(:category_id => "abc", :search_term => ([2]), :filter => ([4])))
        assert_response(400)
        match_json([bad_request_error_pattern(:category_id, :datatype_mismatch, :expected_data_type => "Positive Integer", :code => :invalid_value), bad_request_error_pattern(:search_term, :datatype_mismatch, :expected_data_type => (String), :given_data_type => (Array), :prepend_msg => :input_received), bad_request_error_pattern(:filter, :datatype_mismatch, :expected_data_type => (String), :given_data_type => (Array), :prepend_msg => :input_received)]))
      ensure
        stub_public_api
      end
    end
    it("catalog items index unsupported params") do
      begin
        (stub_private_api
        get(:index, controller_params(:test1 => "abc", :test2 => 2))
        assert_response(400)
        match_json([bad_request_error_pattern(:test1, :invalid_field, :message => "Unexpected/invalid field in request"), bad_request_error_pattern(:test2, :invalid_field, :message => "Unexpected/invalid field in request")]))
      ensure
        stub_public_api
      end
    end
    it("catalog items by category private") do
      begin
        (stub_private_api
        get(:index, controller_params(:category_id => @category_ten_items.id))
        assert_response(200)
        expect((JSON.parse(response.body)["service_items"].count == 10)).to(be_truthy))
      ensure
        stub_public_api
      end
    end
    it('catalog items api response by category private') do
      begin
        stub_private_api
        get(:index, controller_params(category_id: @category_ten_items.id))
        assert_response(200)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response.keys).to match_array(%w[service_items meta])
      ensure
        stub_public_api
      end
    end
    it("catalog category invalid private") do
      begin
        (stub_private_api
        get(:index, controller_params(:category_id => 99999))
        assert_response(400))
      ensure
        stub_public_api
      end
    end
    it('filter index with workspace id') do
      begin
        stub_private_api

        @workspace = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, primary: true)
        category = create_service_category(nil, workspace_id: @workspace.display_id)
        create_service_item(category.id, {workspace_id: @workspace.display_id})
        get(:index, controller_params(workspace_id: @workspace.display_id))
        assert_response(200)
      ensure
        stub_public_api
      end
    end
    it('filter index without workspace id') do
      begin
        stub_private_api

        @workspace = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, primary: true)
        category = create_service_category(nil, workspace_id: @workspace.display_id)
        create_service_item(category.id, {workspace_id: @workspace.display_id})
        get(:index, controller_params(category_id: category.id))
        assert_response(200)
      ensure
        stub_public_api
      end
    end
    it("catalog items permanent non bundle index private") do
      begin
        (stub_private_api
        category = create_service_category
        create_service_item(category.id, :item_type => Catalog::ItemConstants::ITEM_TYPE[:loaner])
        create_service_item_with_additional_items(category.id, false, create_service_category.id)
        get(:index, controller_params(:filter => "permanent_non_bundle", :category_id => category.id))
        assert_response(200)
        expect((JSON.parse(response.body)["service_items"].count == 0)).to(be_truthy))
      ensure
        stub_public_api
      end
    end
    it("catalog items non bundle index private") do
      begin
        (stub_private_api
        category = create_service_category
        create_service_item_with_additional_items(category.id, false, create_service_category.id)
        get(:index, controller_params(:filter => "non_bundle", :category_id => category.id))
        assert_response(200)
        expect((JSON.parse(response.body)["service_items"].count == 0)).to(be_truthy))
      ensure
        stub_public_api
      end
    end
    it("catalog items non create child index private") do
      begin
        (stub_private_api
        category = create_service_category
        create_service_item_with_additional_items(category.id, true, create_service_category.id)
        get(:index, controller_params(:filter => "non_create_child", :category_id => category.id))
        assert_response(200)
        expect((JSON.parse(response.body)["service_items"].count == 0)).to(be_truthy))
      ensure
        stub_public_api
      end
    end
    it("catalog items search index private") do
      begin
        stub_private_api
        category = create_service_category
        item_one = create_service_item(category.id)
        create_service_item(category.id)
        allow(Catalog::Item).to(receive(:search_item).and_return(@account.catalog_items.where(:id => item_one.id).paginate(:page => 1, :per_page => 30)))
        get(:index, controller_params(:search_term => item_one.name[(0..5)], :category_id => category.id))
        assert_response(200)
        response_items = JSON.parse(response.body)['service_items']
        expect((response_items.count == 1)).to(be_truthy)
        expect(response_items.first).to match_json_expression(private_index_item_pattern(item_one))
      ensure
        stub_public_api

      end
    end
    it("catalog items search index private no matching results") do
      begin
        (stub_private_api
        category = create_service_category
        item_one = create_service_item(category.id)
        create_service_item(category.id)
        allow(Catalog::Item).to(receive(:search_item).and_return(@account.catalog_items.where(:id => 99999).paginate(:page => 1, :per_page => 30)))
        get(:index, controller_params(:search_term => item_one.name[(0..5)], :category_id => category.id))
        assert_response(200)
        response_items = JSON.parse(response.body)["service_items"]
        expect((response_items.count == 0)).to(be_truthy))
      ensure
        stub_public_api

      end
    end
    it("catalog items frequently requested index private") do
      begin
        (stub_private_api
        item = create_service_item(@category.id)
        sr = create_service_request(:requester_id => @agent.id)
        create_catalog_requested_item(sr.id, item.id, true)
        get(:index, controller_params(:filter => "frequently_requested"))
        assert_response(200)
        expect(JSON.parse(response.body)["service_items"].map { |item| item["id"] }.include?(item.id)).to(eq(true)))
      ensure
        stub_public_api
      end
    end
    it("additional items unsupported params") do
      begin
        (stub_private_api
        get(:additional_items, controller_params(:id => @permanent_item.display_id, :test1 => "abc", :test2 => 2))
        assert_response(400)
        match_json([bad_request_error_pattern(:test1, :invalid_field, :message => "Unexpected/invalid field in request"), bad_request_error_pattern(:test2, :invalid_field, :message => "Unexpected/invalid field in request")]))
      ensure
        stub_public_api
      end
    end
    it("additional items private api with item without child items") do
      begin
        (stub_private_api
        get(:additional_items, controller_params(:id => @permanent_item.display_id))
        assert_response(200)
        response_items = JSON.parse(response.body)["service_items"]
        expect((response_items == [])).to(be_truthy))
      ensure
        stub_public_api
      end
    end
    it("additional items private api") do
      begin
        stub_private_api
        additional_items = additional_items_scoper(@item_with_additional)
        get(:additional_items, controller_params(:id => @item_with_additional.display_id))
        assert_response(200)
        response_items = JSON.parse(response.body)['service_items']
        expect((response_items.count == 2)).to(be_truthy)
        expect(response_items.first).to match_json_expression(additional_items_pattern(additional_items.first))
      ensure
        stub_public_api
      end
    end
    it("additional items for draft item with preview view private api") do
      begin
        stub_private_api
        draft_item = create_service_item_with_additional_items(@category.id)
        draft_item.update(:visibility => Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft])
        additional_items = additional_items_scoper(draft_item)
        get(:additional_items, controller_params(:id => draft_item.display_id, :view => "preview"))
        assert_response(200)
        response_items = JSON.parse(response.body)['service_items']
        expect((response_items.count == 2)).to(be_truthy)
        expect(response_items.first).to match_json_expression(additional_items_pattern(additional_items.first))
      ensure
        stub_public_api
      end
    end
    it("additional items private api with pagination") do
      begin
        (stub_private_api
        get(:additional_items, controller_params(:id => @item_with_additional.display_id, :page => 1, :per_page => 1))
        assert_response(200)
        response_items = JSON.parse(response.body)["service_items"]
        meta = JSON.parse(response.body)["meta"]
        expect((response_items.count == 1)).to(be_truthy)
        expect((meta["total_items"] == 2)).to(be_truthy)
        expect((meta["total_pages"] == 2)).to(be_truthy)
        expect((meta["current_page"] == 1)).to(be_truthy))
      ensure
        stub_public_api
      end
    end
    it('additional items private api with pagination - when requester groups are present') do
      stub_private_api
      item = create_service_item_with_additional_items(@category.id)
      first_child = item.additional_items.first
      first_child.update(group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], requester_group_visibilities: { group_id: [@account.requester_groups.first.id, @account.requester_groups.last.id] })
      get(:additional_items, controller_params({ id: item.display_id, page: 1, per_page: 1 }))
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      parsed_response = JSON.parse(response.body)
      response_items = parsed_response['service_items']
      meta = parsed_response['meta']
      expect(response_items.count).to be(1)
      expect(meta['total_items']).to be(item.additional_items.count)
      expect(meta['total_pages']).to be(item.additional_items.count)
      expect(meta['current_page']).to be(1)
    ensure
      stub_public_api
    end
    it("additional items private api with search") do
      begin
        (stub_private_api
        search_term = @item_with_additional.additional_items.first.name
        get(:additional_items, controller_params(:id => @item_with_additional.display_id, :search_term => search_term))
        assert_response(200)
        response_items = JSON.parse(response.body)["service_items"]
        meta = JSON.parse(response.body)["meta"]
        expect((response_items.count == 1)).to(be_truthy)
        expect((meta["total_items"] == 1)).to(be_truthy)
        expect((meta["total_pages"] == 1)).to(be_truthy)
        expect((meta["current_page"] == 1)).to(be_truthy))
      ensure
        stub_public_api
      end
    end
    it("availability unsupported params") do
      begin
        (stub_private_api
        get(:availability, controller_params(:id => @loaner_item.display_id, :test1 => "abc", :test2 => 2))
        assert_response(400)
        match_json([bad_request_error_pattern(:test1, :invalid_field, :message => "Unexpected/invalid field in request"), bad_request_error_pattern(:test2, :invalid_field, :message => "Unexpected/invalid field in request")]))
      ensure
        stub_public_api
      end
    end
    it("availability invalid location id") do
      begin
        (stub_private_api
        invalid_location_id = (Account.current.cmdb_locations.last.id + 100)
        get(:availability, controller_params(:id => @loaner_item.display_id, :location_id => invalid_location_id, :from_date => (Time.zone.now.beginning_of_hour + 1.day).iso8601, :to_date => (Time.zone.now.beginning_of_hour + 2.days).iso8601))
        assert_response(400)
        expect((JSON.parse(response.body)["description"] == "Validation failed")).to(be_truthy))
      ensure
        stub_public_api
      end
    end
    it("availability invalid from to") do
      begin
        (stub_private_api
        location_id = Account.current.cmdb_locations.last.id
        get(:availability, controller_params(:id => @loaner_item.display_id, :location_id => location_id, :from_date => (Time.zone.now.beginning_of_hour + 2.days).iso8601, :to_date => (Time.zone.now.beginning_of_hour + 1.day).iso8601))
        assert_response(400)
        expect((JSON.parse(response.body)["description"] == "Validation failed")).to(be_truthy))
      ensure
        stub_public_api
      end
    end
    it("availability for loaner item without ci type") do
      begin
        (stub_private_api
        location_id = Account.current.cmdb_locations.last.id
        get(:availability, controller_params(:id => @loaner_item.display_id, :location_id => location_id, :from_date => (Time.zone.now.beginning_of_hour + 1.day).iso8601, :to_date => (Time.zone.now.beginning_of_hour + 2.days).iso8601))
        assert_response(200)
        expect(false).to(eq(JSON.parse(response.body)["availability"])))
      ensure
        stub_public_api
      end
    end
    it("availability for loaner item with only ci type") do
      begin
        (stub_private_api
        config_item = create_config_item(:ci_type_id => @account.ci_types.hardware.id, :usage_type => Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.key("loaner"))
        loaner_item = create_service_item(@category.id, :item_type => 2, :ci_type_id => @account.ci_types.hardware.id)
        get(:availability, controller_params(:id => loaner_item.display_id, :from_date => (Time.zone.now.beginning_of_hour + 1.day).iso8601, :to_date => (Time.zone.now.beginning_of_hour + 2.days).iso8601))
        assert_response(200)
        expect(true).to(eq(JSON.parse(response.body)["availability"]))
        expect(config_item.id).to(eq(JSON.parse(response.body)["temp_asset_id"])))
      ensure
        (stub_public_api
        loaner_item.destroy
        config_item.destroy)
      end
    end
    it("availability for loaner item with product") do
      begin
        (stub_private_api
        config_item = create_config_item(:ci_type_id => @account.ci_types.hardware.id, :usage_type => Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.key("loaner"))
        loaner_item = create_service_item(@category.id, :item_type => 2, :ci_type_id => @account.ci_types.hardware.id, :product_id => config_item.product_id)
        get(:availability, controller_params(:id => loaner_item.display_id, :from_date => (Time.zone.now.beginning_of_hour + 1.day).iso8601, :to_date => (Time.zone.now.beginning_of_hour + 2.days).iso8601))
        assert_response(200)
        expect(true).to(eq(JSON.parse(response.body)["availability"]))
        expect(config_item.id).to(eq(JSON.parse(response.body)["temp_asset_id"])))
      ensure
        (stub_public_api
        loaner_item.destroy
        config_item.destroy)
      end
    end
    it('should check availability for loaner item among Device42 devices when the service item is configured with Physical type') do
      begin
        Account.current.enable_itam_powered_from_device42!
        stub_private_api
        d42_ci_response = { devices: [ { device_id: 1 }, { device_id: 2 }, { device_id: 3 } ] }
        allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: d42_ci_response.to_json))
        User.first.make_current
        loaner_item = create_service_item(@category.id, item_type: 2, device_type_id: Itam::Constants::DEVICE_TYPES.second[:id])
        get(:availability, controller_params(id: loaner_item.display_id, from_date: (Time.zone.now.beginning_of_hour + 1.day).iso8601, to_date: (Time.zone.now.beginning_of_hour + 2.days).iso8601, location_id: Cmdb::Location.first.id))
        assert_response(200)
        expect(true).to(eq(JSON.parse(response.body)['availability']))
        expect(d42_ci_response[:devices].first[:device_id]).to(eq(JSON.parse(response.body)['temp_asset_id']))
      ensure
        Account.current.clear_itam_powered_from_device42!
        stub_public_api
      end
    end
    it('should check availability for loaner item among Device42 devices when the service item is configured with one of the physical subtypes') do
      begin
        Account.current.enable_itam_powered_from_device42!
        stub_private_api
        d42_ci_response = { devices: [ { device_id: 1 }, { device_id: 2 }, { device_id: 3 } ] }
        allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: d42_ci_response.to_json))
        User.first.make_current
        loaner_item = create_service_item(@category.id, item_type: 2, physicalsubtype_id: 1)
        get(:availability, controller_params(id: loaner_item.display_id, from_date: (Time.zone.now.beginning_of_hour + 1.day).iso8601, to_date: (Time.zone.now.beginning_of_hour + 2.days).iso8601, location_id: Cmdb::Location.first.id))
        assert_response(200)
        expect(true).to(eq(JSON.parse(response.body)['availability']))
        expect(d42_ci_response[:devices].first[:device_id]).to(eq(JSON.parse(response.body)['temp_asset_id']))
      ensure
        Account.current.clear_itam_powered_from_device42!
        stub_public_api
      end
    end
    it('should check availability for loaner item among Device42 devices when the service item is configured with a hardware model') do
      begin
        Account.current.enable_itam_powered_from_device42!
        stub_private_api
        d42_ci_response = { devices: [ { device_id: 1 }, { device_id: 2 }, { device_id: 3 } ] }
        allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: d42_ci_response.to_json))
        User.first.make_current
        loaner_item = create_service_item(@category.id, item_type: 2, hardware_model_id: rand(10))
        get(:availability, controller_params(id: loaner_item.display_id, from_date: (Time.zone.now.beginning_of_hour + 1.day).iso8601, to_date: (Time.zone.now.beginning_of_hour + 2.days).iso8601, location_id: Cmdb::Location.first.id))
        assert_response(200)
        expect(true).to(eq(JSON.parse(response.body)['availability']))
        expect(d42_ci_response[:devices].first[:device_id]).to(eq(JSON.parse(response.body)['temp_asset_id']))
      ensure
        Account.current.clear_itam_powered_from_device42!
        stub_public_api
      end
    end
    it('should return availability as false when no type or physical subtypes or hardware model is configured') do
      begin
        Account.current.enable_itam_powered_from_device42!
        stub_private_api
        d42_ci_response = { devices: [ { device_id: 1 }, { device_id: 2 }, { device_id: 3 } ] }
        allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: d42_ci_response.to_json))
        User.first.make_current
        loaner_item = create_service_item(@category.id, item_type: 2)
        get(:availability, controller_params(id: loaner_item.display_id, from_date: (Time.zone.now.beginning_of_hour + 1.day).iso8601, to_date: (Time.zone.now.beginning_of_hour + 2.days).iso8601, location_id: Cmdb::Location.first.id))
        assert_response(200)
        expect(false).to(eq(JSON.parse(response.body)['availability']))
      ensure
        Account.current.clear_itam_powered_from_device42!
        stub_public_api
      end
    end
    it("availability for loaner item which is not available") do
      begin
        (stub_private_api
        config_item = create_config_item(:ci_type_id => @account.ci_types.hardware.id, :usage_type => Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.key("loaner"))
        loaner_item = create_service_item(@category.id, :item_type => 2, :ci_type_id => @account.ci_types.hardware.id, :product_id => config_item.product_id)
        create_service_request(:item_id => loaner_item.id)
        @account.cmdb_requests.create(:item => config_item, :requestable => loaner_item.requested_items.first, :from_date => (Time.zone.now.beginning_of_hour + 1.day).iso8601, :to_date => (Time.zone.now.beginning_of_hour + 5.days).iso8601)
        get(:availability, controller_params(:id => loaner_item.display_id, :from_date => (Time.zone.now.beginning_of_hour + 2.days).iso8601, :to_date => (Time.zone.now.beginning_of_hour + 3.days).iso8601))
        assert_response(200)
        expect(false).to(eq(JSON.parse(response.body)["availability"])))
      ensure
        (stub_public_api
        loaner_item.destroy
        config_item.destroy)
      end
    end
    it("availability for loaner item with slots") do
      begin
        (stub_private_api
        config_item = create_config_item(:ci_type_id => @account.ci_types.hardware.id, :usage_type => Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.key("loaner"))
        loaner_item = create_service_item(@category.id, :item_type => 2, :ci_type_id => @account.ci_types.hardware.id, :product_id => config_item.product_id)
        create_service_request(:item_id => loaner_item.id)
        @account.cmdb_requests.create(:item => config_item, :requestable => loaner_item.requested_items.first, :from_date => (Time.zone.now.beginning_of_hour + 1.day).iso8601, :to_date => (Time.zone.now.beginning_of_hour + 3.days).iso8601)
        get(:availability, controller_params(:id => loaner_item.display_id, :from_date => (Time.zone.now.beginning_of_hour + 2.days).iso8601, :to_date => ((Time.zone.now.beginning_of_hour + 2.days) + 10.hours).iso8601))
        assert_response(200)
        expect(true).to(eq(JSON.parse(response.body)["availability"]))
        expect(config_item.id).to(eq(JSON.parse(response.body)["slots"].first["temp_asset_id"])))
      ensure
        (stub_public_api
        loaner_item.destroy
        config_item.destroy)
      end
    end
    it("availability of id") do
      user = User.first
      post(:create, construct_params(:service_item_id => -1, :quantity => 1, :item_id => -1, :email => user.email, :requested_for => user.email))
      assert_response(404)
    end
    it("requester email absent") do
      user = User.first
      post(:create, construct_params(:service_item_id => @permanent_item.display_id, :item_id => @permanent_item.display_id, :quantity => 1, :requested_for => user.email))
      assert_response(400)
      json_body = JSON.parse(response.body)
      expect((json_body["description"] == "Validation failed")).to(be_truthy)
      expect((json_body["errors"][0]["field"] = "requester_email")).to(be_truthy)
      expect((json_body["errors"][0]["code"] = "missing_field")).to(be_truthy)
    end
    it("parent field param correct") do
      user = User.first
      post(:create, construct_params(:item_id => @permanent_item.display_id, :quantity => 1, :email => user.email, :requested_for => user.email))
      assert_response(200)
      expect(JSON.parse(response.body)["service_request"]).to(be_truthy)
    end
    it('Should create service request with description') do
      Account.current.enable_service_request_description!
      user = User.first
      description = Faker::Lorem.characters(number: 10)
      post(:create, construct_params(item_id: @permanent_item.display_id, quantity: 1, email: user.email, requested_for: user.email, description: description))
      assert_response(200)
      expect(JSON.parse(response.body)['service_request']).to(be_truthy)
      expect(JSON.parse(response.body)['service_request']['description']).to eq("<div>#{description}</div>")
    ensure
      Account.current.clear_service_request_description!
    end
    it('Should throw error if utf8 sequence throws error while raising service request with description') do
      allow_any_instance_of(Account).to receive(:service_request_description?).and_return(true)
      user = User.first
      description = Faker::Lorem.characters(number: 10)
      allow_any_instance_of(Utils::Utf8::SequenceValidation).to(receive(:validate?).and_return(false))
      allow_any_instance_of(Utils::Utf8::SequenceValidation).to(receive(:error).and_return('invalid byte sequence in description'))
      post(:create, construct_params(item_id: @permanent_item.display_id, quantity: 1, email: user.email, requested_for: user.email, description: description))
      assert_response(400)
      expect(JSON.parse(response.body)['errors'].first).to eq({'field': 'utf8_invalid_sequences', 'message': 'invalid byte sequence in description', 'code': 'invalid_value'}.with_indifferent_access)
    end
    def create_child_params(display_id)
      { :item_id => @permanent_item.display_id, :quantity => 1, :email => User.first.email, :parent_ticket_id => display_id }
    end

    def create_ws_child_params(display_id, ws_id)
      @ws_category = create_service_category(nil, workspace_id: ws_id)
      @ws_item = create_service_item(@ws_category.id, item_type: 1, attachment_visibility: true, workspace_id: ws_id)
      { item_id: @permanent_item.display_id, quantity: 1, email: User.first.email, parent_ticket_id: display_id }
    end

    it("create child ticket") do
      ticket = create_service_request
      post(:create, construct_params(create_child_params(ticket.display_id)))
      assert_response(200)
      expect(JSON.parse(response.body)["service_request"]).to(be_truthy)
    end

    it('should not allow creation of child ticket on parents tickets where user does not have permission') do
      allow_any_instance_of(User).to(receive(:has_ticket_permission?).and_return(false))
      ticket = create_service_request
      post(:create, construct_params(create_child_params(ticket.display_id)))
      assert_response(404)
    end

    it("allow create child ticket with approval business rules") do
      begin
        (allow_any_instance_of(Account).to(receive(:br_system_action_enabled?).and_return(true))
        ticket = create_service_request
        create_service_request_approval(:approvable => ticket, :member_id => @test_agent.id, :status => Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        stub_private_api
        br_create_options = { :module_type => 1, :rule_data => ({ :form_type => 3, :user_type => 1, :action_data => ({ :action => ([{ :name => ([BusinessRules::Constants::ADD_CHILD_TICKET]), :property => "show" }]) }), :condition_data => ({ :all => nil }) }) }
        rule = create_business_rule(br_create_options)
        post(:create, construct_params(create_child_params(ticket.display_id)))
        assert_response(200))
      ensure

        rule.destroy
        ticket.destroy
        stub_public_api
      end
    end
    it("restrict create child ticket with ui approval business rules") do
      begin
        (allow_any_instance_of(Account).to(receive(:br_system_action_enabled?).and_return(true))
        ticket = create_service_request
        create_service_request_approval(:approvable => ticket, :member_id => @test_agent.id, :status => Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        stub_public_api
        br_create_options = { :module_type => 1, :rule_type => BusinessRules::Constants::RULE_TYPE[:client_side], :rule_data => ({ :form_type => 3, :user_type => 1, :action_data => ({ :action => ([{ :name => ([BusinessRules::Constants::ADD_CHILD_TICKET]), :property => "show" }]) }), :condition_data => ({ :all => nil }) }) }
        rule = create_business_rule(br_create_options)
        post(:create, construct_params(create_child_params(ticket.display_id)))
        assert_response(422))
      ensure

        rule.destroy
        ticket.destroy
      end
    end
    it("restrict create child ticket with approval business rules") do
      begin
        allow_any_instance_of(Account).to(receive(:br_system_action_enabled?).and_return(true))
        ticket = create_service_request
        create_service_request_approval(approvable: ticket, member_id: @test_agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        stub_private_api
        br_create_options = { module_type: 1, flags: 13, rule_data: { form_type: 3, user_type: 1, rule_type: 3, action_data: { action: [{ name: [BusinessRules::Constants::ADD_CHILD_TICKET], property: 'disable' }] }, condition_data: { all: nil } } }
        rule = create_business_rule(br_create_options)
        post(:create, construct_params(create_child_params(ticket.display_id)))
        assert_response(400)
      ensure

        rule.destroy
        ticket.destroy
        stub_public_api
      end
    end
    it("create child parent deleted") do
      ticket = create_service_request
      ticket.deleted = true
      ticket.save!
      post(:create, construct_params(create_child_params(ticket.display_id)))
      assert_response(404)
      match_json(request_error_pattern(:invalid_id, :id => ticket.display_id))
    end

    describe 'parent_child_enhancement scenarios' do
      before(:each) do
        @workspace = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, primary: true)

        allow_any_instance_of(Helpdesk::Ticket).to receive(:set_ticket_type).and_return(true)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
      end

      it('create child for parent INC') do
        allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
        allow_any_instance_of(User).to(receive(:has_ticket_permission?).and_return(true))
        ticket = create_ticket(ticket_type: 'Incident')
        post(:create, construct_params(create_ws_child_params(ticket.display_id, @workspace.display_id)))
        assert_response(200)
      end

      it('allow create child for closed parent INC') do
        allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
        allow_any_instance_of(User).to(receive(:has_ticket_permission?).and_return(true))
        ticket = create_ticket(ticket_type: 'Incident', status: 5)
        post(:create, construct_params(create_ws_child_params(ticket.display_id, @workspace.display_id)))
        assert_response(200)
      end

      it('do not allow create child for closed parent SR') do
        ticket = create_service_request
        ticket.status = 5
        ticket.save!
        post(:create, construct_params(create_ws_child_params(ticket.display_id, @workspace.display_id)))
        assert_response(404)
      end

      it('do not allow create child for deleted parent SR') do
        ticket = create_service_request
        ticket.destroy!
        post(:create, construct_params(create_ws_child_params(ticket.display_id, @workspace.display_id)))
        assert_response(404)
      end

      it('create child for parent INC - when creating user has edit ticket privilege') do
        allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
        allow_any_instance_of(User).to(receive(:has_ticket_permission?).and_return(true))
        allow_any_instance_of(User).to(receive(:edit_ticket_properties).and_return(true))
        ticket = create_ticket(ticket_type: 'Incident')
        post(:create, construct_params(create_ws_child_params(ticket.display_id, @workspace.display_id)))
        assert_response(200)
      end

      it('create child for parent INC - when creating user has no edit ticket privilege') do
        @test_agent.make_current
        login_as(@test_agent)
        allow_any_instance_of(User).to(receive(:has_ticket_permission?).and_return(true))
        allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
        allow_any_instance_of(User).to(receive(:edit_ticket_properties).and_return(false))
        ticket = create_ticket(ticket_type: 'Incident')
        post(:create, construct_params(create_ws_child_params(ticket.display_id, @workspace.display_id)))
        assert_response(403)
      end

      it('in multi ws create child for parent INC - when creating user has no edit ticket privilege') do
        @test_agent.make_current
        create_workspace
        login_as(@test_agent)
        allow_any_instance_of(User).to(receive(:has_ticket_permission?).and_return(true))
        allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
        allow_any_instance_of(User).to(receive(:edit_ticket_properties).and_return(false))
        ticket = create_service_request
        post(:create, construct_params(create_ws_child_params(ticket.display_id, @workspace.display_id)))
        assert_response(403)
      end

      it('create child for parent SR- when creating user has edit ticket privilege') do
        allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
        allow_any_instance_of(User).to(receive(:has_ticket_permission?).and_return(true))
        allow_any_instance_of(User).to(receive(:edit_ticket_properties).and_return(true))
        ticket = create_service_request
        post(:create, construct_params(create_ws_child_params(ticket.display_id, @workspace.display_id)))
        assert_response(200)
      end

      it('create child for parent SR- when creating user has no edit ticket privilege') do
        @test_agent.make_current
        login_as(@test_agent)
        allow_any_instance_of(User).to(receive(:has_ticket_permission?).and_return(true))
        allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
        allow_any_instance_of(User).to(receive(:edit_ticket_properties).and_return(false))
        ticket = create_service_request
        post(:create, construct_params(create_ws_child_params(ticket.display_id, @workspace.display_id)))
        assert_response(403)
      end

      it('in multi ws create child for parent SR- when creating user has no edit ticket privilege') do
        @test_agent.make_current
        create_workspace
        login_as(@test_agent)
        allow_any_instance_of(User).to(receive(:has_ticket_permission?).and_return(true))
        allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
        allow_any_instance_of(User).to(receive(:edit_ticket_properties).and_return(false))
        ticket = create_service_request
        post(:create, construct_params(create_ws_child_params(ticket.display_id, @workspace.display_id)))
        assert_response(403)
      end

    end

    it("create child parent invalid id") do
      post(:create, construct_params(:item_id => @permanent_item.display_id, :quantity => 1, :email => User.first.email, :parent_ticket_id => "-1"))
      assert_response(404)
      match_json(request_error_pattern(:invalid_id, :id => "-1"))
    end

    it("create child parent ticket is child") do
      parent_ticket = create_service_request
      child_ticket = create_service_request
      parent_ticket.minor_tickets_association.build(:minor_ticket_id => child_ticket.id).save
      post(:create, construct_params(create_child_params(child_ticket.display_id)))
      assert_response(422)
      match_json([bad_request_error_pattern("parent_ticket", "Nesting of a child ticket under another child ticket is not allowed", :code => "unprocessible_entity")])
    end
    it("create child item enabled create child") do
      ticket = create_service_request
      item = create_service_item_with_additional_items(@category.id, true)
      additional_id = item.item_mappings.first.additional_item_id
      post(:create, construct_params(create_child_params(ticket.display_id).merge!(:item_id => item.display_id, :child_items => ([{ "service_item_id" => additional_id }]))))
      assert_response(422)
      match_json([bad_request_error_pattern("item_id", "Service item that creates separate service requests for child items can't be associated to a parent ticket. Please uncheck 'create child service request' checkbox from the service item.", :code => "unprocessible_entity")])
    end
    it("create child parent has approval") do
      ticket = create_service_request
      approval = create_service_request_approval(:approvable => ticket, :member_id => @test_agent.id, :status => Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      post(:create, construct_params(create_child_params(ticket.display_id)))
      assert_response(422)
      match_json([bad_request_error_pattern("parent_ticket", "Adding a child service request is not allowed when an approval is in progress or the parent ticket is already approved", :code => "unprocessible_entity")])
    end
    it("parent field param invalid") do
      user = User.first
      post(:create, construct_params(:item_id => @permanent_item.display_id, :quantity => 1, :email => user.email, :requested_for => user.email, :invalid_param => "invalid"))
      assert_response(400)
      json_body = JSON.parse(response.body)
      expect((json_body["description"] == "Validation failed")).to(be_truthy)
      expect((json_body["errors"][0]["field"] = "invalid_param")).to(be_truthy)
      expect((json_body["errors"][0]["message"] = "Unexpected/invalid field in request")).to(be_truthy)
    end
    it("correct child ids correct") do
      user = User.first
      mandatory_additional_item_mapping = @item_with_additional.item_mappings.first
      post(:create, construct_params(:item_id => @item_with_additional.display_id, :quantity => 1, :email => user.email, :requested_for => user.email, :child_items => ([{ :service_item_id => mandatory_additional_item_mapping.additional_item_id }])))
      assert_response(200)
    end
    it("correct child ids correct with requester email") do
      user = Account.current.users.contacts.first
      mandatory_additional_item_mapping = @item_with_additional.item_mappings.first
      post(:create, construct_params(:item_id => @item_with_additional.display_id, :quantity => 1, :email => user.email, :requested_for => user.email, :child_items => ([{ :service_item_id => mandatory_additional_item_mapping.additional_item_id }])))
      assert_response(200)
    end
    it("correct child ids invalid") do
      user = User.first
      post(:create, construct_params(:quantity => 1, :item_id => @item_with_additional.display_id, :email => user.email, :requested_for => user.email, :child_items => ([{ :service_item_id => 9999 }])))
      assert_response(400)
      json_body = JSON.parse(response.body)
      expect((json_body["description"] == "Validation failed")).to(be_truthy)
      expect((json_body["errors"].count == 2)).to(be_truthy)
      expect((json_body["errors"][0]["message"] == I18n.t("catalog.service_request.not_an_additional_item"))).to(be_truthy)
      expect((json_body["errors"][1]["message"] == I18n.t("catalog.service_request.mandatory_additional_item"))).to(be_truthy)
    end
    it("create service request with dynamic fields") do
      user = User.first
      req_data = get_ds_req_item_data_param(@item_with_dynamic_fields.fields.first)
      req_data_clone = req_data.clone
      custom_fields_hash = Hash.new
      custom_fields_hash["custom_fields"] = {}
      custom_fields_hash["custom_fields"] = custom_fields_hash["custom_fields"].merge(req_data)
      post(:create, construct_params(custom_fields_hash.merge(:quantity => 1, :item_id => @item_with_dynamic_fields.display_id, :email => user.email, :requested_for => user.email)))
      assert_response(200)
    end
    it("create service request with nested fields") do
      user = User.first
      req_data = get_nested_field_data_param(@item_with_nested_fields.fields.first)
      custom_fields_hash = Hash.new
      custom_fields_hash["custom_fields"] = {}
      custom_fields_hash["custom_fields"] = custom_fields_hash["custom_fields"].merge(req_data)
      post(:create, construct_params(custom_fields_hash.merge(:quantity => 1, :item_id => @item_with_nested_fields.display_id, :email => user.email, :requested_for => user.email)))
      assert_response(200)
    end
    it("create service request with mandatory nested fields") do
      user = User.first
      req_data = get_nested_field_data_param(@item_with_mandatory_nested_fields.fields.first)
      custom_fields_hash = Hash.new
      custom_fields_hash["custom_fields"] = {}
      custom_fields_hash["custom_fields"] = custom_fields_hash["custom_fields"].merge(req_data)
      post(:create, construct_params(custom_fields_hash.merge(:quantity => 1, :item_id => @item_with_mandatory_nested_fields.display_id, :email => user.email, :requested_for => user.email)))
      assert_response(200)
    end
    it("parent field invalid key") do
      user = User.first
      req_data = get_ds_req_item_data_param(@item_with_dynamic_fields.fields.first)
      custom_fields_hash = Hash.new
      custom_fields_hash["custom_fields"] = {}
      req_data["Fake_field_name"] = 9999
      custom_fields_hash["custom_fields"] = custom_fields_hash["custom_fields"].merge(req_data)
      post(:create, construct_params(custom_fields_hash.merge(:quantity => 1, :item_id => @item_with_dynamic_fields.display_id, :email => user.email, :requested_for => user.email)))
      assert_response(400)
      json_body = JSON.parse(response.body)
      expect((json_body['description'] == 'Validation failed')).to(be_truthy)
      expect((json_body['errors'][0]['field'] == 'Fake_field_name_1')).to(be_truthy)
      expect((json_body['errors'][0]['message'] == 'Unexpected/invalid field in request')).to(be_truthy)
    end
    it("parent field type required absent") do
      user = User.first
      post(:create, construct_params(:quantity => 1, :item_id => @item_with_dynamic_fields.display_id, :email => user.email, :requested_for => user.email))
      assert_response(400)
      json_body = JSON.parse(response.body)
      expect((json_body["description"] == "Validation failed")).to(be_truthy)
      expect(json_body["errors"][0]["code"].include?("missing_field")).to(eq(true))
    end
    it("parent field type invalid") do
      user = User.first
      req_data = get_ds_req_item_data_param(@item_with_dynamic_fields.fields.first)
      if @item_with_dynamic_fields.fields.first.type_as_token.include?("checkbox") then
        req_data[req_data.keys[0]] = "fake"
      else
        req_data[req_data.keys[0]] = false
      end
      post(:create, construct_params(req_data.merge(:quantity => 1, :item_id => @item_with_dynamic_fields.display_id, :email => user.email, :requested_for => user.email)))
      assert_response(400)
      json_body = JSON.parse(response.body)
      expect((json_body["description"] == "Validation failed")).to(be_truthy)
    end
    it("error order placed") do
      user = User.first
      post(:create, construct_params(:quantity => 1, :item_id => @loaner_item.display_id, :email => user.email, :requested_for => user.email))
      json_body = JSON.parse(response.body)
      expect((json_body["description"] == "Validation failed")).to(be_truthy)
    end
    it("create service request with multiselect dropdown field") do
      req_data = get_multiselect_drodpown_data_param(@item_with_multiselect_dropdown_field.fields.first)
      req_data_clone = req_data.clone
      custom_fields_hash = Hash.new
      custom_fields_hash["custom_fields"] = {}
      custom_fields_hash["custom_fields"].merge!(req_data)
      post(:create, construct_params(custom_fields_hash.merge(:quantity => 1, :item_id => @item_with_multiselect_dropdown_field.display_id, :email => @test_agent.email, :requested_for => @test_agent.email)))
      assert_response(200)
    end
    it("create service request with multiselect lookup field") do
      req_data = get_multiselect_lookup_field_data_param(@item_with_multiselect_lookup_field.fields)
      req_data_clone = req_data.clone
      custom_fields_hash = Hash.new
      custom_fields_hash["custom_fields"] = {}
      custom_fields_hash["custom_fields"].merge!(req_data)
      post(:create, construct_params(custom_fields_hash.merge(:quantity => 1, :item_id => @item_with_multiselect_lookup_field.display_id, :email => @test_agent.email, :requested_for => @test_agent.email)))
      assert_response(200)
    end
    it("create service request with requester label custom field") do
      item = create_service_item_with_custom_fields(@category.id, :label_value => ([:requester, :agent, :asset]))
      custom_fields_hash = { :custom_fields => ({ :requester => 123, :agent => 456.78, :asset => true }) }
      post(:create, construct_params(custom_fields_hash.merge(:quantity => 1, :item_id => item.display_id, :email => @test_agent.email, :requested_for => @test_agent.email)))
      assert_response(200)
    end
    it("create service request with custom fields placeholder in subject public api") do
      item = create_service_item_with_custom_fields(@category.id, :label_value => ([:number, :decimal, :checkbox]))
      configs = (item.configs or {})
      configs["subject"] = "{{item.name}} {{custom_field.cf_number}} {{custom_field.cf_checkbox}}"
      item.update(:configs => configs)
      custom_fields_hash = { :custom_fields => ({ :number => 123, :decimal => 456.78, :checkbox => true }) }
      post(:create, construct_params(custom_fields_hash.merge(:quantity => 1, :item_id => item.display_id, :email => @test_agent.email, :requested_for => @test_agent.email)))
      assert_response(200)
      expect("#{item.name} 123 Yes").to(eq(JSON.parse(response.body)["service_request"]["subject"]))
    end
    it("create service request with custom fields sent as form data") do
      @custom_field_item = create_service_item_with_custom_fields(@category.id, :label_value => ([:number, :decimal, :checkbox]))
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      req_data = { :number => "12345", :decimal => "12345678.90", :checkbox => "true" }
      custom_fields_hash = Hash.new
      custom_fields_hash["custom_fields"] = {}
      custom_fields_hash["custom_fields"].merge!(req_data)
      post(:create, construct_params(custom_fields_hash.merge(:email => @test_agent.email, :quantity => "1", :item_id => @custom_field_item.id)))
      assert_response(200)
    end
    it("create service request with invalid field values sent as form data") do
      @custom_field_item = create_service_item_with_custom_fields(@category.id, :label_value => ([:number, :decimal, :checkbox]))
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      req_data = { :number => Faker::Number.number(digits: 6), :decimal => Faker::Number.decimal(l_digits: 6), :checkbox => Faker::Lorem.characters(number: 6) }
      custom_fields_hash = Hash.new
      custom_fields_hash["custom_fields"] = {}
      custom_fields_hash["custom_fields"].merge!(req_data)
      post(:create, construct_params(custom_fields_hash.merge(:email => @test_agent.email, :quantity => "1", :item_id => @custom_field_item.id)))
      assert_response(400)
      match_json([bad_request_error_pattern("checkbox", :datatype_mismatch, :expected_data_type => :Boolean)])
    end
    it("create service request with attachments") do
      attachment_name = "attachment.txt"
      file = fixture_file_upload(attachment_name, "plain/text", :binary)
      allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      post(:create, construct_params(:attachments => ([file]), :email => @test_agent.email, :quantity => "1", :item_id => @attachment_item.id))

      assert_response(200)
      expect(attachment_name).to(eq(JSON.parse(response.body)["service_request"]["attachments"][0]["name"]))
    end
    it("create service request with invalid attachments extension") do
      begin
        (whitelist_attachment_extension([".pdf"])
        attachment_name = "attachment.txt"
        file = fixture_file_upload(attachment_name, "plain/text", :binary)
        allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
        @request.env["CONTENT_TYPE"] = "multipart/form-data"
        post(:create, construct_params(:attachments => ([file]), :email => @test_agent.email, :quantity => "1", :item_id => @attachment_item.id))
        assert_response(400)
        match_json([bad_request_error_pattern("service_request", "Attachments is invalid", :code => :invalid_value)]))
      ensure
        clear_whitelist_attachment_extension

      end
    end
    it("create service request with valid attachments extension") do
      begin
        (whitelist_attachment_extension([".txt"])
        attachment_name = "attachment.txt"
        file = fixture_file_upload(attachment_name, "plain/text", :binary)
        allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
        @request.env["CONTENT_TYPE"] = "multipart/form-data"
        post(:create, construct_params(:attachments => ([file]), :email => @test_agent.email, :quantity => "1", :item_id => @attachment_item.id))
        puts("response - #{response}")
        assert_response(200)
        expect(attachment_name).to(eq(JSON.parse(response.body)["service_request"]["attachments"][0]["name"])))
      ensure
        clear_whitelist_attachment_extension

      end
    end
    it("create service request with multiple attachments") do
      attachment1_name = "attachment.txt"
      attachment2_name = "image33kb.jpg"
      file = fixture_file_upload("/#{attachment1_name}", "plain/text", :binary)
      file1 = fixture_file_upload("/#{attachment2_name}", "image/jpg")
      allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      post(:create, construct_params(:attachments => ([file, file1]), :email => @test_agent.email, :quantity => "1", :item_id => @attachment_item.id))

      assert_response(200)
      expect(attachment1_name).to(eq(JSON.parse(response.body)["service_request"]["attachments"][0]["name"]))
      expect(attachment2_name).to(eq(JSON.parse(response.body)["service_request"]["attachments"][1]["name"]))
    end
    it("create with invalid attachment type") do
      post(:create, construct_params(:attachments => "test", :email => @test_agent.email, :quantity => "1", :item_id => @attachment_item.id))
      assert_response(400)
      match_json([bad_request_error_pattern("attachments", :datatype_mismatch, :expected_data_type => (Array), :given_data_type => (String), :prepend_msg => :input_received)])
    end
    it("attachment invalid size create") do
      allow_any_instance_of(Rack::Test::UploadedFile).to(receive(:size).and_return(200000000))
      file = fixture_file_upload("/attachment.txt", "plain/text", :binary)
      allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
      post(:create, construct_params(:attachments => ([file]), :email => @test_agent.email, :quantity => "1", :item_id => @attachment_item.id))
      assert_response(200)
    end
    it("create invalid quantity type") do
      post(:create, construct_params(:email => @test_agent.email, :quantity => "abcd", :item_id => @permanent_item.id))
      assert_response(400)
      match_json([bad_request_error_pattern("quantity", :datatype_mismatch, :expected_data_type => "Positive Integer")])
    end
    it("create invalid quantity negative value") do
      post(:create, construct_params(:email => @test_agent.email, :quantity => "-1", :item_id => @permanent_item.id))
      assert_response(400)
      match_json([bad_request_error_pattern("quantity", :datatype_mismatch, :expected_data_type => "Positive Integer")])
    end
    it("unmandate custom field using business rule") do
      new_br_item = create_service_item(@category.id, :item_type => 1)
      bundle_br_item = create_service_item_with_custom_fields(@category.id, :required => true, :label_value => ([:br_number, :br_decimal, :br_checkbox]))
      number_field = bundle_br_item.fields.detect { |f| f.label.eql?("br_number") }
      decimal_field = bundle_br_item.fields.detect { |f| f.label.eql?("br_decimal") }
      checkbox_field = bundle_br_item.fields.detect { |f| f.label.eql?("br_checkbox") }
      make_item_as_bundle_item(new_br_item, bundle_br_item)
      br_create_options = { :module_type => 2, :item_id => bundle_br_item.id, :rule_data => ({ :form_type => 3, :user_type => 3, :action_data => ({ :action => ([{ :name => ([number_field.name, decimal_field.name, checkbox_field.name]), :property => "unmandate" }]) }), :condition_data => ({ :all => nil }) }) }
      rule = create_business_rule(br_create_options)
      post(:create, construct_params(:email => @test_agent.email, :quantity => "1", :item_id => new_br_item.id, :child_items => ([{ :service_item_id => bundle_br_item.id, :quantity => "1" }])))
      assert_response(200)
      expect(JSON.parse(response.body).key?("service_request")).to(eq(true))
      bundle_br_item.destroy
      new_br_item.destroy
      rule.destroy
    end
    it("mandate custom field using business rule") do
      new_br_item = create_service_item_with_custom_fields(@category.id, :label_value => ([:br_number, :br_decimal, :br_checkbox]))
      number_field = new_br_item.fields.detect { |f| f.label.eql?("br_number") }
      br_create_options = { :module_type => 2, :item_id => new_br_item.id, :rule_data => ({ :form_type => 3, :user_type => 3, :action_data => ({ :action => ([{ :name => ([number_field.name]), :property => "mandate" }]) }), :condition_data => ({ :all => nil }) }) }
      rule = create_business_rule(br_create_options)
      post(:create, construct_params(:email => @test_agent.email, :quantity => "1", :item_id => new_br_item.id))
      assert_response(400)
      expect(response.body.match(/Business Rules Violated/).present?).to(eq(true))
      new_br_item.destroy
      rule.destroy
    end
    it("unmandate bundle item using business rule") do
      new_br_item = create_service_item(@category.id, :item_type => 1)
      bundle_br_item = create_service_item(@category.id, :item_type => 1)
      make_item_as_bundle_item(new_br_item, bundle_br_item, true)
      br_create_options = { :module_type => 2, :item_id => new_br_item.id, :rule_data => ({ :form_type => 3, :user_type => 3, :action_data => ({ :action => ([{ :name => (["bundleitem_#{bundle_br_item.id}"]), :property => "unmandate" }]) }), :condition_data => ({ :all => nil }) }) }
      rule = create_business_rule(br_create_options)
      post(:create, construct_params(:email => @test_agent.email, :quantity => "1", :item_id => new_br_item.id))
      assert_response(200)
      expect(JSON.parse(response.body).key?("service_request")).to(eq(true))
      bundle_br_item.destroy
      new_br_item.destroy
      rule.destroy
    end
    it("create with invalid requester") do
      begin
        (user = User.first
        requested_for_email = Faker::Internet.email
        department_id = @account.departments.first.id
        service_item = create_service_item(@category.id, :item_type => 1, :requested_for => { :conditions => [{ :name => :department_id, :operator => :is, :value => department_id.to_s, :display_name => :Development }].to_json, :data_source => LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users].to_s, :override_config => false, :api_config => ({}) }.to_json)
        post(:create, construct_params(:item_id => service_item.display_id, :quantity => 1, :email => user.email, :requested_for => Faker::Internet.email))
        assert_response(400))
      end
    end
    ["agent", "requester"].each do |user|
      REQUESTER_SCOPE_CASES.each do |condition, value|
        define_method("test_create_service_request_with_#{condition}_custom_fields_present_for_#{user}") do
          item = create_service_item_with_custom_fields(@category.id, :label_value => ([:number, :decimal, :checkbox]), :required => value[:required], :visible_in_portal => value[:visible_in_portal])
          handle_custom_fields_present_case(:user => user, :item => item, :field_type => :custom_fields)
        end
        define_method("test_create_service_request_with_#{condition}_custom_fields_absent_for_#{user}") do
          item = create_service_item_with_custom_fields(@category.id, :label_value => ([:number, :decimal, :checkbox]), :required => value[:required], :visible_in_portal => value[:visible_in_portal])
          handle_custom_fields_absent_case(:user => user, :item_id => item.display_id, :mandatory_field => value[:required])
        end
        define_method("test_create_service_request_with_#{condition}_dynamic_fields_present_for_#{user}") do
          item = create_service_item_with_dynamic_section(@category.id, :required => value[:required], :visible_in_portal => value[:visible_in_portal])
          handle_custom_fields_present_case(:user => user, :item => item, :field_type => :dynamic_section)
        end
        define_method("test_create_service_request_with_#{condition}_dynamic_fields_absent_for_#{user}") do
          item = create_service_item_with_dynamic_section(@category.id, :required => value[:required], :visible_in_portal => value[:visible_in_portal])
          handle_custom_fields_absent_case(:user => user, :item_id => item.display_id, :mandatory_field => value[:required])
        end
      end
    end
    it("create service request private api") do
      begin
        stub_private_api
        user = User.first
        post(:create, construct_params(:item_id => @permanent_item.display_id, :quantity => 1, :email => user.email, :requested_for => user.email))
        assert_response(200)
        expect(response.body).to match_json_expression(private_place_request_pattern(@account.tickets.last))
      ensure
        stub_public_api
      end
    end
    it("create service request with bundle child field not visible in support portal private api") do
      stub_private_api
      user = add_new_user(Account.current)
      parent_item = create_service_item(@category.id, :item_type => 1)
      child_item = create_service_item_with_custom_fields(@category.id, :required => true, :visible_in_portal => false, :label_value => ([:number, :decimal, :checkbox]))
      make_item_as_bundle_item(parent_item, child_item, true)
      custom_fields_hash = { :number => 123, :decimal => 456.78, :checkbox => true }
      post(:create, construct_params(:item_id => parent_item.display_id, :quantity => 1, :email => user.email, :requested_for => user.email, :child_items => ([{ :service_item_id => child_item.id, :custom_fields => custom_fields_hash }])))
      assert_response(200)
    end
    it("create service request with bundle child not visible to requester private api") do
      begin
        (stub_private_api
        user = add_new_user(Account.current)
        item = create_service_item_with_additional_items(@category.id)
        mandatory_additional_item_mapping = item.item_mappings.first
        first_child = item.additional_items.first
        first_child.update(:group_visibility => Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], :requester_group_visibilities => ({ :group_id => Account.current.requester_groups.sample.id }))
        post(:create, construct_params(:item_id => item.display_id, :quantity => 1, :email => user.email, :requested_for => user.email, :child_items => ([{ :service_item_id => mandatory_additional_item_mapping.additional_item_id }])))
        assert_response(200)
        expect(JSON.parse(response.body)["service_request"]["id"]).to(eq(Account.current.tickets.last.display_id))
        expect(item.additional_items.size).to(eq(Account.current.tickets.last.requested_items_count)))
      ensure
        stub_public_api
      end
    end
    it("create service request with bundle child not visible to agent private api") do
      begin
        stub_private_api
        user = add_test_agent(Account.current)
        item = create_service_item_with_additional_items(@category.id)
        mandatory_additional_item_mapping = item.item_mappings.first
        first_child = item.additional_items.first
        first_child.update(agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: ({ group_id: Account.current.groups.sample.id }))
        post(:create, construct_params(:item_id => item.display_id, :quantity => 1, :email => user.email, :requested_for => user.email, :child_items => ([{ :service_item_id => mandatory_additional_item_mapping.additional_item_id }])))
        assert_response(200)
        expect(JSON.parse(response.body)["service_request"]["id"]).to(eq(Account.current.tickets.last.display_id))
        expect(2).to(eq(Account.current.tickets.last.requested_items_count))
      ensure
        stub_public_api
      end
    end
    it("create service request with bundle mandatory child not visible to current agent private api") do
      begin
        stub_private_api
        user = add_test_agent(Account.current, role: Account.current.roles.find_by(name: 'IT Agent').id)
        login_as(user)
        item = create_service_item_with_additional_items(@category.id)
        first_child = item.additional_items.first
        first_child.update(agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: ({ group_id: Account.current.groups.sample.id }))
        post(:create, construct_params(:item_id => item.display_id, :quantity => 1, :email => user.email, :requested_for => user.email))
        assert_response(200)
        expect(JSON.parse(response.body)["service_request"]["id"]).to(eq(Account.current.tickets.last.display_id))
        expect(1).to(eq(Account.current.tickets.last.requested_items_count))
      ensure
        stub_public_api
      end
    end
    it("create service request with attachments private api") do
      begin
        stub_private_api
        allow_any_instance_of(Account).to receive(:itsm_sr_item_attachment?).and_return(true)
        user = User.first
        attachment = build_attachment
        post(:create, construct_params(item_id: @permanent_item.display_id, quantity: 1, email: user.email, requested_for: user.email, attachments: ([attachment.id])))
        assert_response(200)
        service_request_id = JSON.parse(response.body)['service_request']['id']
        service_request = @account.service_requests.where(display_id: service_request_id).last
        expect(service_request.requested_catalog_items.first.default_attachments).not_to be_empty
      ensure
        stub_public_api
      end
    end
    it("create service request with cc emails private api") do
      begin
        stub_private_api
        user = User.first
        post(:create, construct_params(:item_id => @permanent_item.display_id, :quantity => 1, :email => user.email, :requested_for => user.email, :cc_emails => ([@agent.email])))
        assert_response(200)
        expect(@agent.email).to(eq(JSON.parse(response.body)['service_request']['cc_email']['cc_emails'].first))
      ensure
        stub_public_api
      end
    end
    it("create service request with cloud attachments private api") do
      begin
        (stub_private_api
        user = User.first
        post(:create, construct_params(:item_id => @permanent_item.display_id, :quantity => 1, :email => user.email, :requested_for => user.email, :cloud_attachments => ([{ :name => "test1.jpg", :attachment_url => "https://drive.google.com/file/d/test1.jpg", :provider => "google_drive" }])))
        assert_response(200)
        expect(JSON.parse(response.body)["service_request"]).to(be_truthy))
      ensure
        stub_public_api
      end
    end
    it("create service request with cloud attachment id private api") do
      begin
        (stub_private_api
        user = User.first
        cloud_file = @account.cloud_files.create(:url => "https://drive.google.com/file/d/test1.jpg", :filename => "test1.jpg", :application_id => Integrations::Application.find_by(:name => "google_drive").id)
        post(:create, construct_params(:item_id => @permanent_item.display_id, :quantity => 1, :email => user.email, :requested_for => user.email, :cloud_attachments => ([{ :id => cloud_file.id }])))
        assert_response(200)
        expect(JSON.parse(response.body)["service_request"]).to(be_truthy))
      ensure
        stub_public_api
      end
    end
    it('create service request with cloud attachment id private api') do
      begin
        allow(Helpdesk::CloudFile).to receive(:eql?).and_return(true)
        stub_private_api
        cloud_file = @account.cloud_files.create(url: 'https://drive.google.com/file/d/test1.jpg', filename: 'test1.jpg', application_id: Integrations::Application.find_by(name: 'google_drive').id)
        access = cloud_file.accessible?
        expect(access).to(be_falsey)
      ensure
        stub_public_api
      end
    end
    it("create service request with custom fields placeholder in subject") do
      begin
        (stub_private_api
        user = User.first
        item = create_service_item_with_custom_fields(@category.id, :label_value => ([:number, :decimal, :checkbox]))
        configs = (item.configs or {})
        configs["subject"] = "{{item.name}} {{custom_field.cf_number}} {{custom_field.cf_checkbox}}"
        item.update(:configs => configs)
        custom_fields_hash = { :number => 123, :decimal => 456.78, :checkbox => true }
        post(:create, construct_params(:item_id => item.display_id, :quantity => 1, :email => user.email, :requested_for => user.email, :custom_fields => custom_fields_hash))
        assert_response(200)
        expect("#{item.name} 123 Yes").to(eq(JSON.parse(response.body)["service_request"]["subject"])))
      ensure
        stub_public_api
      end
    end
    it("create service request with custom field names conflicting other instance variables") do
      begin
        (stub_private_api
        user = User.first
        item = create_service_item_with_custom_fields(@category.id, :label_value => ([:class, :errors, :params]))
        custom_fields_hash = { :class => 123, :errors => 456.78, :params => true }
        post(:create, construct_params(:item_id => item.display_id, :quantity => 1, :email => user.email, :requested_for => user.email, :custom_fields => custom_fields_hash))
        assert_response(200))
      ensure
        stub_public_api
      end
    end
    it("create service request with custom fields placeholder in subject checkbox false") do
      begin
        (stub_private_api
        user = User.first
        item = create_service_item_with_custom_fields(@category.id, :label_value => ([:number, :decimal, :checkbox]))
        configs = (item.configs or {})
        configs["subject"] = "{{item.name}} {{custom_field.cf_number}} {{custom_field.cf_checkbox}}"
        item.update(:configs => configs)
        custom_fields_hash = { :number => 123, :decimal => 456.78, :checkbox => false }
        post(:create, construct_params(:item_id => item.display_id, :quantity => 1, :email => user.email, :requested_for => user.email, :custom_fields => custom_fields_hash))
        assert_response(200)
        expect("#{item.name} 123 No").to(eq(JSON.parse(response.body)["service_request"]["subject"])))
      ensure
        stub_public_api
      end
    end
    it("create service request with custom fields placeholder in subject checkbox in section") do
      begin
        (stub_private_api
        user = User.first
        item = create_service_item_with_dynamic_section(@category.id, :required => false, :section_field_type => :custom_checkbox)
        checkbox_dynamic_field = item.all_custom_fields.find { |i| i if (i.field_type == "custom_checkbox") }
        dropdown_field = item.fields.first
        configs = (item.configs or {})
        configs["subject"] = "{{item.name}} {{custom_field.cf_#{checkbox_dynamic_field.api_name}}}"
        item.update(:configs => configs)
        custom_fields_hash = { dropdown_field.api_name => dropdown_field.choices.first.value, checkbox_dynamic_field.api_name => true }
        post(:create, construct_params(:item_id => item.display_id, :quantity => 1, :email => user.email, :requested_for => user.email, :custom_fields => custom_fields_hash))
        assert_response(200)
        expect("#{item.name} Yes").to(eq(JSON.parse(response.body)["service_request"]["subject"])))
      ensure
        stub_public_api
      end
    end
    it("create service request with multiple child item ids private api") do
      begin
        (stub_private_api
        user = User.first
        child_items = @item_with_additional.item_mappings.each_with_object([]) do |mapping, c_items|
          (c_items << { "service_item_id" => mapping.additional_item_id })
        end
        post(:create, construct_params(:item_id => @item_with_additional.display_id, :quantity => 1, :email => user.email, :requested_for => user.email, :child_items => child_items))
        assert_response(200))
      ensure
        stub_public_api
      end
    end
    it("create service request with multiple child item ids with create child sr private api") do
      begin
        (stub_private_api
        user = User.first
        item = create_service_item_with_additional_items(@category.id, true)
        child_items = item.item_mappings.each_with_object([]) do |mapping, c_items|
          (c_items << { "service_item_id" => mapping.additional_item_id })
        end
        post(:create, construct_params(:item_id => item.display_id, :quantity => 1, :email => user.email, :requested_for => user.email, :child_items => child_items))
        assert_response(200))
      ensure
        stub_public_api
      end
    end
    it("create service request with multiple child item ids formserv disabled private api") do
      begin
        (stub_private_api
        user = Account.current.users.technicians.first
        item = create_service_item_with_additional_items(@category.id)
        child_items = item.item_mappings.each_with_object([]) do |mapping, c_items|
          (c_items << { "service_item_id" => mapping.additional_item_id })
        end
        post(:create, construct_params(:item_id => item.display_id, :quantity => 1, :email => user.email, :requested_for => user.email, :child_items => child_items))
        assert_response(200))
      ensure
        stub_public_api
      end
    end
    it("create service request with requester multiple child item ids formserv disabled private api") do
      begin
        (stub_private_api
        user = Account.current.users.contacts.first
        item = create_service_item_with_additional_items(@category.id)
        child_items = item.item_mappings.each_with_object([]) do |mapping, c_items|
          (c_items << { "service_item_id" => mapping.additional_item_id })
        end
        post(:create, construct_params(:item_id => item.display_id, :quantity => 1, :email => user.email, :requested_for => user.email, :child_items => child_items))
        assert_response(200))
      ensure
        stub_public_api
      end
    end
    it("create service request with loaner item private api") do
      begin
        (stub_private_api
        user = Account.current.users.first
        post(:create, construct_params(:item_id => @loaner_item.display_id, :quantity => 1, :email => user.email, :requested_for => user.email, :location_id => Account.current.cmdb_locations.first.id, :from_date => (Time.zone.now.beginning_of_hour + 1.day).iso8601, :to_date => (Time.zone.now.beginning_of_hour + 2.days).iso8601))
        assert_response(200)
        expect(JSON.parse(response.body)["service_request"]).to(be_truthy))
      ensure
        stub_public_api
      end
    end
    it("create service request with loaner item private api invalid dates") do
      begin
        (stub_private_api
        user = Account.current.users.first
        post(:create, construct_params(:item_id => @loaner_item.display_id, :quantity => 1, :email => user.email, :requested_for => user.email, :location_id => Account.current.cmdb_locations.first.id, :from_date => (Time.zone.now.beginning_of_hour + 2.days).iso8601, :to_date => (Time.zone.now.beginning_of_hour + 1.day).iso8601))
        assert_response(400)
        json_body = JSON.parse(response.body)
        expect((json_body["description"] == "Validation failed")).to(be_truthy))
      ensure
        stub_public_api
      end
    end
    it("create service request with loaner item private api invalid asset") do
      begin
        (stub_private_api
        user = Account.current.users.first
        post(:create, construct_params(:item_id => @loaner_item.display_id, :quantity => 1, :email => user.email, :requested_for => user.email, :location_id => Account.current.cmdb_locations.first.id, :from_date => (Time.zone.now.beginning_of_hour + 2.days).iso8601, :to_date => (Time.zone.now.beginning_of_hour + 1.day).iso8601, :avail_asset => (Account.current.config_items.last.id + 10000)))
        assert_response(400)
        json_body = JSON.parse(response.body)
        expect((json_body["description"] == "Validation failed")).to(be_truthy))
      ensure
        stub_public_api
      end
    end
    it('create service request with loaner item in D42 enabled account') do
      begin
        Account.current.enable_itam_powered_from_device42!
        Account.current.features.hardware_asset_management.create
        stub_private_api
        device_id = Random.rand(1..99)
        d42_config_items_response = { devices: [{name: 'test-device', device_id: device_id, usage_type: Catalog::ItemConstants::ITEM_TYPE_BY_KEY[2].to_s }], resources: [], assets: [], businessapps: [] }
        allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: d42_config_items_response.to_json))
        user = Account.current.users.first
        post(:create, construct_params(item_id: @loaner_item.display_id, quantity: 1, email: user.email, requested_for: user.email, location_id: Account.current.cmdb_locations.first.id, from_date: (Time.zone.now.beginning_of_hour + 2.days).iso8601, to_date: (Time.zone.now.beginning_of_hour + 3.days).iso8601, avail_asset: device_id))
        assert_response(200)
        expect(@loaner_item.requested_items.first.cmdb_requests.first.item_id).to eq(device_id)
      ensure
        Account.current.clear_itam_powered_from_device42!
        Account.current.features.hardware_asset_management.destroy
        stub_public_api
      end
    end
    it('create service request with loaner item public api') do
      user = Account.current.users.first
      post(:create, construct_params(item_id: @loaner_item.display_id, quantity: 1, email: user.email, requested_for: user.email, from_date: (Time.zone.now.beginning_of_hour + 2.days).iso8601, to_date: (Time.zone.now.beginning_of_hour + 3.days).iso8601))
      assert_response(200)
      expect(JSON.parse(response.body)['service_request']).to(be_truthy)
    end
    it('should throw error while creating service request with permanent item with from adn to date public api') do
      user = Account.current.users.first
      post(:create, construct_params(item_id: @permanent_item.display_id, quantity: 1, email: user.email, requested_for: user.email, from_date: (Time.zone.now.beginning_of_hour + 2.days).iso8601, to_date: (Time.zone.now.beginning_of_hour + 3.days).iso8601))
      assert_response(400)
      json_body = JSON.parse(response.body)
      expect((json_body['description'] == 'Validation failed')).to(be_truthy)
    end
    it("create service request with agent cannot add requester feature") do
      begin
        (stub_private_api
        Account.current.enable_agent_cannot_add_requester!
        user = Account.current.users.first
        post(:create, construct_params(:item_id => @permanent_item.display_id, :quantity => 1, :email => user.email, :requested_for => user.email))
        assert_response(200))
      ensure
        (stub_public_api
        Account.current.clear_agent_cannot_add_requester!)
      end
    end
    it("create service request with agent cannot add requester feature without requester present") do
      begin
        (stub_private_api
        Account.current.enable_agent_cannot_add_requester!
        post(:create, construct_params(:item_id => @permanent_item.display_id, :quantity => 1, :email => "some.random@yopmail.com"))
        assert_response(400))
      ensure
        (stub_public_api
        Account.current.clear_agent_cannot_add_requester!)
      end
    end
    it("create service request with agent cannot add requester feature without requested for present") do
      begin
        (stub_private_api
        Account.current.enable_agent_cannot_add_requester!
        user = Account.current.users.first
        post(:create, construct_params(:item_id => @permanent_item.display_id, :quantity => 1, :email => user.email, :requested_for => "some.random@yopmail.com"))
        assert_response(400))
      ensure
        (stub_public_api
        Account.current.clear_agent_cannot_add_requester!)
      end
    end
    it('Should throw error when a nonexistent requester email is passed and agent_cannot_add_requester is enabled') do
      stub_private_api
      user = User.first
      Account.current.enable_agent_cannot_add_requester!
      post(:create, construct_params(quantity: 1, item_id: @permanent_item.display_id, email: user.email))
      assert_response(200)
      expect(JSON.parse(response.body)['service_request']['ticket_type']).to be_eql('Service Request')
    ensure
      stub_public_api
      Account.current.clear_agent_cannot_add_requester!
    end
    it('gracefully handle the exception when an invalid field with special chars is sent in the req payload') do
      stub_private_api
      user = User.first
      custom_fields_hash = {}
      custom_fields_hash['custom_fields'] = {}
      custom_fields_hash['custom_fields'] = custom_fields_hash['custom_fields'].merge({'bfsd&&f%$%da' => 'Himanshu'})
      post(:create, construct_params(custom_fields_hash.merge(quantity: 1, item_id: @permanent_item.display_id, email: user.email, requested_for: user.email)))
      expect(JSON.parse(response.body)['errors'][0]['message']).to be_eql('Unexpected/invalid field in request')
      assert_response(400)
    ensure
      stub_public_api
    end
    it('Allow creating SR without quantity value, default 1 should be considered') do
      stub_private_api
      user = User.first
      post(:create, construct_params(item_id: @permanent_item.display_id, email: user.email))
      assert_response(200)
      req_item = @account.requested_catalog_items.find_by(item_id: @permanent_item.display_id)
      expect(req_item.quantity).to be_eql(1)
    ensure
      stub_public_api
    end

    it('Should allow subject if passed in public api /place_request') do
      stub_public_api
      user = User.first
      subject = Faker::Lorem.characters(number: 10)
      post(:create, construct_params(item_id: @permanent_item.display_id, quantity: 1, email: user.email, requested_for: user.email, subject: subject))
      assert_response(200)
      expect(JSON.parse(response.body)['service_request']).to(be_truthy)
      expect(JSON.parse(response.body)['service_request']['subject']).to eq(subject)
    end

    it('Should allow service request creation even if subject is not passed') do
      stub_public_api
      user = User.first
      post(:create, construct_params(item_id: @permanent_item.display_id, quantity: 1, email: user.email, requested_for: user.email))
      assert_response(200)
      expect(JSON.parse(response.body)['service_request']).to(be_truthy)
    end

    it('Should not allow subject in service request creation for private api') do
      stub_private_api
      user = User.first
      subject = Faker::Lorem.characters(number: 10)
      post(:create, construct_params(item_id: @permanent_item.display_id, quantity: 1, email: user.email, requested_for: user.email, subject: subject))
      assert_response(400)
      response_body = JSON.parse(response.body)
      expect(response_body['description']).to eq('Validation failed')
      expect(response_body['errors'][0]['field']).to eq('subject')
      expect(response_body['errors'][0]['message']).to eq('Unexpected/invalid field in request')
      expect(response_body['errors'][0]['code']).to eq('invalid_field')
    ensure
      stub_public_api
    end

    it('should create with default subject if the subject passed is empty string in public API') do
      stub_public_api
      user = User.first
      subject = ''
      expected_subject = "Request for #{user.name} : #{@permanent_item.name}"
      post(:create, construct_params(item_id: @permanent_item.display_id, quantity: 1, email: user.email, requested_for: user.email, subject: subject))
      assert_response(200)
      response_body = JSON.parse(response.body)['service_request']
      expect(response_body).to(be_truthy)
      expect(response_body['subject']).not_to eq(subject)
      expect(response_body['subject']).to eq(expected_subject)
    end

    describe '#save_onboarding_progress' do
      before(:each) do
        Config.destroy_nuo_progress!
        Config.clear_cache_for(:nuo_progress)
      end

      context 'when can_save_progress? returns false' do
        it 'should not save onboarding guide progress' do
          allow(controller).to receive(:can_save_progress?).and_return(false)
          user = User.first
          post(:create, construct_params(item_id: @permanent_item.display_id, quantity: 1, email: user.email, requested_for: user.email))
          assert_response(200)
          expect(Config.nuo_progress).to be_nil
        end
      end

      context 'when can_save_progress? returns true with secondary_workspace' do
        it 'should save onboarding guide progress' do
          allow(controller).to receive(:can_save_progress?).and_return(true)
          secondary_workspace = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:hr], state: Workspace::WORKSPACE_STATE[:active]).make_current
          user = User.first
          category = create_service_category(nil, workspace_id: secondary_workspace.display_id)
          item = create_service_item(category.id, {workspace_id: secondary_workspace.display_id})
          post(:create, construct_params(item_id: item.display_id, quantity: 1, email: user.email, requested_for: user.email))
          assert_response(200)
          expect(Config.nuo_progress[:config]['recommended_features']['esm']).to include({'raise_sr' => true})
        ensure
          secondary_workspace&.destroy
        end
      end

      context 'when can_save_progress? returns false with primary workspace' do
        it 'should not save onboarding guide progress' do
          allow(Subscription).to receive(:trial?).and_return(true)
          allow(Account).to receive(:personalized_onboarding?).and_return(true)
          user = User.first
          post(:create, construct_params(item_id: @permanent_item.display_id, quantity: 1, email: user.email, requested_for: user.email))
          assert_response(200)
          expect(Config.nuo_progress).to be_nil
        end
      end
    end

    describe '#index' do
      context 'when item has the frequently filter' do
        it 'sends the frequently used item in last 30 days' do
          stub_private_api
          item_ids = 5.times.map { create_service_item(@category.id) }.map(&:id)
          allow(Catalog::PopularItems).to receive(:ids).and_return(item_ids)
          get(:index, controller_params(filter: 'frequently_requested'))
          response_item_ids = JSON.parse(response.body)['service_items'].map { |item| item['id'] }
          expect(response_item_ids).to match_array(item_ids)
        end

        it 'should not include the item older than one month' do
          stub_private_api
          item = create_service_item(@category.id)
          sr = create_service_request(requester_id: @agent.id)
          requested_catalog_item = create_catalog_requested_item(sr.id, item.id, true)
          requested_catalog_item.created_at = 2.months.ago
          requested_catalog_item.save
          get(:index, controller_params(filter: 'frequently_requested'))
          expect(JSON.parse(response.body)['service_items'].map { |item| item['id'] }).not_to include(item.id)
        end

        it 'send the frequently used item from draft workspace in last 30 days if the agent is a workspace member' do
          @draft_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:draft])
          ws_info = {
            workspace_info: [
              { workspace_id: @draft_workspace.display_id, observer_of: [], member_of: [], roles: [] }
            ]
          }
          draft_ws_member = add_test_esm_agent(@account, ws_info).make_current
          allow(User).to receive(:current).and_return(draft_ws_member)
          draft_category = create_service_category(nil, workspace_id: @draft_workspace.display_id)
          draft_item = create_service_item(draft_category.id, {workspace_id: @draft_workspace.display_id})
          draft_sr = create_service_request(requester_id: draft_ws_member.id)
          requested_catalog_item = create_catalog_requested_item(draft_sr.id, draft_item.id, true)
          requested_catalog_item.save
          get(:index, controller_params(filter: 'frequently_requested'))
          expect(JSON.parse(response.body)['service_items'].map { |item| item['id'] }).to include(draft_item.id)
        end
      end
    end

    context 'Catalog Category Hierarchy with MultiLingual Translations' do
      before(:each) do
        allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
        allow_any_instance_of(Account).to receive(:should_show_category_hierarchy?).and_return(true)
        allow_any_instance_of(Account).to receive(:should_show_hierarchy?).and_return(true)
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
        stub_private_api
        @workspace = Workspace.primary_workspace.make_current
        @category = create_service_category
        @category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
        @category.save!
        2.times { create_child_service_category(parent_id: @category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s) }
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_problems manage_problems edit_problems])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        @multilingual_test_agent = add_test_esm_agent(@account, ws_info)
        @multilingual_test_agent.make_current
        stub_private_api
        @item = create_service_item_with_all_custom_fields(@category.id, { workspace_id: @workspace.display_id })
        @language_entity = create_language_mapping( { workspace_id: @workspace.display_id,
          lang_code: 'fr',
          module_type: 'service_catalog',
          updated_by: @multilingual_test_agent.id
        })
        setup_catalog_translations(@language_entity, @item, @workspace)
      end

      it 'when current user language is nil Account langauage should be set' do
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(false)
        allow(User).to receive(:current).and_return(@multilingual_test_agent)
        allow(@multilingual_test_agent).to receive(:language).and_return(nil)
        get :children, params: { id: @category.id }, format: :json
        assert_response(200)
      end

      it 'Multilingual set based on current user is set case' do
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(false)
        allow(@multilingual_test_agent).to receive(:language).and_return('fr')
        get :children, params: { id: @category.id }, format: :json
        assert_response(200)
      end

      it 'when current user is nil Account langauage should be set' do
        allow(User).to receive(:current).and_return(nil)
        service = ::ServiceObjects::Catalog::FetchCategoryChildrenService.new(@category.id, Catalog::Category, nil, nil, false, false, [], nil)
        service.send(:set_request_locale)
        expect(I18n.locale).to eq(Account.current.language.to_sym)
      end

      it 'when current user is nil & Account langauage is nil then default language should be set' do
        allow(User).to receive(:current).and_return(nil)
        allow(Account).to receive(:current).and_return(nil)
        service = ::ServiceObjects::Catalog::FetchCategoryChildrenService.new(@category.id, Catalog::Category, nil, nil, false, false, [], nil)
        service.send(:set_request_locale)
        expect(I18n.locale).to eq(I18n.default_locale)
      end

    end

    context 'MultiLingual Translations' do

      before(:each) do
        stub_private_api
        @workspace = Workspace.primary_workspace.make_current
        @user = User.first.make_current
        @user.language = 'fr'
        @user.save
        @category = create_service_category(nil, workspace_id: @workspace.display_id )
        @item = create_service_item_with_all_custom_fields(@category.id, { workspace_id: @workspace.display_id })
        @language_entity = create_language_mapping( { workspace_id: @workspace.display_id,
          lang_code: 'fr',
          module_type: 'service_catalog',
          updated_by: @user.id
        })
        setup_catalog_translations(@language_entity, @item, @workspace)
      end

      it 'should translate categories v2 private api' do
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(false)
        get(:categories, controller_params())
        assert_response(200)
        expect(JSON.parse(response.body)['service_categories']).to include(hash_including('name' => @category.translated_name))
      end

      it 'should not translate categories v2 private api if account language is same as user language' do
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(false)
        allow_any_instance_of(User).to receive(:language).and_return('en')
        get(:categories, controller_params())
        assert_response(200)
        expect(JSON.parse(response.body)['service_categories']).to include(hash_including('name' => @category.translated_name))
      end

      it 'should not translate categories v2 private api for mobile' do
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(true)
        get(:categories, controller_params())
        assert_response(200)
        expect(JSON.parse(response.body)['service_categories']).not_to include(hash_including('name' => @category.translated_name))
        expect(JSON.parse(response.body)['service_categories']).to include(hash_including('name' => @category.name))
      end

      it 'should translate index v2 private api' do
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(false)
        # Use search_term matching our item so the index returns a predictable set including @item
        get(:index, controller_params(category_id: @category.id, search_term: @item.name))
        assert_response(200)
        service_items = JSON.parse(response.body)['service_items']
        our_item = service_items.find { |h| h['id'] == @item.id }
        expect(our_item).to be_present, "Expected service item #{@item.id} in index response for category #{@category.id}"
        expect(our_item['name']).to eq(@item.translated_name)
        expect(our_item['short_description']).to eq(@item.translated_short_description)
      end

      it 'should not translate index v2 private api for mobile' do
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(true)
        get(:index, controller_params(category_id: @category.id))
        assert_response(200)
        expect(JSON.parse(response.body)['service_items']).not_to include(hash_including('name' => @item.translated_name))
        expect(JSON.parse(response.body)['service_items']).not_to include(hash_including('short_description' => @item.translated_short_description))
      end

      it 'should translate show v2 private api' do
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(false)
        get(:show, controller_params(id: @item.id))
        assert_response(200)
        expect(JSON.parse(response.body)['service_item']['name']).to eql(@item.translated_name)
        expect(JSON.parse(response.body)['service_item']['description']).to eql(@item.translated_description)
        expect(JSON.parse(response.body)['service_item']['short_description']).to eql(@item.translated_short_description)
      end

      it 'should translate show v2 private api with number field even if its label is more than 70 characters' do
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(false)
        item = create_service_item_with_custom_number_field(@category.id, { label: Faker::Lorem.words(number: 15).join(' ') })
        field = item.flat_fields.first
        translations = setup_catalog_translations(@language_entity, item, @workspace)
        get(:show, controller_params(id: item.id))
        assert_response(200)
        field_label_translation = translations.translated_values.dig('custom_fields', field.multilingual_display_name, 'label', field.label)
        expect(field.translated_label).to eql(field_label_translation)
      end

      it 'should translate show v2 private api with content field' do
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(false)
        item = create_service_item_with_all_dynamic_section_fields(@category.id)
        setup_catalog_translations(@language_entity, item, @workspace)
        get(:show, controller_params(id: item.id))
        assert_response(200)
      end

      it 'should not translate show v2 private api for mobile' do
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(true)
        get(:show, controller_params(id: @item.id))
        assert_response(200)
        expect(JSON.parse(response.body)['service_item']['name']).not_to eql(@item.translated_name)
        expect(JSON.parse(response.body)['service_item']['description']).not_to eql(@item.translated_description)
        expect(JSON.parse(response.body)['service_item']['short_description']).not_to eql(@item.translated_short_description)
      end

      it 'should translate additional_items v2 private api' do
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(false)
        bundle_item = create_bundle_item(@category.id, child_item: @item)
        get(:additional_items, controller_params(id: bundle_item.display_id))
        assert_response(200)
        expect(JSON.parse(response.body)['service_items'].first['name']).to eql(@item.translated_name)
        expect(JSON.parse(response.body)['service_items'].first['description']).to eql(@item.translated_description)
      end

      it 'should not translate additional_items v2 private api for mobile' do
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(true)
        bundle_item = create_bundle_item(@category.id, child_item: @item)
        get(:additional_items, controller_params(id: bundle_item.display_id))
        assert_response(200)
        expect(JSON.parse(response.body)['service_items'].first['name']).not_to eql(@item.translated_name)
        expect(JSON.parse(response.body)['service_items'].first['description']).not_to eql(@item.translated_description)
      end

      it 'should not translate additional_items v2 private api for base language' do
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(true)
        allow(MultiLingual::TranslationService).to receive(:should_translate?).and_return(false)
        bundle_item = create_bundle_item(@category.id, child_item: @item)
        get(:additional_items, controller_params(id: bundle_item.display_id))
        assert_response(200)
        expect(JSON.parse(response.body)['service_items'].first['name']).to be_eql(@item.name)
        expect(JSON.parse(response.body)['service_items'].first['description']).to be_eql(@item.description)
      end

      it 'should not translate legacy preview v2 private api' do
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(false)
        get(:show, controller_params(id: @item.id, view: 'preview'))
        assert_response(200)
        expect(JSON.parse(response.body)['service_item']['name']).to eql(@item.name)
        expect(JSON.parse(response.body)['service_item']['description']).to eql(@item.description)
        expect(JSON.parse(response.body)['service_item']['short_description']).to eql(@item.short_description)
      end

      it 'should translate preview v2 private api if language is passed in params' do
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(false)
        get(:show, controller_params(id: @item.id, view: 'preview', lang: 'fr'))
        assert_response(200)
        expect(JSON.parse(response.body)['service_item']['name']).to eql(@item.translated_name)
        expect(JSON.parse(response.body)['service_item']['description']).to eql(@item.translated_description)
        expect(JSON.parse(response.body)['service_item']['short_description']).to eql(@item.translated_short_description)
      end

      it 'should not translate preview v2 private api if language passed in params is invalid' do
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(false)
        get(:show, controller_params(id: @item.id, view: 'preview', lang: 'invalid'))
        assert_response(200)
        expect(JSON.parse(response.body)['service_item']['name']).to eql(@item.name)
        expect(JSON.parse(response.body)['service_item']['description']).to eql(@item.description)
        expect(JSON.parse(response.body)['service_item']['short_description']).to eql(@item.short_description)
      end

      it 'should not translate section_field if its mobile' do
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:is_native_mobile?).and_return(true)
        field = @item.fields.first
        response = @item.fields.map { |f| f.to_mob_json }
        assert_response(200)
        expect(response.first[:item_field][:label]).to eql(field.label)
      end
    end

    context 'Service Request with Item level Attachment' do

      before(:each) do
        allow_any_instance_of(Account).to receive(:itsm_sr_item_attachment?).and_return(true)
        allow_any_instance_of(DataTypeValidator).to receive(:valid_type?).and_return(true)
        @local_file = fixture_file_upload('attachment.txt', 'plain/text', :binary)
        @attachment = build_attachment
      end

      it 'should create single SR with normal attachments - public api' do
        @request.env['CONTENT_TYPE'] = 'multipart/form-data'
        post(:create, construct_params(attachments: ([@local_file]), email: @test_agent.email, quantity: '1', item_id: @attachment_item.display_id))
        assert_response(200)
        service_request_id = JSON.parse(response.body)['service_request']['id']
        service_request = @account.service_requests.where(display_id: service_request_id).last
        expect(service_request.requested_catalog_items.first.default_attachments).not_to be_empty
      end

      it 'should create bundle SR with normal attachments - public api' do
        bundle_item = create_bundle_item(@category.id)
        child_item = bundle_item.additional_items.first
        bundle_item.attachment_visibility = true
        bundle_item.save
        child_item.attachment_visibility = true
        child_item.save
        @request.env['CONTENT_TYPE'] = 'multipart/form-data'
        post(:create, construct_params(attachments: ([@local_file]), email: @test_agent.email, quantity: '1', item_id: bundle_item.id,
                                        child_items: [{ service_item_id: child_item.display_id, attachments: [@local_file] }]))
        assert_response(200)
        service_request_id = JSON.parse(response.body)['service_request']['id']
        service_request = @account.service_requests.where(display_id: service_request_id).first
        expect(service_request.requested_catalog_items.first.default_attachments).not_to be_empty
        expect(service_request.requested_catalog_items.last.default_attachments).not_to be_empty
      end

      it 'should create single SR without normal attachments when item visiblity is disabled - public api' do
        @request.env['CONTENT_TYPE'] = 'multipart/form-data'
        @permanent_item.attachment_visibility = false
        @permanent_item.save
        post(:create, construct_params(attachments: ([@local_file]), email: @test_agent.email, quantity: '1', item_id: @permanent_item.display_id))
        assert_response(200)
        service_request_id = JSON.parse(response.body)['service_request']['id']
        service_request = @account.service_requests.where(display_id: service_request_id).last
        expect(service_request.requested_catalog_items.first.default_attachments).to be_empty
      end

      it 'should create single SR with normal attachments - private api' do
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:attachment_ids?).and_return(true)
        allow_any_instance_of(Catalog::RequestItemsValidation).to receive(:validate_params).and_return(true)
        post(:create, construct_params(cloud_attachments: [{ name: 'test1.jpg', attachment_url: 'https://drive.google.com/file/d/test1.jpg', provider: 'google_drive' }],
                                email: @test_agent.email, quantity: '1', item_id: @attachment_item.display_id))
        assert_response(200)
        service_request_id = JSON.parse(response.body)['service_request']['id']
        service_request = @account.service_requests.where(display_id: service_request_id).last
        expect(service_request.requested_catalog_items.first.cloud_files).not_to be_empty
      end

      it 'should create bundle SR with normal attachments - private api' do
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:attachment_ids?).and_return(true)
        allow_any_instance_of(Catalog::RequestItemsValidation).to receive(:validate_params).and_return(true)
        child_attachment = build_attachment
        bundle_item = create_bundle_item(@category.id)
        child_item = bundle_item.additional_items.first
        bundle_item.attachment_visibility = true
        bundle_item.save
        child_item.attachment_visibility = true
        child_item.save
        post(:create, construct_params(attachments: ([@attachment.id]), cloud_attachments: [{ name: 'test1.jpg', attachment_url: 'https://drive.google.com/file/d/test1.jpg', provider: 'google_drive' }],
                                        email: @test_agent.email, quantity: '1', item_id: bundle_item.id,
                                        child_items: [{ service_item_id: child_item.display_id, attachments: [child_attachment.id] }]))
        assert_response(200)
        service_request_id = JSON.parse(response.body)['service_request']['id']
        service_request = @account.service_requests.where(display_id: service_request_id).first
        expect(service_request.requested_catalog_items.first.default_attachments).not_to be_empty
        expect(service_request.requested_catalog_items.last.default_attachments).not_to be_empty
      end

      it 'should create single SR without normal attachments - mobile api' do
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:attachment_ids?).and_return(true)
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:mobile_request?).and_return(true)
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:build_attachments).and_return(true)
        post(:create, construct_params(attachments: [123], email: @test_agent.email, quantity: '1', item_id: @attachment_item.display_id))
        assert_response(200)
        service_request_id = JSON.parse(response.body)['service_request']['id']
        service_request = @account.service_requests.where(display_id: service_request_id).last
        expect(service_request.requested_catalog_items.first.default_attachments).to be_empty
      end
    end

    context 'when account is in MSP mode', account_mode: :msp do
      before do
        stub_private_api
        @category = create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        @category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        @category.save

        @category2 = create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        @category2.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        @category2.save

        @msp_item = create_service_item(@category.id, {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
        @msp_item2 = create_service_item(@category2.id, {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})

        @workspace1 = create_workspace(name: 'Workspace One', state: Workspace::WORKSPACE_STATE[:active])
        @workspace2 = create_workspace(name: 'Workspace Two', state: Workspace::WORKSPACE_STATE[:active])
        @inactive_workspace = create_workspace(name: 'Inactive Workspace', state: Workspace::WORKSPACE_STATE[:inactive])
        @archived_workspace = create_workspace(name: 'Archived Workspace', state: Workspace::WORKSPACE_STATE[:archived])

        # Associate workspaces with the service item using display_ids
        @msp_item.applicable_to_workspace_ids = [@workspace1.display_id, @workspace2.display_id, @inactive_workspace.display_id]
        @msp_item.save!

        @msp_item2.applicable_to_workspace_ids = [@workspace2.display_id]
        @msp_item2.save!

        @item_without_workspaces = create_service_item(@category.id, {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
      end

      after do
        stub_public_api
      end

      describe '#applicable_workspaces' do
        it 'returns workspaces with correct blueprint structure' do
          get(:applicable_workspaces, controller_params(id: @msp_item.display_id))

          expect(response).to have_http_status(:ok)
          workspace = parsed_response['applicable_workspace_ids'].first

          expect(workspace).to have_key('id')
          expect(workspace).to have_key('name')
          expect(workspace).to have_key('state')
          expect(workspace).to have_key('workspace_logo')
          expect(workspace).to have_key('logo_id')
          expect(workspace).to have_key('logo_icon')
        end

        it 'supports pagination' do
          get(:applicable_workspaces, controller_params(id: @msp_item.display_id, page: 1, per_page: 1))

          expect(response).to have_http_status(:ok)

          expect(parsed_response['applicable_workspace_ids'].count).to eq(1)
          expect(parsed_response['meta']).to have_key('offset')
          expect(parsed_response['meta']).to have_key('has_next')
          expect(parsed_response['meta']['has_next']).to be_truthy
        end

        it 'supports search filtering' do
          get(:applicable_workspaces, controller_params(id: @msp_item.display_id, search: 'One'))

          expect(response).to have_http_status(:ok)

          workspace_names = parsed_response['applicable_workspace_ids'].map { |ws| ws['name'] }
          expect(workspace_names).to include('Workspace One')
          expect(workspace_names).not_to include('Workspace Two')
        end

        it 'returns empty array when no workspaces match search' do
          get(:applicable_workspaces, controller_params(id: @msp_item.display_id, search: 'NonExistent'))

          expect(response).to have_http_status(:ok)

          expect(parsed_response['applicable_workspace_ids']).to be_empty
        end

        it 'handles service item without associated workspaces' do
          get(:applicable_workspaces, controller_params(id: @item_without_workspaces.display_id))

          expect(response).to have_http_status(:ok)

          expect(parsed_response['applicable_workspace_ids']).to be_empty
        end

        it 'returns active workspaces when all_workspaces is passed as true' do
          get(:applicable_workspaces, controller_params(id: @msp_item.display_id, all_workspaces: true))
          expect(response).to have_http_status(:ok)
          applicable_workspace_ids = parsed_response['applicable_workspace_ids'].map { |ws| ws['id'] }
          expect(applicable_workspace_ids).to include(@workspace1.display_id, @workspace2.display_id)
          expect(applicable_workspace_ids).not_to include(@inactive_workspace.display_id)
          expect(applicable_workspace_ids).not_to include(@archived_workspace.display_id)
        end

        it 'returns active workspaces when active is passed as true' do
          get(:applicable_workspaces, controller_params(id: @msp_item.display_id, active: true))
          expect(response).to have_http_status(:ok)
          applicable_workspace_ids = parsed_response['applicable_workspace_ids'].map { |ws| ws['id'] }
          expect(applicable_workspace_ids).to include(@workspace1.display_id, @workspace2.display_id)
          expect(applicable_workspace_ids).not_to include(@inactive_workspace.display_id)
        end

        it 'returns all workspaces when active is passed as false' do
          get(:applicable_workspaces, controller_params(id: @msp_item.display_id, active: false))
          expect(response).to have_http_status(:ok)
          expect(parsed_response['applicable_workspace_ids'].map { |ws| ws['id'] }).to include(@workspace1.display_id, @workspace2.display_id, @inactive_workspace.display_id)
        end

        it 'should not return archived workspaces when active is passed as false' do
          get(:applicable_workspaces, controller_params(id: @msp_item.display_id, active: false))
          expect(response).to have_http_status(:ok)
          expect(parsed_response['applicable_workspace_ids'].map { |ws| ws['id'] }).not_to include(@archived_workspace.display_id)
        end

        it 'returns all workspaces for the service item when active is not passed' do
          get(:applicable_workspaces, controller_params(id: @msp_item.id))

          expect(response).to have_http_status(:ok)

          expect(parsed_response).to have_key('applicable_workspace_ids')
          expect(parsed_response).to have_key('meta')

          applicable_workspace_ids = parsed_response['applicable_workspace_ids'].map { |ws| ws['id'] }
          expect(applicable_workspace_ids).to include(@workspace1.display_id, @workspace2.display_id, @inactive_workspace.display_id)
        end

        it 'returns 404 for non-existent service item' do
          get(:applicable_workspaces, controller_params(id: 99999))

          expect(response).to have_http_status(:not_found)
        end

        context 'when msp_client_acl is enabled' do
          before do
            @account.enable_msp_client_acl!
          end

          after do
            @account.clear_msp_client_acl!
          end

          let(:it_agent_role) { create_role({ name: Itil::RolesConstants::IT_AGENT_ROLE_NAME, account_id: @account.id}) }
          let(:user) { add_agent(@account, { role: it_agent_role.id, user_roles_attributes: user_role_attributes, group_id: nil, workspace_info: [] }) }

          before do
            login_as(user)
          end

          context 'when user has access to all workspaces' do
            let(:user_role_attributes) do
              [
                { role_id: it_agent_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
              ]
            end

            it 'returns empty array when no workspaces match search' do
              get(:applicable_workspaces, controller_params(id: @msp_item.display_id, search: 'NonExistent'))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['applicable_workspace_ids']).to be_empty
            end

            it 'handles service item without associated workspaces' do
              get(:applicable_workspaces, controller_params(id: @item_without_workspaces.display_id))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['applicable_workspace_ids']).to be_empty
            end

            it 'returns active permissible workspaces when all_workspaces is passed as true' do
              get(:applicable_workspaces, controller_params(id: @msp_item.display_id, all_workspaces: true))
              expect(response).to have_http_status(:ok)
              applicable_workspace_ids = parsed_response['applicable_workspace_ids'].map { |ws| ws['id'] }
              expect(applicable_workspace_ids).to include(@workspace1.display_id, @workspace2.display_id)
              expect(applicable_workspace_ids).not_to include(@inactive_workspace.display_id)
              expect(applicable_workspace_ids).not_to include(@archived_workspace.display_id)
            end

            it 'returns active permissible workspaces when active is passed as true' do
              get(:applicable_workspaces, controller_params(id: @msp_item.display_id, active: true))
              expect(response).to have_http_status(:ok)
              applicable_workspace_ids = parsed_response['applicable_workspace_ids'].map { |ws| ws['id'] }
              expect(applicable_workspace_ids).to include(@workspace1.display_id, @workspace2.display_id)
              expect(applicable_workspace_ids).not_to include(@inactive_workspace.display_id)
            end

            it 'returns all permissible workspaces when active is passed as false' do
              get(:applicable_workspaces, controller_params(id: @msp_item.display_id, active: false))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['applicable_workspace_ids'].map { |ws| ws['id'] }).to include(@workspace1.display_id, @workspace2.display_id, @inactive_workspace.display_id)
            end

            it 'should not return archived permissible workspaces when active is passed as false' do
              get(:applicable_workspaces, controller_params(id: @msp_item.display_id, active: false))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['applicable_workspace_ids'].map { |ws| ws['id'] }).not_to include(@archived_workspace.display_id)
            end

            it 'returns all permissible workspaces for the service item when active is not passed' do
              get(:applicable_workspaces, controller_params(id: @msp_item.id))
              expect(response).to have_http_status(:ok)
              expect(parsed_response).to have_key('applicable_workspace_ids')
              expect(parsed_response).to have_key('meta')
              applicable_workspace_ids = parsed_response['applicable_workspace_ids'].map { |ws| ws['id'] }
              expect(applicable_workspace_ids).to include(@workspace1.display_id, @workspace2.display_id, @inactive_workspace.display_id)
            end

            it 'returns 404 for non-existent service item' do
              get(:applicable_workspaces, controller_params(id: 99999))
              expect(response).to have_http_status(:not_found)
            end
          end

          context 'when user has access to specific workspaces' do
            let(:user_role_attributes) do
              @workspace1.make_current
              [
                { role_id: it_agent_role.id, workspace_id: @workspace1.display_id, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
              ]
            end

            it 'returns empty array when no workspaces match search' do
              get(:applicable_workspaces, controller_params(id: @msp_item.display_id, search: 'NonExistent'))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['applicable_workspace_ids']).to be_empty
            end

            it 'handles service item without associated workspaces' do
              get(:applicable_workspaces, controller_params(id: @item_without_workspaces.display_id))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['applicable_workspace_ids']).to be_empty
            end

            it 'returns active permissible workspaces when all_workspaces is passed as true' do
              get(:applicable_workspaces, controller_params(id: @msp_item.display_id, all_workspaces: true))
              expect(response).to have_http_status(:ok)
              applicable_workspace_ids = parsed_response['applicable_workspace_ids'].map { |ws| ws['id'] }
              expect(applicable_workspace_ids).to include(@workspace1.display_id)
              expect(applicable_workspace_ids).not_to include(@workspace2.display_id)
              expect(applicable_workspace_ids).not_to include(@inactive_workspace.display_id)
              expect(applicable_workspace_ids).not_to include(@archived_workspace.display_id)
            end

            it 'returns active permissible workspaces when active is passed as true' do
              get(:applicable_workspaces, controller_params(id: @msp_item.display_id, active: true))
              expect(response).to have_http_status(:ok)
              applicable_workspace_ids = parsed_response['applicable_workspace_ids'].map { |ws| ws['id'] }
              expect(applicable_workspace_ids).to include(@workspace1.display_id)
              expect(applicable_workspace_ids).not_to include(@workspace2.display_id)
              expect(applicable_workspace_ids).not_to include(@inactive_workspace.display_id)
            end

            it 'returns all permissible workspaces when active is passed as false' do
              get(:applicable_workspaces, controller_params(id: @msp_item.display_id, active: false))
              expect(response).to have_http_status(:ok)
              applicable_workspace_ids = parsed_response['applicable_workspace_ids'].map { |ws| ws['id'] }
              expect(applicable_workspace_ids).to include(@workspace1.display_id)
              expect(applicable_workspace_ids).not_to include(@workspace2.display_id)
              expect(applicable_workspace_ids).not_to include(@inactive_workspace.display_id)
            end

            it 'should not return archived permissible workspaces when active is passed as false' do
              get(:applicable_workspaces, controller_params(id: @msp_item.display_id, active: false))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['applicable_workspace_ids'].map { |ws| ws['id'] }).not_to include(@archived_workspace.display_id)
            end

            it 'returns all permissible workspaces for the service item when active is not passed' do
              get(:applicable_workspaces, controller_params(id: @msp_item.id))
              expect(response).to have_http_status(:ok)
              expect(parsed_response).to have_key('applicable_workspace_ids')
              expect(parsed_response).to have_key('meta')
              applicable_workspace_ids = parsed_response['applicable_workspace_ids'].map { |ws| ws['id'] }
              expect(applicable_workspace_ids).to include(@workspace1.display_id)
              expect(applicable_workspace_ids).not_to include(@workspace2.display_id)
              expect(applicable_workspace_ids).not_to include(@inactive_workspace.display_id)
            end

            it 'returns 404 for non-existent service item' do
              get(:applicable_workspaces, controller_params(id: 99999))
              expect(response).to have_http_status(:not_found)
            end
          end
        end
      end

      describe '#frequently_requested' do
        before do
          allow_any_instance_of(Account).to receive(:mee_portal_popular_items?).and_return(true)
          allow_any_instance_of(Account).to receive(:popular_item_performance_fix_enabled?).and_return(true)
          create_service_request(item_id: @msp_item.id)
          create_service_request(item_id: @msp_item2.id)
        end

        it 'returns frequently requested items when applicable to workspace is passed' do
          get(:index, controller_params(filter: 'frequently_requested', applicable_to_workspace_id: @workspace1.display_id))
          expect(response).to have_http_status(:ok)
          expect(parsed_response['service_items']).to be_present
          expect(parsed_response['service_items'].map { |item| item['id'] }).to include(@msp_item.id)
          expect(parsed_response['service_items'].map { |item| item['id'] }).not_to include(@msp_item2.id)
        end

        it 'returns frequently requested items when applicable to workspace is global' do
          get(:index, controller_params(filter: 'frequently_requested', applicable_to_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
          expect(response).to have_http_status(:ok)
          expect(parsed_response['service_items']).to be_present
          expect(parsed_response['service_items'].map { |item| item['id'] }).to include(@msp_item.id)
          expect(parsed_response['service_items'].map { |item| item['id'] }).to include(@msp_item2.id)
        end

        it 'returns empty array frequently requested items when applicable to workspace is not passed' do
          get(:index, controller_params(filter: 'frequently_requested'))
          expect(response).to have_http_status(:ok)
          expect(parsed_response['service_items']).to be_empty
        end

        context 'when msp_client_acl is enabled' do
          before do
            @account.enable_msp_client_acl!
          end

          after do
            @account.clear_msp_client_acl!
          end

          let(:it_agent_role) { create_role({ name: Itil::RolesConstants::IT_AGENT_ROLE_NAME, account_id: @account.id}) }
          let!(:user) { add_agent(@account, { role: it_agent_role.id, user_roles_attributes: user_role_attributes, group_id: nil, workspace_info: [] }) }

          before do
            login_as(user)
          end

          context 'when user has access to all workspaces' do
            let(:user_role_attributes) do
              [
                { role_id: it_agent_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
              ]
            end

            it 'returns frequently requested items when applicable to workspace is passed' do
              get(:index, controller_params(filter: 'frequently_requested', applicable_to_workspace_id: @workspace1.display_id))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['service_items']).to be_present
              frequently_requested_items = parsed_response['service_items'].map { |item| item['id'] }
              expect(frequently_requested_items).to include(@msp_item.id)
              expect(frequently_requested_items).not_to include(@msp_item2.id)
            end

            it 'returns frequently requested items when applicable to workspace is global' do
              get(:index, controller_params(filter: 'frequently_requested', applicable_to_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['service_items']).to be_present
              frequently_requested_items = parsed_response['service_items'].map { |item| item['id'] }
              expect(frequently_requested_items).to include(@msp_item.id)
              expect(frequently_requested_items).to include(@msp_item2.id)
            end

            it 'returns empty array frequently requested items when applicable to workspace is not passed' do
              get(:index, controller_params(filter: 'frequently_requested'))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['service_items']).to be_empty
            end
          end

          context 'when user has access to specific workspaces' do
            let(:user_role_attributes) do
              @workspace1.make_current
              [
                { role_id: it_agent_role.id, workspace_id: @workspace1.display_id, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
              ]
            end

            it 'returns frequently requested items when applicable to workspace is passed' do
              get(:index, controller_params(filter: 'frequently_requested', applicable_to_workspace_id: @workspace1.display_id))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['service_items']).to be_present
              frequently_requested_items = parsed_response['service_items'].map { |item| item['id'] }
              expect(frequently_requested_items).to include(@msp_item.id)
              expect(frequently_requested_items).not_to include(@msp_item2.id)
            end

            it 'returns frequently requested items when applicable to workspace is global' do
              get(:index, controller_params(filter: 'frequently_requested', applicable_to_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['service_items']).to be_present
              frequently_requested_items = parsed_response['service_items'].map { |item| item['id'] }
              expect(frequently_requested_items).to include(@msp_item.id)
              expect(frequently_requested_items).not_to include(@msp_item2.id)
            end

            it 'returns empty array frequently requested items when applicable to workspace is not passed' do
              get(:index, controller_params(filter: 'frequently_requested'))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['service_items']).to be_empty
            end
          end
        end
      end

      describe '#index' do
        it 'all items when applicable to workspace is not passed' do
          get(:index, controller_params())
          expect(response).to have_http_status(:ok)
          expect(parsed_response['service_items']).to be_present
          expect(parsed_response['service_items'].map { |item| item['id'] }).to include(@msp_item.id)
          expect(parsed_response['service_items'].map { |item| item['id'] }).to include(@msp_item2.id)
        end

        it 'specific items when applicable to workspace is passed' do
          get(:index, controller_params(applicable_to_workspace_id: @workspace1.display_id))
          expect(response).to have_http_status(:ok)
          expect(parsed_response['service_items']).to be_present
          expect(parsed_response['service_items'].map { |item| item['id'] }).to include(@msp_item.id)
          expect(parsed_response['service_items'].map { |item| item['id'] }).not_to include(@msp_item2.id)
        end

        it 'all items when applicable to workspace is global' do
          get(:index, controller_params(applicable_to_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
          expect(response).to have_http_status(:ok)
          expect(parsed_response['service_items']).to be_present
          expect(parsed_response['service_items'].map { |item| item['id'] }).to include(@msp_item.id)
          expect(parsed_response['service_items'].map { |item| item['id'] }).to include(@msp_item2.id)
        end

        context 'when msp_client_acl is enabled' do
          before do
            @account.enable_msp_client_acl!
          end

          after do
            @account.clear_msp_client_acl!
          end

          let(:it_agent_role) { create_role({ name: Itil::RolesConstants::IT_AGENT_ROLE_NAME, account_id: @account.id}) }
          let!(:user) { add_agent(@account, { role: it_agent_role.id, user_roles_attributes: user_role_attributes, group_id: nil, workspace_info: [] }) }

          before do
            login_as(user)
          end

          context 'when user has access to all workspaces' do
            let(:user_role_attributes) do
              [
                { role_id: it_agent_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
              ]
            end

            it 'returns all permissible items when applicable to workspace is not passed' do
              get(:index, controller_params())
              expect(response).to have_http_status(:ok)
              expect(parsed_response['service_items']).to be_present
              response_items = parsed_response['service_items'].map { |item| item['id'] }
              expect(response_items).to include(@msp_item.id)
              expect(response_items).to include(@msp_item2.id)
            end

            it 'returns specific permissible items when applicable to workspace is passed' do
              get(:index, controller_params(applicable_to_workspace_id: @workspace1.display_id))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['service_items']).to be_present
              response_items = parsed_response['service_items'].map { |item| item['id'] }
              expect(response_items).to include(@msp_item.id)
              expect(response_items).not_to include(@msp_item2.id)
            end

            it 'returns all permissible items when applicable to workspace is global' do
              get(:index, controller_params(applicable_to_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['service_items']).to be_present
              response_items = parsed_response['service_items'].map { |item| item['id'] }
              expect(response_items).to include(@msp_item.id)
              expect(response_items).to include(@msp_item2.id)
            end
          end

          context 'when user has access to specific workspaces' do
            let(:user_role_attributes) do
              @workspace1.make_current
              [
                { role_id: it_agent_role.id, workspace_id: @workspace1.display_id, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
              ]
            end

            it 'returns all permissible items when applicable to workspace is not passed' do
              get(:index, controller_params())
              expect(response).to have_http_status(:ok)
              expect(parsed_response['service_items']).to be_present
              response_items = parsed_response['service_items'].map { |item| item['id'] }
              expect(response_items).to include(@msp_item.id)
              expect(response_items).not_to include(@msp_item2.id)
            end

            it 'returns specific permissible items when applicable to workspace is passed' do
              get(:index, controller_params(applicable_to_workspace_id: @workspace1.display_id))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['service_items']).to be_present
              response_items = parsed_response['service_items'].map { |item| item['id'] }
              expect(response_items).to include(@msp_item.id)
              expect(response_items).not_to include(@msp_item2.id)
            end

            it 'returns all permissible items when applicable to workspace is global' do
              get(:index, controller_params(applicable_to_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['service_items']).to be_present
              response_items = parsed_response['service_items'].map { |item| item['id'] }
              expect(response_items).to include(@msp_item.id)
              expect(response_items).not_to include(@msp_item2.id)
            end
          end
        end
      end

      describe '#categories' do
        it 'all categories when applicable to workspace is not passed' do
          get(:categories, controller_params())
          expect(response).to have_http_status(:ok)
          expect(parsed_response['service_categories']).to be_present
          expect(parsed_response['service_categories'].map { |category| category['id'] }).to include(@category.id)
          expect(parsed_response['service_categories'].map { |category| category['id'] }).to include(@category2.id)
        end

        it 'specific categories when applicable to workspace is passed' do
          get(:categories, controller_params(applicable_to_workspace_id: @workspace1.display_id))
          expect(response).to have_http_status(:ok)
          expect(parsed_response['service_categories']).to be_present
          expect(parsed_response['service_categories'].map { |category| category['id'] }).to include(@category.id)
          expect(parsed_response['service_categories'].map { |category| category['id'] }).not_to include(@category2.id)
        end

        context 'when category hierarchy is enabled' do
          before do
            allow_any_instance_of(Account).to receive(:should_show_hierarchy?).and_return(true)
            allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
          end

          it 'returns all categories when applicable to workspace is passed' do
            get(:categories, controller_params(category_hierarchy: true, applicable_to_workspace_id: @workspace1.display_id))
            expect(response).to have_http_status(:ok)
            expect(parsed_response['service_categories']).to be_present
            expect(parsed_response['service_categories'].map { |category| category['id'] }).to include(@category.id)
            expect(parsed_response['service_categories'].all? { |category| category.key?('hierarchy_info') }).to be(true)
          end

          it 'returns all categories when applicable to workspace is not passed' do
            get(:categories, controller_params(category_hierarchy: true))
            expect(response).to have_http_status(:ok)
            expect(parsed_response['service_categories']).to be_present
            expect(parsed_response['service_categories'].map { |category| category['id'] }).to include(@category.id)
            expect(parsed_response['service_categories'].all? { |category| category.key?('hierarchy_info') }).to be(true)
          end
        end

        context 'when msp_client_acl is enabled' do
          before do
            @account.enable_msp_client_acl!
          end

          after do
            @account.clear_msp_client_acl!
          end

          let(:it_agent_role) { create_role({ name: Itil::RolesConstants::IT_AGENT_ROLE_NAME, account_id: @account.id}) }
          let!(:user) { add_agent(@account, { role: it_agent_role.id, user_roles_attributes: user_role_attributes, group_id: nil, workspace_info: [] }) }

          before do
            login_as(user)
          end

          context 'when user has access to all workspaces' do
            let(:user_role_attributes) do
              [
                { role_id: it_agent_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
              ]
            end

            it 'returns all permissible categories when applicable to workspace is not passed' do
              get(:categories, controller_params())
              expect(response).to have_http_status(:ok)
              expect(parsed_response['service_categories']).to be_present
              response_categories = parsed_response['service_categories'].map { |category| category['id'] }
              expect(response_categories).to include(@category.id)
              expect(response_categories).to include(@category2.id)
            end

            it 'returns specific permissible categories when applicable to workspace is passed' do
              get(:categories, controller_params(applicable_to_workspace_id: @workspace1.display_id))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['service_categories']).to be_present
              response_categories = parsed_response['service_categories'].map { |category| category['id'] }
              expect(response_categories).to include(@category.id)
              expect(response_categories).not_to include(@category2.id)
            end
          end

          context 'when user has access to specific workspaces' do
            let(:user_role_attributes) do
              @workspace1.make_current
              [
                { role_id: it_agent_role.id, workspace_id: @workspace1.display_id, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
              ]
            end

            it 'returns all permissible categories when applicable to workspace is not passed' do
              get(:categories, controller_params())
              expect(response).to have_http_status(:ok)
              expect(parsed_response['service_categories']).to be_present
              response_categories = parsed_response['service_categories'].map { |category| category['id'] }
              expect(response_categories).to include(@category.id)
              expect(response_categories).not_to include(@category2.id)
            end

            it 'returns specific permissible categories when applicable to workspace is passed' do
              get(:categories, controller_params(applicable_to_workspace_id: @workspace1.display_id))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['service_categories']).to be_present
              response_categories = parsed_response['service_categories'].map { |category| category['id'] }
              expect(response_categories).to include(@category.id)
              expect(response_categories).not_to include(@category2.id)
            end
          end
        end
      end

      describe '#create' do
        describe 'all clients' do
          before do
            @all_clients_item = create_service_item(@category.id, {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
            @all_clients_item.applicable_to_workspace_ids = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
            @all_clients_item.save!
          end

          it 'should render 400 if workspace_id is not passed' do
            post(:create, construct_params(email: @test_agent.email, item_id: @all_clients_item.display_id))
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to include(hash_including({'field' => 'workspace_id', 'message' => 'This field cannot be empty', 'code' => 'missing_field'}))
          end

          it 'should create service request if valid workspace_id is passed' do
            post(:create, construct_params(email: @test_agent.email, item_id: @all_clients_item.display_id, workspace_id: @workspace1.display_id))
            expect(response).to have_http_status(:ok)
            expect(parsed_response['service_request']['id']).to be_present
          end

          context 'when placeholder is present in subject field' do
            before do
              @workspace1.workspace_users.create(user_id: user.id)
            end
            let(:location) { @account.cmdb_locations.create(account_id: @account.id, workspace_id: Client::MSP_CLIENT_DISPLAY_ID, name: Faker::Name.name) }
            let(:department) { @account.departments.create(name: Faker::Name.name, workspace_id: Client::MSP_CLIENT_DISPLAY_ID) }
            let(:user) { add_new_user(@account, { department_users_attributes: { department_id: department.id }, location_id: location.id }) }
            let(:configs) { {'subject' => '{{item.name}} {{contact.name}} {{contact.firstname}} {{contact.lastname}} {{contact.client_name}} {{contact.departments}} {{contact.location_name}}'} }
            let(:response_subject) { "#{@all_clients_item.name} #{user.name} #{user.first_name} #{user.last_name} #{user.workspace_name} #{department.name} #{location.name}".squish }

            it 'should create service request by liquidating the placeholder', :sidekiq_testing_inline do
              @all_clients_item.update(configs: configs)
              post(:create, construct_params(email: user.email, item_id: @all_clients_item.display_id, workspace_id: @workspace1.display_id))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['service_request']['subject']).to eq(response_subject)
            end
          end

          it 'should render 400 if workspace_id passed is not valid' do
            post(:create, construct_params(email: @test_agent.email, item_id: @all_clients_item.display_id, workspace_id: 99999))
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to include(hash_including({'field' => 'workspace_id', 'message' => 'invalid_workspace_id', 'code' => 'invalid_value'}))
          end

          context 'when msp_client_acl is enabled' do
            before do
              @account.enable_msp_client_acl!
            end

            after do
              @account.clear_msp_client_acl!
            end

            let(:it_agent_role) { create_role({ name: Itil::RolesConstants::IT_AGENT_ROLE_NAME, account_id: @account.id}) }
            let!(:user) { add_agent(@account, { role: it_agent_role.id, user_roles_attributes: user_role_attributes, group_id: nil, workspace_info: [] }) }

            before do
              login_as(user)
            end

            context 'when user has access to all workspaces' do
              let(:user_role_attributes) do
                [
                  { role_id: it_agent_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
                ]
              end

              it 'should render 400 if workspace_id is not passed' do
                post(:create, construct_params(email: @test_agent.email, item_id: @all_clients_item.display_id))
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors']).to include(hash_including({'field' => 'workspace_id', 'message' => 'This field cannot be empty', 'code' => 'missing_field'}))
              end

              it 'should create service request if valid workspace_id is passed' do
                post(:create, construct_params(email: @test_agent.email, item_id: @all_clients_item.display_id, workspace_id: @workspace1.display_id))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['service_request']['id']).to be_present
              end

              it 'should render 400 if workspace_id passed is not valid' do
                post(:create, construct_params(email: @test_agent.email, item_id: @all_clients_item.display_id, workspace_id: 99999))
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors']).to include(hash_including({'field' => 'workspace_id', 'message' => 'User does not have access to the workspace ID - 99999', 'code' => 'invalid_value'}))
              end
            end

            context 'when user has access to specific workspaces' do
              let(:user_role_attributes) do
                @workspace1.make_current
                [
                  { role_id: it_agent_role.id, workspace_id: @workspace1.display_id, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
                ]
              end

              it 'should render 400 if workspace_id is not passed' do
                post(:create, construct_params(email: @test_agent.email, item_id: @all_clients_item.display_id))
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors']).to include(hash_including({'field' => 'workspace_id', 'message' => 'This field cannot be empty', 'code' => 'missing_field'}))
              end

              it 'should create service request if valid workspace_id is passed' do
                post(:create, construct_params(email: @test_agent.email, item_id: @all_clients_item.display_id, workspace_id: @workspace1.display_id))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['service_request']['id']).to be_present
              end

              it 'should render 400 if workspace_id passed is not valid' do
                post(:create, construct_params(email: @test_agent.email, item_id: @all_clients_item.display_id, workspace_id: 99999))
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors']).to include(hash_including({'field' => 'workspace_id', 'message' => 'User does not have access to the workspace ID - 99999', 'code' => 'invalid_value'}))
              end
            end
          end
        end
        describe 'specific clients' do
          it 'should render 404 if workspace_id is not passed' do
            post(:create, construct_params(email: @test_agent.email, item_id: @msp_item.display_id))
            expect(response).to have_http_status(:not_found)
          end

          it 'should render 404 when workspace_id passed is not valid' do
            post(:create, construct_params(email: @test_agent.email, item_id: @msp_item.display_id, workspace_id: 99999))
            expect(response).to have_http_status(:not_found)
          end

          it 'should render 404 when workspace_id passed is not applicable for the item' do
            post(:create, construct_params(email: @test_agent.email, item_id: @msp_item2.display_id, workspace_id: @workspace1.display_id))
            expect(response).to have_http_status(:not_found)
          end

          it 'should create service request if workspace_id passed is applicable for the item' do
            post(:create, construct_params(email: @test_agent.email, item_id: @msp_item.display_id, workspace_id: @workspace2.display_id))
            expect(response).to have_http_status(:ok)
            expect(parsed_response['service_request']['id']).to be_present
          end

          context 'when msp_client_acl is enabled' do
            before do
              @account.enable_msp_client_acl!
            end

            after do
              @account.clear_msp_client_acl!
            end

            let(:it_agent_role) { create_role({ name: Itil::RolesConstants::IT_AGENT_ROLE_NAME, account_id: @account.id}) }
            let!(:user) { add_agent(@account, { role: it_agent_role.id, user_roles_attributes: user_role_attributes, group_id: nil, workspace_info: [] }) }

            before do
              login_as(user)
            end

            context 'when user has access to all workspaces' do
              let(:user_role_attributes) do
                [
                  { role_id: it_agent_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
                ]
              end

              it 'should render 404 if workspace_id is not passed' do
                post(:create, construct_params(email: @test_agent.email, item_id: @msp_item.display_id))
                expect(response).to have_http_status(:not_found)
              end

              it 'should render 404 when workspace_id passed is not valid' do
                post(:create, construct_params(email: @test_agent.email, item_id: @msp_item.display_id, workspace_id: 99999))
                expect(response).to have_http_status(:not_found)
              end

              it 'should render 404 when workspace_id passed is not applicable for the item' do
                post(:create, construct_params(email: @test_agent.email, item_id: @msp_item2.display_id, workspace_id: @workspace1.display_id))
                expect(response).to have_http_status(:not_found)
              end

              it 'should create service request if workspace_id passed is applicable for the item' do
                post(:create, construct_params(email: @test_agent.email, item_id: @msp_item.display_id, workspace_id: @workspace2.display_id))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['service_request']['id']).to be_present
              end
            end

            context 'when user has access to specific workspaces' do
              let(:user_role_attributes) do
                @workspace1.make_current
                [
                  { role_id: it_agent_role.id, workspace_id: @workspace1.display_id, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
                ]
              end

              it 'should render 404 if workspace_id is not passed' do
                post(:create, construct_params(email: @test_agent.email, item_id: @msp_item.display_id))
                expect(response).to have_http_status(:not_found)
              end

              it 'should render 404 when workspace_id passed is not valid' do
                post(:create, construct_params(email: @test_agent.email, item_id: @msp_item.display_id, workspace_id: 99999))
                expect(response).to have_http_status(:not_found)
              end

              it 'should render 404 when workspace_id passed is not applicable for the item' do
                post(:create, construct_params(email: @test_agent.email, item_id: @msp_item2.display_id, workspace_id: @workspace1.display_id))
                expect(response).to have_http_status(:not_found)
              end

              it 'should create service request if workspace_id passed is applicable for the item' do
                post(:create, construct_params(email: @test_agent.email, item_id: @msp_item.display_id, workspace_id: @workspace1.display_id))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['service_request']['id']).to be_present
              end

              it 'should render 400 if workspace_id passed is not permissible for the user' do
                post(:create, construct_params(email: @test_agent.email, item_id: @msp_item2.display_id, workspace_id: @workspace2.display_id))
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors']).to include(hash_including({'field' => 'workspace_id', 'message' => "User does not have access to the workspace ID - #{@workspace2.display_id}", 'code' => 'invalid_value'}))
              end
            end
          end
        end

        describe 'email field' do
          context 'when new email is passed' do
            context 'when email domain is not part of other client', testId: %w(61780345 61780358) do
              let(:email) { Faker::Internet.email }
              it 'should create new user and service request successfully' do
                post(:create, construct_params(email: email, item_id: @msp_item.display_id, workspace_id: @workspace2.display_id))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['service_request']['requester']).to be_present
                expect(parsed_response['service_request']['requester']['email']).to eq(email)
                expect(parsed_response['service_request']['id']).to be_present
              end
            end

            context 'when email domain is restricted in another client', testId: %w(61780363) do
              let(:email_domain) { Faker::Internet.domain_name }
              let(:email) { "test@#{email_domain}" }
              let(:client_with_email_domain) { create_client(email_domains: [email_domain]) }
              before do
                client_with_email_domain
              end
              it 'should raise validation error' do
                post(:create, construct_params(email: email, item_id: @msp_item.display_id, workspace_id: @workspace2.display_id))
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors'].first['message']).to eq(CustomTranslate.by_strategy('helpdesk.tickets.email_domain_error_email'))
              end
            end
          end

          context 'when email passed is existing user email' do
            context 'when user is part of same client', testId: %w(61780345 61780357) do
              let(:user) { add_new_user(@account, { workspace_id: @workspace2.display_id }) }
              it 'should create service request successfully' do
                post(:create, construct_params(email: user.email, item_id: @msp_item.display_id, workspace_id: @workspace2.display_id))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['service_request']['requester']).to be_present
                expect(parsed_response['service_request']['requester']['email']).to eq(user.email)
              end
            end

            context 'when user is part of different client', testId: %w(61780349 61780361) do
              let(:user) { add_new_user(@account, { workspace_id: @workspace1.display_id }) }
              it 'should raise validation error' do
                post(:create, construct_params(email: user.email, item_id: @msp_item.display_id, workspace_id: @workspace2.display_id))
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors'].first['message']).to eq('The given contact is not associated with the client')
              end
            end

            context 'when user passed is agent email' do
              it 'should create service request successfully' do
                post(:create, construct_params(email: @agent.email, item_id: @msp_item.display_id, workspace_id: @workspace2.display_id))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['service_request']['requester']).to be_present
                expect(parsed_response['service_request']['requester']['email']).to eq(@agent.email)
              end
            end
          end
        end

        describe 'requested_for field' do
          context 'when new email is passed' do
            context 'when requested_for domain is not part of other client', testId: %w(61780348 61780360) do
              let(:requested_for_domain) { Faker::Internet.domain_name }
              let(:requested_for) { "test@#{requested_for_domain}" }
              it 'should create new user and service request successfully' do
                post(:create, construct_params(requested_for: requested_for, email: requested_for, item_id: @msp_item.display_id, workspace_id: @workspace2.display_id))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['service_request']['requester']).to be_present
                expect(parsed_response['service_request']['requester']['email']).to eq(requested_for)
                expect(parsed_response['service_request']['id']).to be_present
              end
            end

            context 'when requested_for domain is restricted in another client', testId: %w(61780364) do
              let(:requested_for_domain) { Faker::Internet.domain_name }
              let(:requested_for) { "test@#{requested_for_domain}" }
              let(:client_with_requested_for_domain) { create_client(email_domains: [requested_for_domain]) }
              before do
                client_with_requested_for_domain
              end
              it 'should raise validation error' do
                post(:create, construct_params(requested_for: requested_for, email: requested_for, item_id: @msp_item.display_id, workspace_id: @workspace2.display_id))
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors'].first['message']).to eq(CustomTranslate.by_strategy('helpdesk.tickets.email_domain_error_email'))
              end
            end
          end

          context 'when requested_for passed is existing user email' do
            context 'when user is part of same client', testId: %w(61780347 61780359) do
              let(:user) { add_new_user(@account, { workspace_id: @workspace2.display_id }) }
              it 'should create service request successfully' do
                post(:create, construct_params(requested_for: user.email, email: user.email, item_id: @msp_item.display_id, workspace_id: @workspace2.display_id))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['service_request']['requester']).to be_present
                expect(parsed_response['service_request']['requester']['email']).to eq(user.email)
              end
            end

            context 'when user is part of different client', testId: %w(61780350 61780362) do
              let(:user) { add_new_user(@account, { workspace_id: @workspace1.display_id }) }
              it 'should raise validation error' do
                post(:create, construct_params(requested_for: user.email, email: user.email, item_id: @msp_item.display_id, workspace_id: @workspace2.display_id))
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors'].first['message']).to eq('The given contact is not associated with the client')
              end
            end

            context 'when user passed is agent email' do
              it 'should raise validation error' do
                post(:create, construct_params(requested_for: @agent.email, email: @agent.email, item_id: @msp_item.display_id, workspace_id: @workspace2.display_id))
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors'].first['message']).to eq('This contact is already mapped to another client. Check the email address and try again')
              end
            end
          end
        end
      end

      describe '#additional_items' do
        let(:item_with_workspace_additional) { create_service_item_with_additional_items(@category.id, false, nil, {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}) }
        let(:workspace1_additional_item) { item_with_workspace_additional.additional_items.first }
        let(:global_additional_item) { item_with_workspace_additional.additional_items.last }
        let(:different_client) { create_client(name: 'Different Client') }

        before do
          # Set up workspace access for additional items
          workspace1_additional_item.applicable_to_workspace_ids = [@workspace1.display_id]
          workspace1_additional_item.save!
          global_additional_item.applicable_to_workspace_ids = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
          global_additional_item.save!
        end

        it 'should include global additional items for the service item when applicable to workspace is passed' do
          get(:additional_items, controller_params(id: item_with_workspace_additional.display_id, applicable_to_workspace_id: @workspace2.display_id))
          expect(response).to have_http_status(:ok)
          expect(parsed_response['service_items']).to be_present

          response_items = parsed_response['service_items']
          # should return specific & global items
          item_ids = response_items.map { |item| item['id'] }
          expect(item_ids).not_to include(workspace1_additional_item.display_id)
          expect(item_ids).to include(global_additional_item.display_id)
        end

        it 'should return all additional items for the service item when applicable to workspace is global' do
          get(:additional_items, controller_params(id: item_with_workspace_additional.display_id, applicable_to_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
          expect(response).to have_http_status(:ok)
          expect(parsed_response['service_items']).to be_present

          response_items = parsed_response['service_items']
          # include all items
          item_ids = response_items.map { |item| item['id'] }
          expect(item_ids).to include(workspace1_additional_item.display_id)
          expect(item_ids).to include(global_additional_item.display_id)

        end

        it 'should return all additional items for the service item when applicable to workspace is not passed' do
          get(:additional_items, controller_params(id: item_with_workspace_additional.display_id))
          expect(response).to have_http_status(:ok)
          expect(parsed_response['service_items']).to be_present

          response_items = parsed_response['service_items']
          # include all items
          item_ids = response_items.map { |item| item['id'] }
          expect(item_ids).to include(workspace1_additional_item.display_id)
          expect(item_ids).to include(global_additional_item.display_id)
        end

        context 'when msp_client_acl is enabled' do
          before do
            allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
          end

          shared_examples 'additional_items' do
            it 'should return all additional items for the service item when applicable to workspace is passed' do
              get(:additional_items, controller_params(id: item_with_workspace_additional.display_id, applicable_to_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['service_items']).to be_present
              item_ids = parsed_response['service_items'].map { |item| item['id'] }
              expect(item_ids).to include(workspace1_additional_item.display_id)
              expect(item_ids).to include(global_additional_item.display_id)
            end

            it 'should return all additional items for the service item when applicable to workspace is not passed' do
              get(:additional_items, controller_params(id: item_with_workspace_additional.display_id))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['service_items']).to be_present
              response_items = parsed_response['service_items']
              item_ids = response_items.map { |item| item['id'] }
              expect(item_ids).to include(workspace1_additional_item.display_id)
              expect(item_ids).to include(global_additional_item.display_id)
            end
          end

          context 'when account mode is msp', account_mode: :msp do
            include_examples 'additional_items'
          end

          context 'when account mode is itsm' do
            include_examples 'additional_items'
          end
        end
      end
    end

    context 'When raising a service request with fields stored in the requested_item_additional_values table' do
      it 'creates a service request with 51 fields, 51st as dropdown with section, and saves values' do
        allow_any_instance_of(Account).to receive(:catalog_extra_fields?).and_return(true)
        user = add_new_user(@account)
        item = create_service_item(@category.id)
        item.fields = [build_dynamic_one_section_data]
        item.fields.first.fields.first.column_name = 'string_ri_51'
        item.save!
        req_data = get_ds_req_item_data_param(item.fields.first)
        custom_fields_hash = Hash.new
        custom_fields_hash['custom_fields'] = {}
        custom_fields_hash['custom_fields'] = custom_fields_hash['custom_fields'].merge(req_data)
        post(:create, construct_params(custom_fields_hash.merge(item_id: item.display_id, email: user.email, requested_for: user.email)))
        requested_item = Catalog::RequestedItem.where(item_id: item.id).order(created_at: :desc).first
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(requested_item.requested_item_value.requested_item_additional_value.string_ri_51).to eq(req_data[item.fields.first.fields.first.api_name])
      end

      it 'creates a service request with 51 fields, 51st as dropdown with section, and saves nil value' do
        allow_any_instance_of(Account).to receive(:catalog_extra_fields?).and_return(true)
        user = add_new_user(@account)
        item = create_service_item(@category.id)
        item.fields = [build_dynamic_one_section_data]
        item.fields.first.fields.first.column_name = 'string_ri_51'
        item.save!
        req_data = { item.fields.first.api_name => nil }
        custom_fields_hash = Hash.new
        custom_fields_hash['custom_fields'] = {}
        custom_fields_hash['custom_fields'] = custom_fields_hash['custom_fields'].merge(req_data)
        post(:create, construct_params(custom_fields_hash.merge(item_id: item.display_id, email: user.email, requested_for: user.email)))
        requested_item = Catalog::RequestedItem.where(item_id: item.id).order(created_at: :desc).first
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(requested_item.requested_item_value.requested_item_additional_value.string_ri_51).to eq(req_data[item.fields.first.fields.first.api_name])
      end

      it 'creates a service request with 51 fields, with normal flow saves data' do
        allow_any_instance_of(Account).to receive(:catalog_extra_fields?).and_return(true)
        user = add_new_user(@account)
        item = create_service_item(@category.id)
        item.fields = [build_dynamic_one_section_data, build_dynamic_one_section_data]
        item.fields.last.fields.first.column_name = 'string_ri_51'
        item.save!
        req_data = get_ds_req_item_data_param(item.fields.last).merge(get_ds_req_item_data_param(item.fields.first))
        custom_fields_hash = Hash.new
        custom_fields_hash['custom_fields'] = {}
        custom_fields_hash['custom_fields'] = custom_fields_hash['custom_fields'].merge(req_data)
        post(:create, construct_params(custom_fields_hash.merge(item_id: item.display_id, email: user.email, requested_for: user.email)))
        requested_item = Catalog::RequestedItem.where(item_id: item.id).order(created_at: :desc).first
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(requested_item.requested_item_value.requested_item_additional_value.string_ri_51).to eq(req_data[item.fields.last.fields.first.api_name])
      end

      it 'creates a service request with 51 fields, with normal flow saves nil for additional field' do
        allow_any_instance_of(Account).to receive(:catalog_extra_fields?).and_return(true)
        user = add_new_user(@account)
        item = create_service_item(@category.id)
        item.fields = [build_dynamic_one_section_data, build_dynamic_one_section_data]
        item.fields.last.fields.first.column_name = 'string_ri_51'
        item.save!
        req_data = { item.fields.last.api_name => nil }.merge(get_ds_req_item_data_param(item.fields.first))
        custom_fields_hash = Hash.new
        custom_fields_hash['custom_fields'] = {}
        custom_fields_hash['custom_fields'] = custom_fields_hash['custom_fields'].merge(req_data)
        post(:create, construct_params(custom_fields_hash.merge(item_id: item.display_id, email: user.email, requested_for: user.email)))
        requested_item = Catalog::RequestedItem.where(item_id: item.id).order(created_at: :desc).first
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(requested_item.requested_item_value.requested_item_additional_value.string_ri_51).to eq(req_data[item.fields.last.fields.first.api_name])
      end

      it 'creates a service request with 51 fields, with reordered flow additional field in 1st position saves data' do
        allow_any_instance_of(Account).to receive(:catalog_extra_fields?).and_return(true)
        user = add_new_user(@account)
        item = create_service_item(@category.id)
        item.fields = [build_dynamic_one_section_data, build_dynamic_one_section_data]
        item.fields.first.fields.first.column_name = 'string_ri_51'
        item.save!
        req_data = get_ds_req_item_data_param(item.fields.first).merge(get_ds_req_item_data_param(item.fields.last))
        custom_fields_hash = Hash.new
        custom_fields_hash['custom_fields'] = {}
        custom_fields_hash['custom_fields'] = custom_fields_hash['custom_fields'].merge(req_data)
        post(:create, construct_params(custom_fields_hash.merge(item_id: item.display_id, email: user.email, requested_for: user.email)))
        requested_item = Catalog::RequestedItem.where(item_id: item.id).order(created_at: :desc).first
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(requested_item.requested_item_value.requested_item_additional_value.string_ri_51).to eq(req_data[item.fields.first.fields.first.api_name])
      end

      it 'creates a service request with 51 fields, with reordered flow additional field in 1st position saves nil data' do
        allow_any_instance_of(Account).to receive(:catalog_extra_fields?).and_return(true)
        user = add_new_user(@account)
        item = create_service_item(@category.id)
        item.fields = [build_dynamic_one_section_data, build_dynamic_one_section_data]
        item.fields.first.fields.first.column_name = 'string_ri_51'
        item.save!
        req_data = { item.fields.first.api_name => nil }.merge(get_ds_req_item_data_param(item.fields.last))
        custom_fields_hash = Hash.new
        custom_fields_hash['custom_fields'] = {}
        custom_fields_hash['custom_fields'] = custom_fields_hash['custom_fields'].merge(req_data)
        post(:create, construct_params(custom_fields_hash.merge(item_id: item.display_id, email: user.email, requested_for: user.email)))
        requested_item = Catalog::RequestedItem.where(item_id: item.id).order(created_at: :desc).first
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(requested_item.requested_item_value.requested_item_additional_value.string_ri_51).to eq(req_data[item.fields.first.fields.first.api_name])
      end
    end

    private
    def handle_custom_fields_absent_case(params)
      post(:create, construct_params(:email => requester_email(params[:user]), :quantity => "1", :item_id => params[:item_id]))
      if params[:mandatory_field] then
        assert_response(400)
        json_body = JSON.parse(response.body)
        assert((json_body["description"] == "Validation failed"))
        assert(json_body["errors"][0]["code"].include?("missing_field"))
      else
        assert_response(200)
      end
    end
    def handle_custom_fields_present_case(params)
      item = params[:item]
      req_params = if (params[:field_type] == :custom_fields) then
        request_data_for_custom_fields
      else
        request_data_for_section_fields(item)
      end
      post(:create, construct_params(req_params.merge(:email => requester_email(params[:user]), :quantity => "1", :item_id => item.display_id)))
      assert_response(200)
    end
    def request_data_for_section_fields(item)
      req_data = get_ds_req_item_data_param(item.fields.first)
      { "custom_fields" => req_data }
    end
    def request_data_for_custom_fields
      { "custom_fields" => ({ :number => Faker::Number.number(digits: 5), :decimal => Faker::Number.decimal(l_digits: 5), :checkbox => "true" }) }
    end
    def requester_email(user_type)
      (user_type.eql?("agent") ? (@test_agent) : (@requester)).email
    end
    def build_attachment
      attachment = @account.attachments.build(:content => ActionDispatch::Http::UploadedFile.new(:filename => "image.gif".dup, :tempfile => File.new(Rails.root.join("spec/fixtures/files/image.gif"))), :attachable_type => "UserDraft")
      attachment.save
      attachment
    end
    def whitelist_attachment_extension(extensions)
      config = { :whitelisted_attachment_extensions => extensions }
      Config.whitelisted_attachment_extensions = config
      Config.clear_cache_for(:whitelisted_attachment_extensions)
    end
    def clear_whitelist_attachment_extension
      Config.destroy_whitelisted_attachment_extensions!
      Config.clear_cache_for(:whitelisted_attachment_extensions)
    end

    describe '#exclude_unmandated_fields' do
      let(:errors_double) { double('errors') }
      let(:validator_double) do
        double(
          'request_item_validator',
          item_field_name_error: item_field_name_error,
          errors: errors_double
        )
      end
      let(:item_id) { '1' }
      let(:custom_validation_error) { { error_key: :cf_quantity, error_value: :custom_validation, field_name: 'Quantity' } }
      let(:missing_field_error) { { error_key: :cf_name, error_value: :missing_field, field_name: 'Name' } }
      let(:field_exclusions) { { item_id => %w[Quantity Name] } }

      before do
        allow(controller).to receive(:request_item_validator).and_return(validator_double)
        allow(controller).to receive(:service_request_field_unmandate_list).and_return(field_exclusions)
        allow(controller).to receive(:br_exclusion_list).with(field_exclusions, true).and_return(field_exclusions)
      end

      context 'when custom_validation_error_overridden_by_business_rules? is true' do
        let(:item_field_name_error) { { item_id => [custom_validation_error] } }

        it 'calls errors.delete(error_key, :custom_validation) to remove only custom_validation errors for that key' do
          allow(controller).to receive(:custom_validation_error_overridden_by_business_rules?).with(anything, custom_validation_error, item_id).and_return(true)
          allow(controller).to receive(:missing_field_error_overriden_by_business_rules?).with(field_exclusions, custom_validation_error, item_id).and_return(false)
          allow(errors_double).to receive(:delete)

          controller.send(:exclude_unmandated_fields)

          expect(errors_double).to have_received(:delete).with(:cf_quantity, :custom_validation)
        end
      end

      context 'when missing_field_error_overriden_by_business_rules? is true' do
        let(:item_field_name_error) { { item_id => [missing_field_error] } }

        it 'calls errors.delete(error_key) to remove missing_field errors for that key' do
          allow(controller).to receive(:custom_validation_error_overridden_by_business_rules?).with(anything, missing_field_error, item_id).and_return(false)
          allow(controller).to receive(:missing_field_error_overriden_by_business_rules?).with(field_exclusions, missing_field_error, item_id).and_return(true)
          allow(errors_double).to receive(:delete)

          controller.send(:exclude_unmandated_fields)

          expect(errors_double).to have_received(:delete).with(:cf_name)
        end
      end

      context 'when both error types are present and overridden' do
        let(:item_field_name_error) { { item_id => [custom_validation_error, missing_field_error] } }

        it 'calls errors.delete with :custom_validation for the first and delete(key) for the second' do
          allow(controller).to receive(:custom_validation_error_overridden_by_business_rules?).with(anything, custom_validation_error, item_id).and_return(true)
          allow(controller).to receive(:custom_validation_error_overridden_by_business_rules?).with(anything, missing_field_error, item_id).and_return(false)
          allow(controller).to receive(:missing_field_error_overriden_by_business_rules?).with(field_exclusions, custom_validation_error, item_id).and_return(false)
          allow(controller).to receive(:missing_field_error_overriden_by_business_rules?).with(field_exclusions, missing_field_error, item_id).and_return(true)
          allow(errors_double).to receive(:delete)

          controller.send(:exclude_unmandated_fields)

          expect(errors_double).to have_received(:delete).with(:cf_quantity, :custom_validation)
          expect(errors_double).to have_received(:delete).with(:cf_name)
        end
      end
    end
  end
end
