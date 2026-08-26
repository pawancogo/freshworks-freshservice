require_relative '../../spec_helper'
require(Rails.root.join("components/cmdb/spec/helpers/cmdb/asset_association_util_spec_helper.rb"))
require(Rails.root.join('components/ticket/spec/helpers/ticket/requested_items_test_helper.rb'))
require(Rails.root.join("spec/support/config_helper.rb"))
module Cmdb
  RSpec.describe AssetAssociationsController, type: :controller, v2_controller: true do
    routes { Cmdb::Engine.routes }
    include(JsonPattern)
    include(Cmdb::ProductHelper)
    include(Cmdb::CmdbTestHelper)
    include(Cmdb::AssetAssociationUtilSpecHelper)
    include(Ticket::TicketsTestHelper)
    include(Itil::ChangeHelper)
    include(Itil::ProblemHelper)
    include(Itil::ReleaseHelper)
    include(Cmdb::AssetAssociationsTestHelper)
    include(Ticket::RequestedItemsTestHelper)
    include(ControllerTestHelper)
    include(ConfigHelper)
    include(Cmdb::DiscoveryHelper)
    before do
      setup
      stub_private_api
      allow_any_instance_of(Account).to(receive(:msp_enabled?).and_return(false))
      @account.features.cmdb.create unless @account.features.cmdb?
      common_setup
    end

    def common_setup
      @test_requester = @account.users.create(:name => Faker::Name.name, :email => Faker::Internet.email)
      @test_agent = add_test_agent(@account, user_roles_attributes: ([{ role_id: Role.find_by(name: 'IT Agent').id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }]))
      @hardware_ci_type = @account.ci_types.hardware
      @custom_ci_type1 = create_ci_type(:parent_ci_type => @hardware_ci_type.id, :ancestry => @hardware_ci_type.id, :ancestry_depth => 1)
      @custom_ci_type2 = create_ci_type(:parent_ci_type => @custom_ci_type1.id, :ancestry => ("#{@hardware_ci_type.id}/#{@custom_ci_type1.id}"), :ancestry_depth => 2)
      @test_location = create_location
      @test_product = create_itil_product
      @service_category = create_service_category
      set_serial_no_and_asset_state
    end
    def set_serial_no_and_asset_state
      default_type_fields = @hardware_ci_type.ci_type_fields.where(:field_type => (Cmdb::AssetAssociationConfigFields::DEFAULT_TYPE_FIELDS)).index_by(&:field_type)
      @asset_state_field = default_type_fields["default_asset_state"]
      @serial_number_field = default_type_fields["default_serial_number"]
    end
    it("my assets preview in ticket") do
      begin
        (config_item = create_config_item(:user_id => @agent.id)
        get(:my_assets_preview, controller_params(:module_name => "ticket", :asset_association_config => ("[{\"position\": 1, \"name\": \"name\"}, {\"position\": 2, \"name\": \"asset_tag\"}, {\"position\": 3, \"name\": \"ci_type_name\"}, {\"position\": 4, \"type_field_id\": #{@asset_state_field.id}}, {\"position\": 5, \"type_field_id\": #{@serial_number_field.id}}]")))
        assert_response(200)
        expect(asset_default_fields_data(Cmdb::ConfigItem.where(:id => ([config_item.id])))).to(eq(JSON.parse(response.body)["assets"].select do |asset|
          (asset["id"] == config_item.id)
        end)))
      ensure
        clear_preview_assets_test_data(config_item)
      end
    end
    it("my assets labels in ticket") do
      begin
        (config_item = create_config_item(:user_id => @agent.id)
        get(:my_assets_preview, controller_params(:module_name => "ticket", :include_meta => true, :asset_association_config => ("[{\"position\": 1, \"name\": \"name\"}, {\"position\": 2, \"name\": \"asset_tag\"}, {\"position\": 3, \"name\": \"ci_type_name\"}, {\"position\": 4, \"type_field_id\": #{@asset_state_field.id}}, {\"position\": 5, \"type_field_id\": #{@serial_number_field.id}}]")))
        assert_response(200)
        expect(default_fields_labels_array.map { |label| label.stringify_keys }).to(eq(JSON.parse(response.body)["meta"]["labels"]))
        expect(1).to(eq(JSON.parse(response.body)["meta"]["total_count"])))
      ensure
        clear_preview_assets_test_data(config_item)
      end
    end
    it("my assets preview in change") do
      begin
        (config_item = create_config_item(:user_id => @agent.id)
        get(:my_assets_preview, controller_params(:module_name => "change", :include_meta => true, :asset_association_config => ("[{\"position\": 1, \"name\": \"name\"}, {\"position\": 2, \"name\": \"asset_tag\"}, {\"position\": 3, \"name\": \"ci_type_name\"}, {\"position\": 4, \"type_field_id\": #{@asset_state_field.id}}, {\"position\": 5, \"type_field_id\": #{@serial_number_field.id}}]")))
        assert_response(200)
        parsed_response = JSON.parse(response.body)
        expect(asset_default_fields_data(Cmdb::ConfigItem.where(:id => ([config_item.id])))).to(eq(parsed_response["assets"].select { |asset| (asset["id"] == config_item.id) }))
        expect(asset_fields_labels("change").map(&:stringify_keys)).to(eq(parsed_response["meta"]["labels"])))
      ensure
        clear_preview_assets_test_data(config_item)
      end
    end
    it("search preview in ticket") do
      begin
        (@account.ticket_fields.enable_portal_ci_search(@account)
        asset = create_config_item(:name => "Sample Asset", :user_id => @agent.id)
        allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(Search::Utils.wrap_paginate([asset], 1, 0, 1)))
        get(:search_preview, controller_params(:module_name => "ticket", :search_term => asset.name, :asset_association_config => "[{\"position\": 1, \"name\": \"name\"}, {\"position\": 3, \"name\": \"asset_tag\"}, {\"position\": 2, \"name\": \"ci_type_name\"}]"))
        assert_response(200)
        expect(asset.name).to(eq(parse_response(response.body)["assets"].first["name"])))
      ensure
        (@account.ticket_fields.disable_portal_ci_search(@account)
        clear_preview_assets_test_data(asset))
      end
    end
    it("search preview in change") do
      begin
        (Itil::ChangeField.set_ci(@account.id, true, true)
        asset = create_config_item(:name => "Sample Asset", :user_id => @agent.id)
        allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(Search::Utils.wrap_paginate([asset], 1, 0, 1)))
        get(:search_preview, controller_params(:module_name => "change", :search_term => asset.name, :asset_association_config => "[{\"position\": 1, \"name\": \"name\"}, {\"position\": 3, \"name\": \"asset_tag\"}, {\"position\": 2, \"name\": \"ci_type_name\"}]"))
        assert_response(200)
        expect(asset.name).to(eq(parse_response(response.body)["assets"].first["name"])))
      ensure
        (Itil::ChangeField.set_ci(@account.id, false, false)
        clear_preview_assets_test_data(asset))
      end
    end
    it("assets to associate with improper params") do
      get(:assets_to_associate, controller_params(:entity => "dashboard", :entity_id => 100, :user_id => "value"))
      assert_response(400)
      match_json([bad_request_error_pattern("entity", :"It should be one of these values: 'ticket,problem,change,release,contract'", :code => :invalid_value), bad_request_error_pattern("user_id", :datatype_mismatch, :expected_data_type => "Positive Integer", :code => :datatype_mismatch)])
    end
    it("assets to associate with invalid ticket and user id") do
      invalid_ticket_dis_id = (Helpdesk::Ticket.maximum(:display_id) + 1)
      invalid_user_id = (User.maximum(:id) + 1)
      get(:assets_to_associate, controller_params(:entity => "ticket", :entity_id => invalid_ticket_dis_id, :user_id => invalid_user_id))
      assert_response(400)
      match_json([bad_request_error_pattern("entity_id", :invalid_id, :code => :invalid_value, :id => invalid_ticket_dis_id), bad_request_error_pattern("user_id", :invalid_user_id, :code => :invalid_value)])
    end
    it("assets to associate with invalid asset type id") do
      invalid_asset_type_id = (Cmdb::CiType.maximum(:id) + 1)
      get(:assets_to_associate, controller_params(:entity => "ticket", :asset_type_id => invalid_asset_type_id))
      assert_response(400)
      match_json([bad_request_error_pattern("asset_type_id", :invalid_ci_type, :code => :invalid_value, :ci_type => invalid_asset_type_id)])
    end
    ["ticket", "problem", "change", "release", "contract"].each do |entity|
      define_method("test_assets_to_associate_with_default_fields_and_pagination_for_#{entity}") do
        begin
          (login_as(@test_agent)
          entity_record = create_entity_record(entity)
          assets = []
          4.times do |i|
            (assets << create_config_item(:name => ("test_asset_details_#{i}"), :asset_tag => ("ATag-#{i}"), :ci_type_id => @hardware_ci_type.id, :location_id => @test_location.id, :agent_id => @test_agent.id))
          end
          get(:assets_to_associate, controller_params(:entity => entity, :entity_id => entity_record.display_id, :include_meta => true, :per_page => 2, :page => 2))
          assert_response(200)
          actual_response = parse_response(response.body)
          expected_response = assets_list_response_pattern(default_asset_fields_data_for_agent(assets[(0..1)]), :labels => assets_fields_label(Cmdb::AssetAssociationConfigFields.default_config(:agent_portal)), :total_count => 4)
          expect(expected_response).to(eq(actual_response)))
        ensure
          (clear_agent_request_store_values(entity)
          entity_record.destroy
          destroy_test_assets(assets))
        end
      end
    end
    ["ticket", "problem", "change", "release", "contract"].each do |entity|
      define_method("test_assets_to_associate_with_default_fields_on_multiworkspace_for_#{entity}") do
        begin
          (login_as(@test_agent)
          entity_record = create_entity_record(entity)
          assets = []
          2.times do |i|
            (assets << create_config_item(:name => ("test_asset_details_#{i}"), :asset_tag => ("ATag-#{i}"), :ci_type_id => @hardware_ci_type.id, :location_id => @test_location.id, :agent_id => @test_agent.id, :workspace_id => (i + 1)))
          end
          allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
          get(:assets_to_associate, controller_params(:entity => entity, :entity_id => entity_record.display_id, :include_meta => true))
          expected_response = assets_list_response_pattern(default_asset_fields_data_for_agent(assets[(0..1)]), :labels => assets_fields_label(Cmdb::AssetAssociationConfigFields.default_config(:agent_portal)), :total_count => 2)
          assert_assets_to_associate_response(expected_response))
        ensure

          clear_agent_request_store_values(entity)
          entity_record.destroy
          destroy_test_assets(assets)
        end
      end
    end
    ["ticket", "problem", "change", "release", "contract"].each do |entity|
      define_method("test_assets_to_associate_for_#{entity}_on_single_workspace_account_with_workspace_field_configured") do
        begin
          (login_as(@test_agent)
          entity_record = create_entity_record(entity)
          assets = []
          2.times do |i|
            (assets << create_config_item(:name => ("test_asset_details_#{i}"), :asset_tag => ("ATag-#{i}"), :ci_type_id => @hardware_ci_type.id, :location_id => @test_location.id, :agent_id => @test_agent.id, :workspace_id => (i + 1)))
          end
          personalise_columns = [{ :name => "name", :position => 1 }, { :name => "workspace_id", :position => 2 }, { :name => "location_name", :position => 3 }]
          create_agent_personalised_column_view(entity, @test_agent.id, personalise_columns)
          allow(Workspace).to(receive(:multi_workspace_mode?).and_return(false))
          get(:assets_to_associate, controller_params(:entity => entity, :entity_id => entity_record.display_id, :include_meta => true))
          personalise_columns_without_workspace = personalise_columns.reject { |field| field[:name].eql?("workspace_id") }
          expected_response = assets_list_response_pattern([{ :id => assets[1].id, :display_id => assets[1].display_id, :name => assets[1].name, :used_by => ((assets[1].used_by or "--")), :location_name => @test_location.name }, { :id => assets[0].id, :display_id => assets[0].display_id, :name => assets[0].name, :used_by => ((assets[0].used_by or "--")), :location_name => @test_location.name }], :labels => assets_fields_label(personalise_columns_without_workspace), :total_count => 2)
          assert_assets_to_associate_response(expected_response))
        ensure

          clear_agent_request_store_values(entity)
          destroy_agent_personalised_column_view(entity, @test_agent.id)
          entity_record.destroy
          destroy_test_assets(assets)
        end
      end
    end
    ["ticket", "problem", "change", "release", "contract"].each do |entity|
      define_method("test_ci_type_assets_to_associate_for_#{entity}_with_personalised_fields") do
        begin
          (entity_record = create_entity_record(entity)
          assets = []
          2.times do |i|
            (assets << create_config_item(:name => ("test_asset_details_#{i}"), :asset_tag => ("ATag-#{i}"), :ci_type_id => instance_variable_get("@custom_ci_type#{(i + 1)}").id, :location_id => @test_location.id, :agent_id => @agent.id, :level_field_attributes => ({ "product_#{@hardware_ci_type.id}" => @test_product.id })))
          end
          personalise_columns = [{ :name => "name", :position => 1 }, { :name => "location_name", :position => 2 }, { :type_field_id => type_field_id("Asset State"), :position => 3 }, { :type_field_id => type_field_id("Product"), :position => 4 }]
          create_agent_personalised_column_view(entity, @agent.id, personalise_columns)
          get(:assets_to_associate, controller_params(:entity => entity, :entity_id => entity_record.display_id, :asset_type_id => @custom_ci_type1.id))
          actual_response = parse_response(response.body)
          expected_response = assets_list_response_pattern([{ :id => assets[1].id, :display_id => assets[1].display_id, :used_by => ((assets[1].used_by or "--")), :name => assets[1].name, :location_name => @test_location.name, :"asset_state_#{@hardware_ci_type.id}" => assets[1].state_name, :"product_#{@hardware_ci_type.id}" => @test_product.name }, { :id => assets[0].id, :display_id => assets[0].display_id, :used_by => ((assets[0].used_by or "--")), :name => assets[0].name, :location_name => @test_location.name, :"asset_state_#{@hardware_ci_type.id}" => assets[0].state_name, :"product_#{@hardware_ci_type.id}" => @test_product.name }])
          expect(expected_response).to(eq(actual_response)))
        ensure
          (clear_agent_request_store_values(entity)
          destroy_agent_personalised_column_view(entity, @agent.id)
          entity_record.destroy
          destroy_test_assets(assets))
        end
      end
    end
    ["ticket", "problem", "change", "release", "contract"].each do |entity|
      define_method("test_assets_to_associate_with_exclude_assets_for_#{entity}") do
        begin
          (entity_record = create_entity_record(entity)
          exclude_asset = create_config_item(:name => "exclude_test_asset", :asset_tag => "ATag-0", :ci_type_id => @custom_ci_type1.id, :location_id => @test_location.id)
          if entity.eql?("contract") then
            entity_record.contract_items.create(:item_id => exclude_asset.id)
          else
            entity_record.cmdb_requests.create(:item_id => exclude_asset.id)
          end
          display_asset = create_config_item(:name => "test_asset", :asset_tag => "ATag-1", :ci_type_id => @custom_ci_type2.id, :location_id => @test_location.id)
          get(:assets_to_associate, controller_params(:entity => entity, :entity_id => entity_record.display_id, :asset_type_id => @custom_ci_type1.id))
          actual_response = parse_response(response.body)
          expected_response = assets_list_response_pattern(default_asset_fields_data_for_agent([display_asset]))
          expect(expected_response).to(eq(actual_response)))
        ensure
          (clear_agent_request_store_values(entity)
          entity_record.destroy
          destroy_test_assets([exclude_asset, display_asset]))
        end
      end
    end

    %w( ticket problem change release contract ).each do |entity|
    end

    ["ticket", "change", "problem", "release", "contract"].each do |entity|
      define_method("test_assets_to_associate_with_default_fields_for_#{entity}_with_filter") do
        begin
          (login_as(@test_agent)
          entity_record = create_entity_record(entity)
          assets, asset_count = [], 2
          asset_count.times do |i|
            (assets << create_config_item(:name => ("test_asset_details_#{i}"), :asset_tag => ("ATag-#{i}"), :ci_type_id => @hardware_ci_type.id, :location_id => @test_location.id, :agent_id => @test_agent.id, :asset_state => (Cmdb::CmdbHelper::IN_USE)))
          end
          setup_agent_asset_filter(entity, assets)
          get(:assets_to_associate, controller_params(:entity => entity, :entity_id => entity_record.display_id, :include_meta => true))
          expected_response = assets_list_response_pattern(default_asset_fields_data_for_agent(assets), :labels => assets_fields_label(Cmdb::AssetAssociationConfigFields.default_config(:agent_portal)), :total_count => asset_count)
          assert_assets_to_associate_response(expected_response))
        ensure
          (cleare_agent_asset_filter
          cleare_populated_data(entity, entity_record, assets))
        end
      end
    end
    ["ticket", "change", "problem", "release", "contract"].each do |entity|
      define_method("test_ci_type_assets_to_associate_for_#{entity}_with_filter_with_personalised_fields") do
        begin
          (entity_record = create_entity_record(entity)
          assets, asset_count = [], 2
          asset_count.times do |i|
            (assets << create_config_item(:name => ("test_asset_details_#{i}"), :asset_tag => ("ATag-#{i}"), :ci_type_id => instance_variable_get("@custom_ci_type#{(i + 1)}").id, :location_id => @test_location.id, :agent_id => @agent.id, :level_field_attributes => ({ "product_#{@hardware_ci_type.id}" => @test_product.id }), :asset_state => (Cmdb::CmdbHelper::IN_USE)))
          end
          personalise_columns = [{ :name => "name", :position => 1 }, { :name => "location_name", :position => 2 }, { :type_field_id => type_field_id("Asset State"), :position => 3 }, { :type_field_id => type_field_id("Product"), :position => 4 }]
          create_agent_personalised_column_view(entity, @agent.id, personalise_columns)
          setup_agent_asset_filter(entity, assets)
          get(:assets_to_associate, controller_params(:entity => entity, :entity_id => entity_record.display_id, :asset_type_id => @custom_ci_type1.id))
          expected_response = assets_list_response_pattern([{ :id => assets[1].id, :display_id => assets[1].display_id, :used_by => ((assets[1].used_by or "--")), :name => assets[1].name, :location_name => @test_location.name, :"asset_state_#{@hardware_ci_type.id}" => assets[1].state_name, :"product_#{@hardware_ci_type.id}" => @test_product.name }, { :id => assets[0].id, :display_id => assets[0].display_id, :used_by => ((assets[0].used_by or "--")), :name => assets[0].name, :location_name => @test_location.name, :"asset_state_#{@hardware_ci_type.id}" => assets[0].state_name, :"product_#{@hardware_ci_type.id}" => @test_product.name }])
          assert_assets_to_associate_response(expected_response))
        ensure
          (cleare_agent_asset_filter
          cleare_populated_data(entity, entity_record, assets))
        end
      end
    end
    describe 'asset source fields' do
      before_all do
        Account.current.config_items.destroy_all
      end
      it('should create column personalization with asset source fields') do
        begin
          payload = [{ name: 'name', position: 1 }, { name: 'group_name', position: 2 }, { type_field_id: @account.ci_type_fields.first.id, position: 3 }, { name: 'author_type', position: 4 }, { name: 'created_user_name', position: 5 }, { name: 'last_updated_source', position: 6 }, { name: 'last_updated_user_name', position: 7 }]
          put(:personalise_columns, construct_params(module: 'ticket', fields: payload))
          actual_response = JSON.parse(response.body)
          expect(actual_response['fields']).to eq(payload.map(&:stringify_keys))
        ensure
          destroy_agent_personalised_column_view('ticket', @agent.id)
        end
      end
      it('should update column personalization with asset source fields') do
        begin
          FactoryBot.create(:personalised_columns_view, user_id: @agent.id, account_id: @account.id)
          payload = [{ name: 'name', position: 1 }, { name: 'group_name', position: 2 }, { type_field_id: @account.ci_type_fields.first.id, position: 3 }, { name: 'last_updated_source', position: 4 }, { name: 'last_updated_user_name', position: 5 }, { name: 'author_type', position: 6 }, { name: 'created_user_name', position: 7 } ]
          put(:personalise_columns, construct_params( module: 'ticket', fields:  payload))
          actual_response = JSON.parse(response.body)
          expect(actual_response['fields']).to eq(payload.map(&:stringify_keys))
        ensure
          destroy_agent_personalised_column_view('ticket', @agent.id)
        end
      end
      it('should preview assets in ticket with asset source fields') do
        begin
          scan_agent = create_scan_agent('windows', nil, true)
          user_created_asset = create_config_item(user_id: @agent.id, author_id: @agent.id, author_type: Cmdb::CmdbHelper::USER_AUTHOR)
          user_created_asset.update_columns(last_updated_source: Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR, last_updated_source_id: scan_agent.id)
          discovery_created_asset = create_config_item(user_id: @agent.id, author_id: scan_agent.id, author_type: Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR)
          discovery_created_asset.update_columns(last_updated_source: Cmdb::CmdbHelper::USER_AUTHOR, last_updated_source_id: @agent.id)
          get(:my_assets_preview, controller_params(module_name: 'ticket', asset_association_config: ([{name:'name', position:1}, {name: 'group_name', position: 2}, {type_field_id: 1, position: 3}, {name: 'author_type', position: 4}, {name: 'created_user_name', position: 5}, {name: 'last_updated_source', position: 6}, {name: 'last_updated_user_name', position: 7}].to_json)))
          assert_response(200)
          actual_response = JSON.parse(response.body)['assets']
          expect(actual_response[1]['author_type']).to eq(user_created_asset.created_by_source)
          expect(actual_response[1]['created_user_name']).to eq(user_created_asset.created_user_name)
          expect(actual_response[1]['last_updated_source']).to eq(user_created_asset.last_updated_by_source)
          expect(actual_response[1]['last_updated_user_name']).to eq('--')
          expect(actual_response[0]['author_type']).to eq(discovery_created_asset.created_by_source)
          expect(actual_response[0]['created_user_name']).to eq('--')
          expect(actual_response[0]['last_updated_source']).to eq(discovery_created_asset.last_updated_by_source)
          expect(actual_response[0]['last_updated_user_name']).to eq(discovery_created_asset.last_updated_user_name)
        ensure
          destroy_test_assets([user_created_asset, discovery_created_asset])
        end
      end
      %w( ticket problem change release contract ).each do |entity|
      end
    end
    after do
      Wf::PersonalisedColumnsView.where(:filter_type_id => Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:asset_association_filter]).destroy_all
      @test_requester.destroy
      Cmdb::ConfigItem.where(:ci_type_id => ([@custom_ci_type1.id, @custom_ci_type2.id])).destroy_all
      Cmdb::CiType.where(:id => ([@custom_ci_type1.id, @custom_ci_type2.id])).destroy_all
      @test_location.destroy
      @service_category.destroy
      @test_product.destroy
    end
    private
    def create_entity_record(entity)
      case entity
      when "ticket" then
        ticket_params = { :requester_id => @test_requester.id, :description => Faker::Lorem.paragraph, :subject => Faker::Lorem.words(number: 10).join(" "), :type => "Incident", :responder_id => @agent.id }
        create_ticket(ticket_params)
      when "problem" then
        create_problem
      when "change" then
        create_change
      when "release" then
        create_release
      when "contract" then
        test_vendor = Itil::Vendor.new(:name => ("test_vendor_#{Time.now.to_i}"))
        test_vendor.save(:validate => false)
        create_contract(:vendor_id => test_vendor.id, :current_data_attributes => ({}))
      end
    end
    def create_user_assets_with_custom_field
      user_assets = []
      (user_assets << create_config_item(:name => "test_asset_details_0", :asset_tag => "ATag-0", :ci_type_id => @custom_ci_type1.id, :location_id => @test_location.id, :user_id => @test_requester.id, :level_field_attributes => ({ @custom_text_field.name => "text field data1" })))
      (user_assets << create_config_item(:name => "test_asset_details_1", :asset_tag => "ATag-1", :ci_type_id => @custom_ci_type1.id, :user_id => @test_requester.id, :level_field_attributes => ({ @custom_text_field.name => "text field data2" })))
      user_assets
    end
    def create_permanent_assets
      permanent_assets = [create_config_item(:name => "test_permanent_asset1", :asset_tag => "ATag-0", :ci_type_id => @custom_ci_type1.id, :user_id => @test_requester.id, :location_id => @test_location.id, :usage_type => Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.key("permanent"))]
      (permanent_assets << create_config_item(:name => "test_permanent_asset2", :asset_tag => "ATag-1", :ci_type_id => @custom_ci_type2.id, :user_id => @test_requester.id, :location_id => @test_location.id, :usage_type => Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.key("permanent")))
      permanent_assets
    end
    def setup_agent_asset_filter(module_name, assets, total_count = nil)
      total_count ||= assets.count
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(Search::Utils.wrap_paginate(assets, 1, 0, total_count))
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:total_entries).and_return(total_count)
      create_or_update_config(:agent_asset_association_filter, "#{module_name}".to_sym => ("-state_name: '#{Cmdb::CmdbHelper::DEFAULT_CI_ASSET_STATES.key("retired")}'"))
    end
    def cleare_agent_asset_filter(workspace_id = nil)
      Config.find_by(:account_id => @account.id, :config_type => Config::TYPES[:agent_asset_association_filter], :workspace_id => workspace_id)&.destroy
      Config.clear_cache_for(:agent_asset_association_filter)
    end
    def cleare_populated_data(entity, entity_record, assets)
      clear_agent_request_store_values(entity)
      entity_record&.destroy
      destroy_agent_personalised_column_view(entity, @agent.id)
      destroy_test_assets(assets) if assets.present?
    end
    def personalised_fields_data_user_assets(assets)
      [{ :id => assets[1].id, :display_id => assets[1].display_id, :used_by => ((assets[1].used_by or "--")), :name => assets[1].name, :location_name => "--", :"#{@custom_text_field.name}" => "text field data2" },
      { :id => assets[0].id, :display_id => assets[0].display_id, :used_by => ((assets[0].used_by or "--")), :name => assets[0].name, :location_name => @test_location.name, :"#{@custom_text_field.name}" => "text field data1" }]
    end
    def clear_preview_assets_test_data(config_item)
      config_item.destroy
      clear_requester_request_store_value
    end
  end
end
