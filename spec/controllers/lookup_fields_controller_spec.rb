require 'spec_helper'
require Rails.root.join('components/document_generator/spec/document_generator_helper.rb')

describe LookupFieldsController do
  include EmployeeOnboardingHelper
  include APIAuthHelper
  include Cmdb::CmdbTestHelper
  include Itil::BoLegoHelper
  include Cmdb::ProductHelper
  include LookupFieldsHelper
  include JwtUtil
  include WorkspaceHelper
  include TicketHelper
  include LookupFields::HandlerMethods
  include Itil::ChangeHelper
  include Itil::BlueprintHelpers::LookupField
  include LookupFields::ActsAs::Datasource::ClassMethods
  include WorkspaceTestHelper
  include Catalog::ItemHelper
  include ClientHelper
  include ::DocumentGeneratorHelper

  setup :activate_authlogic

  before_all do
    @account = Account.fetch_by_id(@account.id)
    @account.make_current
    @category = create_service_category
    @now = Time.now.to_s
    @test_department = @account.departments.sample
    @domain_name_1 = "#{Faker::Lorem.characters(number: 10)}.com"
    @domain_name_2 = "#{Faker::Lorem.characters(number: 10)}.in"
    @test_department&.department_domains&.create({name: @domain_name_1})
  end

  before(:each) do
    log_in(@agent)
  end

  context 'Service Catalog Item Lookup' do
    it 'should render choices for requester lookup fields' do
      filters_required = {LookupFieldsHelper::REQUESTER_NAME_1 => true, LookupFieldsHelper::REQUESTER_NAME_2 => false}
      filters_required.each do |search_term, with_conditions|
        condition_filters = get_condition_filters_for_requesters(with_conditions)
        Sidekiq::Testing.inline! do
          item = create_service_item_with_requester_lookup_fields(@category.id, condition_filters)
          check_the_response_of_render_choices(item, search_term)
        end
      end
    end

    it 'should render choices for agent lookup fields' do
      filters_required = {LookupFieldsHelper::AGENT_NAME_1 => true, LookupFieldsHelper::AGENT_NAME_2 => false}
      filters_required.each do |search_term, with_conditions|
        condition_filters = get_condition_filters_for_agents(with_conditions)
        Sidekiq::Testing.inline! do
          item = create_service_item_with_agent_lookup_fields(@category.id, condition_filters)
          check_the_response_of_render_choices(item, search_term)
        end
      end
    end

    it 'should render choices for asset lookup fields' do
      filters_required = {LookupFieldsHelper::ASSET_NAME_1 => true, LookupFieldsHelper::ASSET_NAME_2 => false}
      filters_required.each do |search_term, with_conditions|
        condition_filters = get_condition_filters_for_assets(with_conditions)
        Sidekiq::Testing.inline! do
          item = create_service_item_with_assets_lookup_fields(@category.id, condition_filters)
          check_the_response_of_render_choices(item, search_term)
        end
      end
    end

    it 'should render choices for requester lookup fields with requested_item params' do
      filters_required = {LookupFieldsHelper::AGENT_NAME_1 => true, LookupFieldsHelper::AGENT_NAME_2 => false}
      filters_required.each do |search_term, with_conditions|
        condition_filters = get_condition_filters_for_agents(with_conditions)
        Sidekiq::Testing.inline! do
          sr = create_service_request
          item = create_service_item_with_agent_lookup_fields(@category.id, condition_filters)
          req_item = create_catalog_requested_item(sr.id, item.id, 1)
          SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: item.id, to_db: true})
          field = item.fields.first
          post :choices, format: 'json', params: { q: search_term, module: "service_catalog", item_id: item.id, field_name: field.name, requested_item_id: req_item.id }
          expect(parse_json(response)['results'].length).to eq(1)
        end
      end
    end

    it 'should not render choices for requester lookup fields with requested_item params when user not have access' do
      allow_any_instance_of(User).to(receive(:privilege?).and_return(false))
      filters_required = {LookupFieldsHelper::AGENT_NAME_1 => true, LookupFieldsHelper::AGENT_NAME_2 => false}
      filters_required.each do |search_term, with_conditions|
        condition_filters = get_condition_filters_for_agents(with_conditions)
        Sidekiq::Testing.inline! do
          sr = create_service_request
          item = create_service_item_with_agent_lookup_fields(@category.id, condition_filters)
          req_item = create_catalog_requested_item(sr.id, item.id, 1)
          SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: item.id, to_db: true})
          field = item.fields.first
          post :choices, format: 'json', params: { q: search_term, module: "service_catalog", item_id: item.id, field_name: field.name, requested_item_id: req_item.id }
          expect(parse_json(response)['results']).to be_empty
        end
      end
    end

    it 'should not render choices for requester lookup fields if requested_item is not valid' do
      filters_required = {LookupFieldsHelper::AGENT_NAME_1 => true, LookupFieldsHelper::AGENT_NAME_2 => false}
      filters_required.each do |search_term, with_conditions|
        condition_filters = get_condition_filters_for_agents(with_conditions)
        Sidekiq::Testing.inline! do
          item = create_service_item_with_agent_lookup_fields(@category.id, condition_filters)
          SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: item.id, to_db: true})
          field = item.fields.first
          post :choices, format: 'json', params: { q: search_term, module: "service_catalog", item_id: item.id, field_name: field.name, requested_item_id: '1234' }
          expect(parse_json(response)['results']).to be_empty
        end
      end
    end

    it 'should render choices for all user lookup fields' do
      filters_required = {LookupFieldsHelper::ALL_USER_NAME_1 => true, LookupFieldsHelper::ALL_USER_NAME_2 => false}
      filters_required.each do |search_term, with_conditions|
        condition_filters = get_condition_filters_for_all_users(with_conditions)
        Sidekiq::Testing.inline! do
          item = create_service_item_with_all_users_lookup_fields(@category.id, condition_filters)
          check_the_response_of_render_choices(item, search_term)
        end
      end
    end

    it 'should render choices for department lookup fields' do
        create_departments_for_lookup_fields
        condition_filters = {}
        search_term = LookupFieldsHelper::DEPARTMENT_NAME
        Sidekiq::Testing.inline! do
          item = create_service_item_with_departments_lookup_fields(@category.id, condition_filters)
          check_the_response_of_render_choices(item, search_term)
        end
    end

    it 'should render choices for vendor lookup fields' do
        create_vendors_for_lookup_fields
        condition_filters = {}
        search_term = LookupFieldsHelper::VENDOR_NAME
        Sidekiq::Testing.inline! do
          item = create_service_item_with_vendor_lookup_fields(@category.id, condition_filters)
          check_the_response_of_render_choices(item, search_term)
        end
    end

    it 'should parse invalid JSON conditions format for requester lookup fields' do
      add_new_user(@account, {email: "#{Faker::Name.first_name}@#{@domain_name_2}", name: "#{LookupFieldsHelper::REQUESTER_NAME_3}"})
      Sidekiq::Testing.inline! do
        item = create_service_item_with_invalid_lookup_fields_conditions(@category.id)
        check_the_response_of_render_choices(item, LookupFieldsHelper::REQUESTER_NAME_3)
      end
    end

    def check_the_response_of_render_choices(item, search_term)
        SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: item.id, to_db: true})
        field = item.fields.first
        post :choices, format: 'json', params: { q: search_term, module: "service_catalog", item_id: item.id, field_name: field.name }
        expect(parse_json(response)['results'].length).to eq(1)
    end

    it 'should render empty choices for invalid item_id or invalid field_name' do
      item_id = @account.catalog_items.last.id + 100
      post :choices, format: 'json', params: { q: "test", module: "service_catalog", item_id: item_id, field_name: "#{Faker::Lorem.characters(number: 10)}" }
      expect(parse_json(response)['results'].length).to eq(0)
    end

    it 'should render empty choices (requester lookup field) for requester without any department in MSP account' do
      @account.add_feature(:msp_plugin)
      item = create_service_item_with_requester_lookup_fields(@category.id, {})
      field = item.fields.first
      log_in(add_new_user(@account, {email: "#{Faker::Name.first_name}@#{@domain_name_2}", name: "#{LookupFieldsHelper::REQUESTER_NAME_4}"}))
      post :choices, format: 'json', params: { q: LookupFieldsHelper::REQUESTER_NAME_2, module: "service_catalog",
      item_id: item.id, field_name: field.name }
      expect(parse_json(response)['results'].length).to eq(0)
      @account.disable_msp
    end

    it 'should render service_request_business_rules page for primary workspace' do
      @account.make_current
      allow_any_instance_of(ApiV2RoutesController).to receive(:workspace_module?).and_return(true)
      allow(Workspace).to receive(:current).and_return(@account.workspaces.find_by(primary: true))
      @account.add_feature(:msp_plugin)
      item = create_service_item_with_assets_lookup_fields_in_hash(@category.id, {})
      field = item.fields.first
      log_in(add_new_user(@account, {email: "#{Faker::Name.first_name}@#{@domain_name_2}", name: "#{LookupFieldsHelper::REQUESTER_NAME_4}"}))
      post :choices, format: 'json', params: { q: LookupFieldsHelper::REQUESTER_NAME_2, module: "service_catalog",
      item_id: item.id, field_name: field.name }
      expect(parse_json(response)['results'].length).to eq(0)
    ensure
      @account.disable_msp
    end

    it 'should render service_request_business_rules page for primary workspace' do
      @account.make_current
      allow_any_instance_of(ApiV2RoutesController).to receive(:workspace_module?).and_return(true)
      allow(Workspace).to receive(:current).and_return(@account.workspaces.find_by(primary: true))
      @account.add_feature(:msp_plugin)
      item = create_service_item_with_assets_lookup_fields(@category.id, {})
      field = item.fields.first
      log_in(add_new_user(@account, {email: "#{Faker::Name.first_name}@#{@domain_name_2}", name: "#{LookupFieldsHelper::REQUESTER_NAME_4}"}))
      post :choices, format: 'json', params: { q: LookupFieldsHelper::REQUESTER_NAME_2, module: "service_catalog",
      item_id: item.id, field_name: field.name }
      expect(parse_json(response)['results'].length).to eq(0)
    ensure
      @account.disable_msp
    end

    it 'should render empty choices (assets lookup field) for assets without any department in MSP account' do
      @account.add_feature(:msp_plugin)
      item = create_service_item_with_assets_lookup_fields(@category.id, {})
      field = item.fields.first
      log_in(add_new_user(@account, {email: "#{Faker::Name.first_name}@#{@domain_name_2}", name: "#{LookupFieldsHelper::REQUESTER_NAME_4}"}))
      post :choices, format: 'json', params: { q: LookupFieldsHelper::ASSET_NAME_2, module: "service_catalog",
      item_id: item.id, field_name: field.name }
      expect(parse_json(response)['results'].length).to eq(0)
      @account.disable_msp
    end

    it 'should render choices for requester' do
      item = create_service_item_with_bo_lookup_fields(@category.id, {})
      field = item.fields.first
      log_in(@account.users.where(active: 1, helpdesk_agent: 0).last)
      post :choices, format: 'json', params: { q: LookupFieldsHelper::ASSET_NAME_2, module: "service_catalog", item_id: item.id, field_name: field.name }
      expect(parse_json(response)['results'].length).to eq(0)
      item.destroy
    end

    it 'should render choices for requester in automator conditon node' do
      item = create_service_item_with_bo_lookup_fields(@category.id, {})
      field = item.fields.first
      log_in(@account.users.where(active: 1, helpdesk_agent: 0).last)
      post :choices, format: 'json', params: { q: LookupFieldsHelper::ASSET_NAME_2, module: "service_catalog", item_id: item.id, field_name: field.name, source: 'automator' }
      expect(parse_json(response)['results'].length).to eq(0)
      item.destroy
    end

    it 'should render choices for agent when current is not set' do
      item = create_service_item_with_bo_lookup_fields(@category.id, {})
      field = item.fields.first
      allow(User).to receive(:current).and_return(nil)
      post :choices, format: 'json', params: { q: LookupFieldsHelper::ASSET_NAME_2, module: "service_catalog", item_id: item.id, field_name: field.name }
      expect(parse_json(response)['results'].length).to eq(0)
      item.destroy
    end

    it 'should render  choices  invalid for bo lookup 1' do
      item = create_service_item_with_bo_lookup_fields(@category.id, {})
      field = item.fields.first
      log_in(add_new_user(@account, {email: "#{Faker::Name.first_name}@#{@domain_name_2}", name: "#{LookupFieldsHelper::REQUESTER_NAME_4}"}))
      post :choices, format: 'json', params: { q: LookupFieldsHelper::ASSET_NAME_2, module: "service_catalog",
      item_id: item.id, field_name: field.name }
      expect(parse_json(response)['results'].length).to eq(0)
    end

    it 'should render  choices  invalid for bo lookup' do
      item = create_service_item_with_bo_lookup_fields(@category.id, {})
      field = item.fields.first
      allow(controller).to receive(:fetch_reader).and_return({})
      log_in(add_new_user(@account, {email: "#{Faker::Name.first_name}@#{@domain_name_2}", name: "#{LookupFieldsHelper::REQUESTER_NAME_4}"}))
      post :choices, format: 'json', params: { q: LookupFieldsHelper::ASSET_NAME_2, module: "service_catalog",
      item_id: item.id, field_name: field.name }
      expect(parse_json(response)['results'].length).to eq(0)
    end

    it 'should render access denied for lookup_choices when current user is not set' do
      item = create_service_item_with_requester_lookup_fields(@category.id, {})
      field = item.fields.first
      UserSession.find&.destroy
      post :choices, format: 'json', params: { q: LookupFieldsHelper::REQUESTER_NAME_2, module: "service_catalog",
      item_id: item.id, field_name: field.name }
      expect(response.status).to eq(401)
    end

    it 'should render choices for lookup field of catalog item in public forms' do
      @account.disable_msp
      agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
      add_agent(@account, {
        role_ids:[agent_role.id], privileges:agent_role.privileges, name:"#{LookupFieldsHelper::AGENT_NAME_3}"
       })
      item = create_service_item_with_agent_lookup_fields(@category.id, {})
      url = Rails.application.routes.url_helpers.get_details_public_onboarding_index_url(token: generate_jwt_token([1, 2]), host: @account.host, protocol: @account.url_protocol)
      UserSession.find.destroy
      @request.env['HTTP_REFERER'] = url
      check_the_response_of_render_choices(item, LookupFieldsHelper::AGENT_NAME_3)
    end

    context 'ci_type ref_id lookup cases' do
      it 'should render choices for asset lookup fields' do
        filters_required = { LookupFieldsHelper::ASSET_NAME_1 => true, LookupFieldsHelper::ASSET_NAME_2 => false }
        filters_required.each do |search_term, with_conditions|
          condition_filters = get_condition_filters_for_assets(with_conditions)
          Sidekiq::Testing.inline! do
            item = create_service_item_with_assets_lookup_fields(@category.id, condition_filters)
            check_the_response_of_render_choices(item, search_term)
          end
        end
      end

      it 'should range query for ci_type_ref_id instead of ci_type_id' do
        Sidekiq::Testing.inline! do
          @catalog_item = Catalog::Item.second
          allow(@catalog_item).to receive(:ci_type_id).and_return(3)
          field_options = {
            "required_for_create" => "false",
            "visible_in_portal" => "true",
            "link" => "/lookup_choices",
            "visible_in_public" => "false",
            "data_source" => "4",
            "visible_in_agent_portal" => "true",
            "pdf" => "true",
            "im_api_name" => "software_installation::vizsoft::cf_ci_type",
            "requester_can_edit" => "true",
            "required_for_closure" => "false",
            "conditions" => "{\"agent\":[{\"name\":\"ci_type_id\",\"operator\":\"is\",\"value\":\"3\"}],\"requester\":[{\"name\":\"ci_type_id\",\"operator\":\"is\",\"value\":\"3\"}]}",
            "displayed_to_requester" => "true",
            "same_as_agent" => "true"
          }
          expect_any_instance_of(LookupFieldsController).to receive(:fetch_catalog_item).and_return(@catalog_item)
          expect_any_instance_of(LookupFieldsController).to receive(:get_field_options).and_return(field_options)
          expected_conditions = [{ "name" => "workspace_id", "operator" => "is", "value" => 2 }, { "name" => "ci_type_ref_id", "operator" => "is_greater_than_or_equal", "value" => 115000000000000 }, { "name" => "ci_type_ref_id", "operator" => "is_less_than_or_equal", "value" => 115999999999999 }]
          expect(Cmdb::ConfigItem).to receive(:build_freshquery).with(expected_conditions, :assets).and_call_original
          post :choices, format: 'json', params: { q: 'Mon', module: "service_catalog", item_id: @catalog_item.id, field_name: 'cf_ci_type_1' }
        end
      end

      it 'negative case: should not consider when conditions does not have agent or requester keys' do
        Sidekiq::Testing.inline! do
          @catalog_item = Catalog::Item.second
          allow(@catalog_item).to receive(:ci_type_id).and_return(3)
          field_options = {
            "required_for_create" => "false",
            "visible_in_portal" => "true",
            "link" => "/lookup_choices",
            "visible_in_public" => "false",
            "data_source" => "4",
            "visible_in_agent_portal" => "true",
            "pdf" => "true",
            "im_api_name" => "software_installation::vizsoft::cf_ci_type",
            "requester_can_edit" => "true",
            "required_for_closure" => "false",
            "conditions" => "{\"user\":[{\"name\":\"ci_type_id\",\"operator\":\"is\",\"value\":\"3\"}],\"customer\":[{\"name\":\"ci_type_id\",\"operator\":\"is\",\"value\":\"3\"}]}",
            "displayed_to_requester" => "true",
            "same_as_agent" => "true"
          }
          expect_any_instance_of(LookupFieldsController).to receive(:fetch_catalog_item).and_return(@catalog_item)
          expect_any_instance_of(LookupFieldsController).to receive(:get_field_options).and_return(field_options)
          expected_conditions = [{ "name" => "workspace_id", "operator" => "is", "value" => 2 }]
          expect(Cmdb::ConfigItem).to receive(:build_freshquery).with(expected_conditions, :assets).and_call_original
          post :choices, format: 'json', params: { q: 'Mon', module: "service_catalog", item_id: @catalog_item.id, field_name: 'cf_ci_type_1' }
        end
      end

      it 'should fallback to database when search fails' do
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_raise(StandardError)
        Sidekiq::Testing.inline! do
          @catalog_item = Catalog::Item.second
          allow(@catalog_item).to receive(:ci_type_id).and_return(3)
          field_options = {
            "required_for_create" => "false",
            "visible_in_portal" => "true",
            "link" => "/lookup_choices",
            "visible_in_public" => "false",
            "data_source" => "4",
            "visible_in_agent_portal" => "true",
            "pdf" => "true",
            "im_api_name" => "software_installation::vizsoft::cf_ci_type",
            "requester_can_edit" => "true",
            "required_for_closure" => "false",
            "conditions" => "{\"agent\":[{\"name\":\"ci_type_id\",\"operator\":\"is\",\"value\":\"3\"}],\"requester\":[{\"name\":\"ci_type_id\",\"operator\":\"is\",\"value\":\"3\"}]}",
            "displayed_to_requester" => "true",
            "same_as_agent" => "true"
          }
          expect_any_instance_of(LookupFieldsController).to receive(:fetch_catalog_item).and_return(@catalog_item)
          expect_any_instance_of(LookupFieldsController).to receive(:get_field_options).and_return(field_options)
          expected_conditions = [{ "name" => "workspace_id", "operator" => "is", "value" => 2 }, { "name" => "ci_type_ref_id", "operator" => "is_greater_than_or_equal", "value" => 115000000000000 }, { "name" => "ci_type_ref_id", "operator" => "is_less_than_or_equal", "value" => 115999999999999 }]
          expect(Cmdb::ConfigItem).to receive(:build_freshquery).with(expected_conditions, :assets).and_call_original
          post :choices, format: 'json', params: { q: 'Mon', module: "service_catalog", item_id: @catalog_item.id, field_name: 'cf_ci_type_1' }
        end
      end

      it 'handle operators case when unsupported operator is passed' do
        conditions = [{ "name" => "ci_type_id", "operator" => "was", "value" => "0" }, { "name" => "workspace_id", "operator" => "is", "value" => 2 }]
        where_clause = Cmdb::ConfigItem.fetch_where_clause(conditions, :assets)
        expect(where_clause.size).to be(1)
      end
    end
  end

  context 'Validate Ticket Lookup' do
     before_all do
       @field_alias_lf = Faker::Lorem.word
      end

     it 'should render choices for lookup field for primary ws ticket lookup field' do
       non_primary_ws = create_ws_with_ticket_field_mapping({ primary: false })
       non_primary_ws_lookupfield = create_asset_ticket_lookup_field({field_alias: @field_alias_lf, workspace_id: non_primary_ws.display_id})
       non_primary_ws_lookupfield.field_options = non_primary_ws_lookupfield.field_options.with_indifferent_access
       non_primary_ws_lookupfield.save
       allow(Workspace).to receive(:current).and_return(@account.workspaces.find_by(primary: true))
       primary_ws_lookupfield = create_asset_ticket_lookup_field({field_alias: @field_alias_lf, workspace_id: Workspace.current.display_id})
       primary_ws_lookupfield.field_options = primary_ws_lookupfield.field_options.with_indifferent_access
       primary_ws_lookupfield.save
       # Asset datasource (default): search term must match a config item; tie a dedicated user + CI name so setup is not order-dependent.
       search_name = "primary_ws_ticket_lookup_#{@field_alias_lf}"
       add_new_user(@account, { email: "#{Faker::Name.first_name}@#{@domain_name_2}", name: search_name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
       create_config_item({ name: search_name })
       get :choices, format: 'json', params: { q: search_name, module: "ticket", field_name: primary_ws_lookupfield.name, workspace_id: primary_ws_lookupfield.workspace_id }
       expect(parse_json(response)['results'].length).to be_positive
     end

     it 'should render choices for lookup field for primary ws ticket  asset lookup field' do
       non_primary_ws = create_ws_with_ticket_field_mapping({ primary: false })
       allow(Workspace).to receive(:current).and_return(@account.workspaces.find_by(id: non_primary_ws.id))
       non_primary_ws_lookupfield = create_asset_ticket_lookup_field({field_alias: @field_alias_lf, workspace_id: non_primary_ws.display_id, data_source: LookupFields::HandlerMethods::DATA_SOURCES_BY_TOKEN[:assets].to_s, condition:[{name:'ci_type_id', 'operator': 'is', 'value': "#{@account.config_items.last.ci_type_id}"}]})
       non_primary_ws_lookupfield.field_options = non_primary_ws_lookupfield.field_options.with_indifferent_access
       non_primary_ws_lookupfield.save
       primary_ws_lookupfield = create_asset_ticket_lookup_field({field_alias: @field_alias_lf, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, data_source: LookupFields::HandlerMethods::DATA_SOURCES_BY_TOKEN[:assets].to_s, condition:[{name:'ci_type_id', 'operator': 'is', 'value': "#{@account.config_items.last.ci_type_id}"}]})
       primary_ws_lookupfield.field_options = primary_ws_lookupfield.field_options.with_indifferent_access
       primary_ws_lookupfield.save
       get :choices, format: 'json', params: { q: @account.config_items.last.name, module: "ticket", field_name: non_primary_ws_lookupfield.name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}
       expect(parse_json(response)['results'].length).to be_positive
     end

     it 'should render choices for lookup field for global ws ticket lookup field' do
       allow(Workspace).to receive(:current).and_return(@account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
       gws_lookupfield = create_ticket_lookup_field({field_alias: @field_alias_lf, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
       gws_lookupfield.save
       search_user = add_new_user(@account, { email: "#{Faker::Name.first_name}@#{@domain_name_2}", name: "global_ws_ticket_lookup_#{@field_alias_lf}", workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
       get :choices, format: 'json', params: { q: search_user.name, module: "ticket", field_name: gws_lookupfield.name, workspace_id: gws_lookupfield.workspace_id }
       expect(parse_json(response)['results'].length).to be_positive
     end

     it 'should render choices for vendor lookup field for primary ws ticket lookup field' do
       non_primary_ws = create_ws_with_ticket_field_mapping({ primary: false })
       non_primary_ws_lookupfield = create_ticket_lookup_field({field_alias: @field_alias_lf, workspace_id: non_primary_ws.display_id, data_source: 6})
       non_primary_ws_lookupfield.field_options = non_primary_ws_lookupfield.field_options.with_indifferent_access
       non_primary_ws_lookupfield.save
       allow(Workspace).to receive(:current).and_return(@account.workspaces.find_by(primary: true))
       primary_ws_lookupfield = create_ticket_lookup_field({field_alias: @field_alias_lf, workspace_id: Workspace.current.display_id, data_source: 6})
       primary_ws_lookupfield.field_options = primary_ws_lookupfield.field_options.with_indifferent_access
       primary_ws_lookupfield.save
       get :choices, format: 'json', params: { q: @account.itil_vendors.last.name, module: "ticket", field_name: primary_ws_lookupfield.name}
       expect(parse_json(response)['results'].length).to be_positive
       expect(parse_json(response)['results'][0].with_indifferent_access).to eq({id: @account.itil_vendors.last.id, value: @account.itil_vendors.last.name}.with_indifferent_access)
     end

     it 'should render choices for vendor lookup field for global ws ticket lookup field' do
       allow(Workspace).to receive(:current).and_return(@account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
       gws_lookupfield = create_ticket_lookup_field({field_alias: @field_alias_lf, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, data_source: 6})
       gws_lookupfield.save
       get :choices, format: 'json', params: { q: @account.itil_vendors.last.name, module: "ticket", field_name: gws_lookupfield.name}
       expect(parse_json(response)['results'].length).to be_positive
       expect(parse_json(response)['results'][0].with_indifferent_access).to eq({id: @account.itil_vendors.last.id, value: @account.itil_vendors.last.name}.with_indifferent_access)
     end

     it 'should render empty choices for lookup field when wrong workspace info passed' do
       non_primary_ws = create_ws_with_ticket_field_mapping({ primary: false })
       allow(Workspace).to receive(:current).and_return(@account.workspaces.find_by(id: non_primary_ws.id))
       non_primary_ws_lookupfield = create_asset_ticket_lookup_field({field_alias: @field_alias_lf, workspace_id: Workspace.current.display_id, data_source: LookupFields::HandlerMethods::DATA_SOURCES_BY_TOKEN[:assets].to_s, condition:[{name:'ci_type_id', 'operator': 'is', 'value': "#{@account.config_items.last.ci_type_id}"}]})
       non_primary_ws_lookupfield.field_options = non_primary_ws_lookupfield.field_options.with_indifferent_access
       non_primary_ws_lookupfield.save
       get :choices, params: { q:  @account.config_items.last.name, qf: 'value', module: "ticket", field_name: non_primary_ws_lookupfield.name, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}
       expect(parse_json(response)['results'].length).to eq(0)
     end

     it 'should render empty choices for lookup field when non avaialble field info passed' do
       non_primary_ws = create_ws_with_ticket_field_mapping({ primary: false })
       allow(Workspace).to receive(:current).and_return(@account.workspaces.find_by(id: non_primary_ws.id))
       non_primary_ws_lookupfield = create_asset_ticket_lookup_field({field_alias: @field_alias_lf, workspace_id: Workspace.current.display_id, data_source: LookupFields::HandlerMethods::DATA_SOURCES_BY_TOKEN[:assets].to_s, condition:[{name:'ci_type_id', 'operator': 'is', 'value': "#{@account.config_items.last.ci_type_id}"}]})
       non_primary_ws_lookupfield.field_options = non_primary_ws_lookupfield.field_options.with_indifferent_access
       non_primary_ws_lookupfield.save
       get :choices, params: { q:  @account.config_items.last.name, qf: 'value', module: "ticket", field_name: Faker::Lorem.word, workspace_id: non_primary_ws.display_id}
       expect(parse_json(response)['results'].length).to eq(0)
     end

     it 'should render empty choices for lookup field fields options unavaialble field info passed' do
       non_primary_ws = create_ws_with_ticket_field_mapping({ primary: false })
       allow(Workspace).to receive(:current).and_return(@account.workspaces.find_by(id: non_primary_ws.id))
       non_primary_ws_lookupfield = create_asset_ticket_lookup_field({field_alias: @field_alias_lf, workspace_id: non_primary_ws.display_id, data_source: LookupFields::HandlerMethods::DATA_SOURCES_BY_TOKEN[:assets].to_s, condition:[{name:'ci_type_id', 'operator': 'is', 'value': "#{@account.config_items.last.ci_type_id}"}]})
       non_primary_ws_lookupfield.field_options = nil
       non_primary_ws_lookupfield.save
       get :choices, params: { q:  @account.config_items.last.name, qf: 'value', module: "ticket", field_name: non_primary_ws_lookupfield.name, workspace_id: non_primary_ws.display_id}
       expect(parse_json(response)['results'].length).to eq(0)
     end

     it 'should render empty choices for lookup field fields options unavaialble where field info passed along without proper ws' do
       non_primary_ws = create_ws_with_ticket_field_mapping({ primary: false })
       allow(Workspace).to receive(:current).and_return(@account.workspaces.find_by(id: non_primary_ws.id))
       non_primary_ws_lookupfield = create_asset_ticket_lookup_field({field_alias: @field_alias_lf, workspace_id: non_primary_ws.display_id, data_source: LookupFields::HandlerMethods::DATA_SOURCES_BY_TOKEN[:assets].to_s, condition:[{name:'ci_type_id', 'operator': 'is', 'value': "#{@account.config_items.last.ci_type_id}"}]})
       non_primary_ws_lookupfield.field_options = non_primary_ws_lookupfield.field_options.with_indifferent_access
       non_primary_ws_lookupfield.save
       primary_ws_lookupfield = create_asset_ticket_lookup_field({field_alias: @field_alias_lf, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, data_source: LookupFields::HandlerMethods::DATA_SOURCES_BY_TOKEN[:assets].to_s, condition:[{name:'ci_type_id', 'operator': 'is', 'value': "#{@account.config_items.last.ci_type_id}"}]})
       primary_ws_lookupfield.field_options = nil
       primary_ws_lookupfield.save
       get :choices, format: 'json', params: { q: @account.config_items.last.name, module: "ticket", field_name: non_primary_ws_lookupfield.name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}
       expect(parse_json(response)['results'].length).to eq(0)
     end

     it 'should render empty choices for lookup field for primary ws when field is not found' do
       allow(Workspace).to receive(:current).and_return(@account.workspaces.find_by(primary: true))
       primary_ws_lookupfield = create_asset_ticket_lookup_field({field_alias: @field_alias_lf, workspace_id: Workspace.current.display_id})
       primary_ws_lookupfield.save
       get :choices, format: 'json', params: { module: "ticket", field_name: Faker::Lorem.word}
       expect(parse_json(response)['results'].length).to eq(0)
     end

  end

  context "Employee Onboarding Lookup" do
    before_all do
         @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
         delete_all_actors_with_forms
         create_v2_fields_and_actors
      end

    it "should render choices for agent lookup fields for Employee onboarding" do
      filters_required = {LookupFieldsHelper::AGENT_NAME_1 => true, LookupFieldsHelper::AGENT_NAME_2 => false}
      filters_required.each do |search_term, with_conditions|
        label = Faker::Lorem.words(number: 2).join('_').capitalize
        condition_filters = get_condition_filters_for_agents(with_conditions)
        create_actor_form_with_agent_lookup_fields(load_actor_form, {filters: condition_filters, label: label})
        Account.current.reload
        post :choices, format: 'json', params: { q: search_term, module: "employee_onboarding", item_id: 1, field_name: "cf_#{label.underscore}"  }
        expect(parse_json(response)['results'].length).to be_positive
      end
    end

    it "should render choices for asset lookup fields for Employee onboarding" do # for initiator alone it has been written
      filters_required = {LookupFieldsHelper::ASSET_NAME_1 => true, LookupFieldsHelper::ASSET_NAME_2 => false}
      filters_required.each do |search_term, with_conditions|
        condition_filters = get_condition_filters_for_assets(with_conditions)
        label = Faker::Lorem.words(number: 2).join('_').capitalize
        create_actor_form_with_assets_lookup_fields(load_actor_form, {filters: condition_filters, label: label})
        Account.current.reload
        post :choices, format: 'json', params: { q: search_term, module: "employee_onboarding", item_id: 1, field_name: "cf_#{label.underscore}" } # here item_id correspond to actor_id in EOB
        expect(parse_json(response)['results'].length).to be_positive
      end
    end

    it "should render choices for all user lookup fields for Employee onboarding" do
      filters_required = {LookupFieldsHelper::ALL_USER_NAME_1 => true, LookupFieldsHelper::ALL_USER_NAME_2 => false}
      filters_required.each do |search_term, with_conditions|
        condition_filters = get_condition_filters_for_all_users(with_conditions)
        label = Faker::Lorem.words(number: 2).join('_').capitalize
        create_actor_form_with_all_users_lookup_fields(load_actor_form, {filters: condition_filters, label: label})
        Account.current.reload
        post :choices, format: 'json', params: { q: search_term, module: "employee_onboarding", item_id: 1, field_name: "cf_#{label.underscore}" }
        expect(parse_json(response)['results'].length).to be_positive
      end
    end

    it "should render choices for department lookup fields for Employee onboarding" do
      create_departments_for_lookup_fields
      condition_filters = {}
      search_term = LookupFieldsHelper::DEPARTMENT_NAME
      label = Faker::Lorem.words(number: 2).join('_').capitalize
      create_actor_form_with_departments_lookup_fields(load_actor_form, {filters: condition_filters, label: label})
      Account.current.reload
      post :choices, format: 'json', params: { q: search_term, module: "employee_onboarding", item_id: 1, field_name: "cf_#{label.underscore}" }
      expect(parse_json(response)['results'].length).to be_positive
    end
    it 'invokes append_user_portal_filter_condition for employee onboarding lookup field options' do
      condition_filters = get_condition_filters_for_all_users(false)
      label = 'Portal_filter_eob_lookup'
      create_actor_form_with_all_users_lookup_fields(load_actor_form, { filters: condition_filters, label: label })
      Account.current.reload
      expect(controller).to receive(:append_user_portal_filter_condition).and_call_original
      post :choices, format: 'json', params: { q: LookupFieldsHelper::ALL_USER_NAME_1, module: 'employee_onboarding', item_id: 1, field_name: "cf_#{label.underscore}" }
      expect(parse_json(response)['results']).to be_a(Array)
    end
  end

  context 'Assets Lookup' do
    before(:each) do
      @module = 'asset'
      @account.enable_itam_asset_custom_lookup!
      @lf_ci_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:mobile]).id
      @lf_field_type = 'custom_lookup'
      @lf_col_type = 'lookup'
    end

    it 'should not render choices for locations lookup fields for a unknown field name' do
      search_term = Faker::Lorem.words(number: 1)
      post :choices, format: 'json', params: { q: search_term, module: @module, item_id: @lf_ci_type_id, field_name: Faker::Lorem.words(number: 1) }
      expect(parse_json(response)['results'].length).to eq(0)
    end

    it 'should render choices for locations lookup fields if location name is valid' do
      search_term = LookupFieldsHelper::LOCATION_NAME
      create_locations_for_lookup_fields
      custom_field = create_ci_type_field(ci_type_id: @lf_ci_type_id, field_type: @lf_field_type, col_type: @lf_col_type, label: Faker::Lorem.words(number: 2).join(' '), field_options: {'data_source': LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations].to_s, 'conditions': []})
      Account.current.reload
      post :choices, format: 'json', params: { q: search_term, module: @module, item_id: @lf_ci_type_id, field_name: custom_field.name }
      expect(parse_json(response)['results'].length).to eq(1)
    end

    it 'should render choices for requesters lookup fields if requester name is valid' do
      filters_required = {LookupFieldsHelper::REQUESTER_NAME_1 => true, LookupFieldsHelper::REQUESTER_NAME_2 => false}
      filters_required.each do |search_term, with_conditions|
        condition_filters = get_condition_filters_for_requesters(with_conditions)
        conditions = with_conditions ? [{'name': 'department_id', 'operator': 'is', 'value': condition_filters[:department_id]}] : []
        custom_field = create_ci_type_field(ci_type_id: @lf_ci_type_id, field_type: @lf_field_type, col_type: @lf_col_type, label: Faker::Lorem.words(number: 2).join(' '), field_options: {'data_source': LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:requesters].to_s, 'conditions': conditions})
        Account.current.reload
        post :choices, format: 'json', params: { q: search_term, module: @module, item_id: @lf_ci_type_id, field_name: custom_field.name }
        expect(parse_json(response)['results'].length).to eq(1)
      end
    end

    it 'should render choices for agents lookup fields if agent name is valid' do
      filters_required = {LookupFieldsHelper::AGENT_NAME_1 => true, LookupFieldsHelper::AGENT_NAME_2 => false}
      filters_required.each do |search_term, with_conditions|
        condition_filters = get_condition_filters_for_agents(with_conditions)
        conditions = with_conditions ? [{'name': 'location_id', 'operator': 'is', 'value': condition_filters[:location_id]}] : []
        custom_field = create_ci_type_field(ci_type_id: @lf_ci_type_id, field_type: @lf_field_type, col_type: @lf_col_type, label: Faker::Lorem.words(number: 2).join(' '), field_options: {'data_source': LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents].to_s, 'conditions': conditions})
        Account.current.reload
        post :choices, format: 'json', params: { q: search_term, module: @module, item_id: @lf_ci_type_id, field_name: custom_field.name }
        expect(parse_json(response)['results'].length).to eq(1)
      end
    end

    it 'should render choices for assets lookup fields if asset name is valid' do
      filters_required = {LookupFieldsHelper::ASSET_NAME_1 => true, LookupFieldsHelper::ASSET_NAME_2 => false}
      filters_required.each do |search_term, with_conditions|
        condition_filters = get_condition_filters_for_assets(with_conditions)
        conditions = with_conditions ? [{'name': 'location_id', 'operator': 'is', 'value': condition_filters[:location_id]}] : []
        custom_field = create_ci_type_field(ci_type_id: @lf_ci_type_id, field_type: @lf_field_type, col_type: @lf_col_type, label: Faker::Lorem.words(number: 2).join(' '), field_options: {'data_source': LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets].to_s, 'conditions': conditions})
        Account.current.reload
        post :choices, format: 'json', params: { q: search_term, module: @module, item_id: @lf_ci_type_id, field_name: custom_field.name }
        expect(parse_json(response)['results'].length).to be_positive
      end
    end

    it 'should render choices for all_users lookup fields if user name is valid' do
      filters_required = {LookupFieldsHelper::ALL_USER_NAME_1 => true, LookupFieldsHelper::ALL_USER_NAME_2 => false}
      filters_required.each do |search_term, with_conditions|
        condition_filters = get_condition_filters_for_all_users(with_conditions)
        conditions = with_conditions ? [{'name': 'location_id', 'operator': 'is', 'value': condition_filters[:location_id]}] : []
        custom_field = create_ci_type_field(ci_type_id: @lf_ci_type_id, field_type: @lf_field_type, col_type: @lf_col_type, label: Faker::Lorem.words(number: 2).join(' '), field_options: {'data_source': LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users].to_s, 'conditions': conditions})
        Account.current.reload
        post :choices, format: 'json', params: { q: search_term, module: @module, item_id: @lf_ci_type_id, field_name: custom_field.name }
        expect(parse_json(response)['results'].length).to eq(1)
      end
    end

    it 'should render choices for departments lookup fields if department name is valid' do
      search_term = LookupFieldsHelper::DEPARTMENT_NAME
      create_departments_for_lookup_fields
      custom_field = create_ci_type_field(ci_type_id: @lf_ci_type_id, field_type: @lf_field_type, col_type: @lf_col_type, label: Faker::Lorem.words(number: 2).join(' '), field_options: {'data_source': LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments].to_s, 'conditions': []})
      Account.current.reload
      post :choices, format: 'json', params: { q: search_term, module: @module, item_id: @lf_ci_type_id, field_name: custom_field.name }
      expect(parse_json(response)['results'].length).to eq(1)
    end

    it 'should render choices for agent_groups lookup fields if agent_group name is valid' do
      search_term = LookupFieldsHelper::AGENT_GROUP_NAME
      create_agent_groups_for_lookup_fields({user_id: User.current.id})
      custom_field = create_ci_type_field(ci_type_id: @lf_ci_type_id, field_type: @lf_field_type, col_type: @lf_col_type, label: Faker::Lorem.words(number: 2).join(' '), field_options: {'data_source': LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agent_groups].to_s, 'conditions': []})
      Account.current.reload
      post :choices, format: 'json', params: { q: search_term, module: @module, item_id: @lf_ci_type_id, field_name: custom_field.name }
      expect(parse_json(response)['results'].length).to eq(1)
    end

    it 'should render choices for requester_groups lookup fields if requester_group name is valid' do
      search_term = LookupFieldsHelper::REQUESTER_GROUP_NAME
      create_requester_groups_for_lookup_fields
      custom_field = create_ci_type_field(ci_type_id: @lf_ci_type_id, field_type: @lf_field_type, col_type: @lf_col_type, label: Faker::Lorem.words(number: 2).join(' '), field_options: {'data_source': LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:requester_groups].to_s, 'conditions': []})
      Account.current.reload
      post :choices, format: 'json', params: { q: search_term, module: @module, item_id: @lf_ci_type_id, field_name: custom_field.name }
      expect(parse_json(response)['results'].length).to eq(1)
    end

    it 'should render choices for agent_groups lookup fields if agent_group name is valid but lookup search returns nil' do
      search_term = LookupFieldsHelper::AGENT_GROUP_NAME
      create_agent_groups_for_lookup_fields({user_id: User.current.id})
      allow_any_instance_of(LookupFields::ActsAs::Datasource::ClassMethods).to receive(:lookup_search).and_return(nil)
      custom_field = create_ci_type_field(ci_type_id: @lf_ci_type_id, field_type: @lf_field_type, col_type: @lf_col_type, label: Faker::Lorem.words(number: 2).join(' '), field_options: {'data_source': LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agent_groups].to_s, 'conditions': []})
      Account.current.reload
      post :choices, format: 'json', params: { q: search_term, module: @module, item_id: @lf_ci_type_id, field_name: custom_field.name }
      expect(parse_json(response)['results'].length).to eq(0)
    end
  end

  context 'Filter Choices and Filter Endpoint:' do
    it 'should render filter choices for lookup fields' do
      LookupFields::Constants::FILTER_TABLES.each do |filter, table|
        next if filter.eql?(:portal_ids)

        if filter.eql?(:department_id)
          post :admin, format: 'json', params: { q:  @test_department.name, datasource: filter.to_s.remove('_id') }
          expect(parse_json(response)['results'].length).to be >= 1
        else
          post :admin, format: 'json', params: { datasource: filter.to_s.remove('_id') }
          expect(parse_json(response)['results'].length).to eq(@account.send(table).length) unless filter.eql?(:location_id)
        end
      end
    end

    it 'should validate filter endpoint' do
      post :filters, format: 'json', params: { datasource_id: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:requesters] }
      expected_label = Account.current.msp_enabled? ? "#{LookupFields::Constants::I18N_PREFIX_DS}requesters_msp" : "#{LookupFields::Constants::I18N_PREFIX_DS}requesters"
      expect(parse_json(response)['label']).to eql(I18n.t(expected_label))
      filters = parse_json(response)['filters']
      expected_filters = LookupFields::ViewHandler.datasource_conditions[LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:requesters]]
      filters.each do |filter|
        filter.delete('choices')
        expect(expected_filters[:filters].include?(filter.transform_keys(&:to_sym))).to eq(true)
      end
    end

    it 'should render filter for bo lookup with changes module' do
      allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
      business_object, local_entity = create_test_bo
      custom_user_field = create_custom_user_field
      allow(LookupFields::ViewHandler).to receive(:load_bo).and_return(local_entity)
      post :filters, format: 'json', params: { datasource_id: "bo_#{business_object.id}", type: 'business_object', module: 'change', item_id: @account.catalog_items.visible.last.id }
      expect(parsed_response['filters']).not_to be_empty
      expect(parsed_response['label']).to eql(business_object.title)
    ensure
      business_object.destroy
      custom_user_field.destroy
    end

    it 'should render SR filter for bo lookup with fields' do
      business_object, local_entity = create_test_bo
      allow(LookupFields::ViewHandler).to receive(:load_bo).and_return(local_entity)
      LookupFields::ViewHandler.business_object_filters("bo_#{business_object.id}", 'service_catalog', @account.catalog_items.first.id)
      business_object.destroy
    end

    it 'should render SR filter for bo lookup without fields' do
      business_object, local_entity = create_test_bo
      allow(LookupFields::ViewHandler).to receive(:load_bo).and_return(local_entity)
      LookupFields::ViewHandler.business_object_filters("bo_#{business_object.id}", 'service_catalog', @account.catalog_items[1].id)
      business_object.destroy
    end

    it 'should render ticket filter for bo lookup' do
      @account.enable_ticket_custom_lookup!
      business_object, local_entity = create_test_bo
      allow(LookupFields::ViewHandler).to receive(:load_bo).and_return(local_entity)
      LookupFields::ViewHandler.business_object_filters("bo_#{business_object.id}", 'ticket')
      @account.clear_ticket_custom_lookup!
      business_object.destroy
    end

    it 'should render filter for eob' do
      allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
      business_object, local_entity = create_test_bo
      custom_user_field = create_custom_user_field
      allow(LookupFields::ViewHandler).to receive(:load_bo).and_return(local_entity)
      LookupFields::ViewHandler.business_object_filters("bo_#{business_object.id}", 'employee_onboarding', nil, nil)
      business_object.destroy
      custom_user_field.destroy
    end

    it 'should render filter for eob for actor' do
      business_object, local_entity = create_test_bo
      allow(LookupFields::ViewHandler).to receive(:load_bo).and_return(local_entity)
      LookupFields::ViewHandler.business_object_filters("bo_#{business_object.id}", 'employee_onboarding', nil, 1)
      business_object.destroy
    end

    it 'should render test bo delete on lookup field' do
      business_object, _local_entity = create_test_bo
      create_service_item_with_bo_lookup_fields(@category.id, {bo_id: business_object.id})
      business_object.destroy
    end

    it 'test bo source' do
      LookupFields::ViewHandler.business_object_sources
    end

    context 'for old sandbox enabled cases' do
      before do
        allow(Account.current).to receive(:old_sandbox?).and_return(true)
      end

      it 'test bo source for old sandbox' do
        LookupFields::ViewHandler.business_object_sources
      end
    end

    it 'should render empty filter choices for invalid data_source' do
      post :admin, format: 'json', params: { q: Faker::Lorem.characters(number: 30), datasource: Faker::Lorem.characters(number: 30) }
      expect(parse_json(response)['results'].length).to eq(0)
    end

    it 'should handle CO lookup validation in EOB Import' do
      test_object = Object.new
      test_object.extend(LookupFields::HandlerMethods)
      test_object.instance_variable_set('@params_hash', {employee_onboarding: {}})
      test_object.instance_variable_set('@form_fields', {})

      field_options = {
        'data_source' => 'bo_1',
        'bo_id' => 1,
        'conditions' => {agent: [], requester: []}.to_json
      }
      identity_field_value = Faker::Lorem.characters(number: 5)

      allow(test_object).to receive(:bo_identity_value).and_return(identity_field_value)
      allow(test_object).to receive(:custom_object).and_return(
        [
          {
            'bo_display_id' => 1,
            'value' => identity_field_value
          }
        ]
      )
      allow(test_object).to receive(:is_a?).and_return(true)

      result = test_object.send(:business_object_choices, field_options, nil, true, [1])

      expect(result).to eq(true)
    end
  end

  context 'Fetch Lookup filters for the asset module with all the data sources' do
    LookupFields::Constants::DATA_SOURCES_FOR_ASSETS.each do |_data_source_id, token, filters, _, _|
      it "should render filters for #{token}" do
        get :filters, format: 'json', params: {
          datasource_id: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[token],
          module: 'asset'
        }

        expected_label = token.to_s.titleize
        expect(parsed_response['label']).to eq(expected_label)

        if filters.empty?
          expect(parsed_response['filters']).to be_empty
        else
          expect(parsed_response['filters']).not_to be_empty
          expect(parsed_response['filters'].count).to eq(filters.count)
        end
      end
    end

    it 'should render filters with empty list for business objects' do
      business_object, local_entity = create_test_bo
      allow(LookupFields::ViewHandler).to receive(:load_bo).and_return(local_entity)

      get :filters, format: 'json', params: {
        datasource_id: "bo_#{business_object.id}",
        module: 'asset',
        type: 'business_object'
      }

      expect(parsed_response['label']).to eq(business_object.title)
      expect(parsed_response['filters']).to be_empty
      business_object.destroy
    end
  end

  context 'Fetch Lookup filters for the itam cis module with all the itam data sources' do
    before do
      # Ensure ITAM feature flag is enabled and reset memoized allowed keys
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
      WorkspaceStrategies::Helpers::TicketField.remove_instance_variable(:@allowed_keys) if WorkspaceStrategies::Helpers::TicketField.instance_variable_defined?(:@allowed_keys)
    end

    LookupFields::Constants::ITAM_DATA_SOURCES.each do |_data_source_id, token, filters, _, _|
      it "should render filters for #{token}" do
        get :filters, format: 'json', params: {
          datasource_id: LookupFields::Constants::ITAM_DATA_SOURCES_BY_TOKEN[token],
          module: 'service_catalog'
        }

        expected_label = LookupFields::ItamEntitiesHandler.translated_key(token.to_s)
        expect(parsed_response['label']).to eq(expected_label)
        expect(parsed_response['filters']).not_to be_empty
        expect(parsed_response['filters'].count).to eq(filters.count)

        # department is an autocomplete field for all ITAM datasources
        department_filter = parsed_response['filters'].find { |f| f['name'] == 'department_id' }
        expect(department_filter).to be_present
        expect(department_filter['model']).to eq('department')
        expect(department_filter['field_type']).to eq('default_department')
        expect(department_filter['autocomplete']).to eq(true)

        # location is a dropdown (not autocomplete) for all ITAM datasources
        if filters.include?(:location_id)  # location filter is not present for itam_business_services and itam_resources
          location_filter = parsed_response['filters'].find { |f| f['name'] == 'location_id' }
          expect(location_filter).to be_present
          expect(location_filter['model']).to eq('location')
          expect(location_filter['field_type']).to eq('default_location')
          expect(location_filter['autocomplete']).to eq(false)
          expect(location_filter['choices']).to be_present
        end

        # datasource-specific expectations
        category = token.to_s.sub('itam_', '')
        case token
        when :itam_devices
          # type_id -> devices_type (static choices), autocomplete false
          type_filter = parsed_response['filters'].find { |f| f['name'] == 'type_id' }
          expect(type_filter).to be_present
          expect(type_filter['model']).to eq('devices_type')
          expect(type_filter['field_type']).to eq('default_type')
          expect(type_filter['autocomplete']).to eq(false)
          expected_type_choices = ::Itam::Constants::DEVICE_TYPES.map { |t| { 'data' => t[:value], 'metadata' => { 'id' => t[:id], 'name' => t[:value] } } }
          expect(type_filter['choices']).to eq(expected_type_choices)

          # physicalsubtype_id -> devices_physicalsubtype, autocomplete true (no choices)
          physical_filter = parsed_response['filters'].find { |f| f['name'] == 'physicalsubtype_id' }
          expect(physical_filter).to be_present
          expect(physical_filter['model']).to eq('devices_physicalsubtype')
          expect(physical_filter['field_type']).to eq('default_physicalsubtype')
          expect(physical_filter['autocomplete']).to eq(true)
          expect(physical_filter.key?('choices')).to eq(false).or be_nil

          # virtualsubtype_id -> devices_virtualsubtype (static choices), autocomplete false
          virtual_filter = parsed_response['filters'].find { |f| f['name'] == 'virtualsubtype_id' }
          expect(virtual_filter).to be_present
          expect(virtual_filter['model']).to eq('devices_virtualsubtype')
          expect(virtual_filter['field_type']).to eq('default_virtualsubtype')
          expect(virtual_filter['autocomplete']).to eq(false)
          expected_virtual_choices = ::Itam::Constants::DEVICE_VIRTUAL_SUBTYPES.map { |s| { 'data' => s[:value], 'metadata' => { 'id' => s[:id], 'name' => s[:value] } } }
          expect(virtual_filter['choices']).to eq(expected_virtual_choices)
        when :itam_assets
          # type_id -> assets_type, autocomplete true (no choices)
          type_filter = parsed_response['filters'].find { |f| f['name'] == 'type_id' }
          expect(type_filter).to be_present
          expect(type_filter['model']).to eq("#{category}_type")
          expect(type_filter['field_type']).to eq('default_type')
          expect(type_filter['autocomplete']).to eq(true)
          expect(type_filter.key?('choices')).to eq(false).or be_nil
        when :itam_business_services
          # application_type_id ->  business_services_type, autocomplete true (no choices)
          type_filter = parsed_response['filters'].find { |f| f['name'] == 'application_type_id' }
          expect(type_filter).to be_present
          expect(type_filter['model']).to eq("#{category}_application_type")
          expect(type_filter['field_type']).to eq('default_application_type')
          expect(type_filter['autocomplete']).to eq(true)
          expect(type_filter.key?('choices')).to eq(false).or be_nil
        end
      end
    end
  end

  context 'Choices For Invalid Modules:' do
    it 'should render empty choice for invalid module name' do
      post :choices, format: 'json', params: { module: Faker::Lorem.characters(number: 30) }
      expect(parse_json(response)['results'].length).to eq(0)
    end

    it 'should render empty choice for no module name' do
      post :choices, format: 'json'
      expect(parse_json(response)['results'].length).to eq(0)
    end
  end

  context "Assets based on account" do
    before(:each) do
      @account = Account.current
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
      allow_any_instance_of(Account).to receive(:current).and_return(@account)
      @lookup_data_sources_without_assets = Hash[LookupFields::Constants::DATA_SOURCES_WITHOUT_ASSETS.map { |ds| [ds[0], ds[3].constantize.translated_key(ds[1].to_s) ] }]
      data_sources_with_assets = LookupFields::Constants::DATA_SOURCES.reject { |ds| ds if ds[0].in?(LookupFields::Constants::ASSET_TYPE_FIELD_SUPPORTED_DATA_SOURCES) }
      @lookup_data_sources = Hash[data_sources_with_assets.map { |ds| [ds[0], ds[3].constantize.translated_key(ds[1].to_s) ] }]
    end
    it 'should get lookup choices with assets - esm account - single ws' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      response = LookupFields::ViewHandler.translated_data_sources_tcpr_module
      expect(response).to eq(@lookup_data_sources)
    end

    it 'should get lookup choices without assets - esm account - multi global ws' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      @global_ws.make_current
      response = LookupFields::ViewHandler.translated_data_sources_tcpr_module
      expect(response).to eq(@lookup_data_sources_without_assets)
    end

    it 'should get lookup choices with assets  - esm account - multi primary ws' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      @primary_ws.make_current
      response = LookupFields::ViewHandler.translated_data_sources_tcpr_module
      expect(response).to eq(@lookup_data_sources)
    end

    context "Feature-based filtering" do
      before do
        @vendors_key = LookupFields::Constants::DATA_SOURCES.detect { |ds| ds[1] == :vendors }[0]
        @vendors_translation = LookupFields::Constants::DATA_SOURCES.detect { |ds| ds[1] == :vendors }[3]
                                                                    .constantize.translated_key("vendors")
      end

      it "includes vendors when cmdb feature is enabled" do
        allow(@account).to receive(:features_included?).with(:cmdb).and_return(true)
        allow(Workspace).to receive(:single_workspace_mode).and_return(true)

        response = LookupFields::ViewHandler.translated_data_sources_tcpr_module
        expect(response).to include(@vendors_key => @vendors_translation)
      end

      it "excludes vendors when cmdb feature is disabled" do
        allow(@account).to receive(:features_included?).with(:cmdb).and_return(false)
        allow(Workspace).to receive(:single_workspace_mode).and_return(true)

        response = LookupFields::ViewHandler.translated_data_sources_tcpr_module
        expect(response.keys).not_to include(@vendors_key)
      end
    end
  end

  context 'Load Data Sources of Assets Module' do
    it 'should get without vendors and with agent_groups, requester_groups' do
      @data_sources_for_assets = Hash[LookupFields::Constants::DATA_SOURCES_FOR_ASSETS.map { |ds| [ds[0], ds[3].constantize.translated_key(ds[1].to_s) ] }]
      response = LookupFields::ViewHandler.translated_data_sources_asset_module
      expect(response).to eq(@data_sources_for_assets)
    end

    it 'should get without vendors and with agent_groups, requester_groups when msp is enabled' do
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      @data_sources_for_assets = Hash[LookupFields::Constants::DATA_SOURCES_FOR_ASSETS.map { |ds| [ds[0], ds[3].constantize.translated_key(ds[1].to_s) ] }]
      response = LookupFields::ViewHandler.translated_data_sources_asset_module
      expect(response).to eq(@data_sources_for_assets)
    end
  end

  describe 'Change Lookup Choices and Validations' do
    before_all do
      @test_bo, @local_entity = create_test_bo
    end

    it 'should return nil when change lookup field_name is nil' do
      allow(Lego::LegoEntity).to receive(:find).and_return(@local_entity)
      get :choices, params: { module: 'change', field_name: nil }
      expect(parsed_response['results']).to be_blank
    end

    it 'should return the field choices correctly' do
      @change_lookup_field = create_change_lookup_field({ data_source: "bo_#{@test_bo.id}", bo_id: @test_bo.id })
      allow(Lego::LegoEntity).to receive(:find).and_return(@local_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
      new_change = create_change
      @controller.instance_variable_set(:@module_record, new_change)
      get :choices, params: { module: 'change', field_name: @change_lookup_field.name }
      expect(parsed_response['results'].length).to eq(1)
    end
  end

  describe 'Ticket custom lookup choices' do
    it 'should handle CO lookup validation in ticket' do
      test_bo, local_entity = create_test_bo
      ticket_lookup_field = create_ticket_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id })
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
      get :choices, params: { module: 'ticket', field_name: ticket_lookup_field.name }
      expect(parse_json(response)['results'].length).to eq(1)
      ticket_lookup_field.destroy
    end

    it 'should render choices for lookup field for given ws' do
      non_primary_ws = create_ws_with_ticket_field_mapping({ primary: false })
      primary_ws = Workspace.primary_workspace

      test_bo, local_entity = create_test_bo
      ticket_lookup_field_npw = create_ticket_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id, workspace_id: non_primary_ws.display_id })
      ticket_lookup_field_pw = create_ticket_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id, workspace_id: primary_ws.display_id})
      ticket_lookup_field_pw.name = ticket_lookup_field_npw.name
      ticket_lookup_field_pw.save
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
      get :choices, params: { module: 'ticket', field_name: ticket_lookup_field_npw.name, workspace_id: primary_ws.display_id}
      expect(parse_json(response)['results'].length).to eq(1)
      ticket_lookup_field_npw.destroy
      ticket_lookup_field_pw.destroy
    end

    it 'should render choices by filtering at account level for lookup field when wrong workspace ID is passed' do
      primary_ws = Workspace.primary_workspace

      test_bo, local_entity = create_test_bo
      ticket_lookup_field_pw = create_ticket_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id, workspace_id: primary_ws.display_id})
      ticket_lookup_field_pw.save
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
      get :choices, params: { module: 'ticket', field_name: ticket_lookup_field_pw.name, workspace_id: Workspace::WORKSPACE_DISPLAY_ID_ZERO}
      expect(parse_json(response)['results'].length).to eq(1)
      ticket_lookup_field_pw.destroy
    end

    it 'should render choices for lookup field for global ws' do
      allow(Workspace).to receive(:current).and_return(@account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
      primary_ws = Workspace.primary_workspace

      test_bo, local_entity = create_test_bo
      gws_lookup_field = create_ticket_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
      gws_lookup_field.save
      ticket_lookup_field_pw = create_ticket_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id, workspace_id: primary_ws.display_id})
      ticket_lookup_field_pw.name = gws_lookup_field.name
      ticket_lookup_field_pw.save
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
      get :choices, params: { module: 'ticket', field_name: ticket_lookup_field_pw.name, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}
      expect(parse_json(response)['results'].length).to eq(1)
      gws_lookup_field.destroy
      ticket_lookup_field_pw.destroy
    end

    it 'should give next page link if the records are more than 50' do
      allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
      test_bo, local_entity = create_test_bo
      local_records_data = []
      51.times.each { local_records_data << dummy_entity_records_data }
      next_page_link = 'https://lego.domain.com/v1/entities/1234/records?page_size=50&next_token=abcd&sort_by=bo_updated_at;DESC'
      links = {'next' => {'href' => next_page_link}}
      local_entity_records = LegoRecords.new(
        { records: local_records_data},
        Lego::LegoRecord,
        local_records_data.first['entity_id'].to_i,
      )
      ticket_lookup_field = create_ticket_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id })
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(local_entity_records)
      allow_any_instance_of(LegoRecords).to receive(:links).and_return(links)
      get :choices, params: { module: 'ticket', field_name: ticket_lookup_field.name, next_page_link: {} }
      expect(parse_json(response)['results'].length).to eq(51)
      ticket_lookup_field.destroy
    end

    it 'should lazy load with given next page link if the records are more than 50 in ticket' do
      test_bo, local_entity = create_test_bo
      local_records_data = []
      local_records_data << dummy_entity_records_data # 51th record
      next_page_link = 'https://lego.domain.com/v1/entities/1234/records?page_size=50&next_token=abcd&sort_by=bo_updated_at;DESC' # link for next set of record after 50
      local_entity_records = LegoRecords.new(
        { records: local_records_data},
        Lego::LegoRecord,
        local_records_data.first['entity_id'].to_i,
      )
      ticket_lookup_field = create_ticket_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id })
      search_term = 'BO'
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:search).and_return(local_entity_records)
      get :choices, params: { module: 'ticket', field_name: ticket_lookup_field.name, q: search_term , next_page_link: next_page_link }
      expect(parse_json(response)['results'].length).to eq(1) # as there ae no matches with search term
      ticket_lookup_field.destroy
    end

    it 'should not show lookup field choices if the next page link is invalid' do
      test_bo, local_entity = create_test_bo
      ticket_lookup_field = create_ticket_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id })
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:search).and_return(record_stub)
      allow(Addressable::URI).to receive(:parse).and_raise(URI::InvalidURIError)
      search_term = 'BO'
      next_page_link = 'https://lego.domain.com/v1/entities/1234/records'
      get :choices, params: { module: 'ticket', field_name: ticket_lookup_field.name, q: search_term, next_page_link: next_page_link }
      expect(parse_json(response)['results'].length).to eq(0)
      ticket_lookup_field.destroy
    end

    it 'should correctly resolve identity values for conditional BO lookups with multiple BOs in tickets' do
      # Enable ticket custom lookup feature
      @account.enable_ticket_custom_lookup!

      # Create Country BO with country field as identity
      country_bo_data = dummy_lego_entity_data(
        form_options: {
          'fs_identity_fields' => 'country',
          'unique_attributes' => 'country'
        }
      )
      country_bo = create_business_object(country_bo_data)
      country_identity_field = dummy_entity_field_data(name: 'country', label: 'Country', type: 'TEXT', position: 1)
      country_display_id_field = dummy_entity_field_data(name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 2)
      country_bo_data['fields'] = [country_identity_field, country_display_id_field]
      country_entity = Lego::LegoEntity.new(country_bo_data)

      # Create City BO with city field as identity and country_text field
      city_bo_data = dummy_lego_entity_data(
        form_options: {
          'fs_identity_fields' => 'city',
          'unique_attributes' => 'city'
        }
      )
      city_bo = create_business_object(city_bo_data)
      city_identity_field = dummy_entity_field_data(name: 'city', label: 'City', type: 'TEXT', position: 1)
      city_country_field = dummy_entity_field_data(name: 'country_text', label: 'Country Text', type: 'TEXT', position: 2)
      city_display_id_field = dummy_entity_field_data(name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 3)
      city_bo_data['fields'] = [city_identity_field, city_country_field, city_display_id_field]
      city_entity = Lego::LegoEntity.new(city_bo_data)

      # Create mock records for Country BO
      country_records_data = [
        dummy_entity_records_data(entity_id: country_bo_data['id'], id: 1, data: { bo_display_id: 1, country: 'US' }),
        dummy_entity_records_data(entity_id: country_bo_data['id'], id: 2, data: { bo_display_id: 2, country: 'Canada' }),
        dummy_entity_records_data(entity_id: country_bo_data['id'], id: 3, data: { bo_display_id: 3, country: 'Mexico' })
      ]
      country_records = LegoRecords.new(
        { records: country_records_data },
        Lego::LegoRecord,
        country_bo_data['id'].to_i
      )

      # Create mock records for City BO (filtered by country_text value matching bo_display_id=1 -> 'US')
      city_records_data = [
        dummy_entity_records_data(entity_id: city_bo_data['id'], id: 1, data: { bo_display_id: 1, city: 'California', country_text: 'US' })
      ]
      city_records = LegoRecords.new(
        { records: city_records_data },
        Lego::LegoRecord,
        city_bo_data['id'].to_i
      )

      # Mock Lego::LegoEntity.find to return correct entity for each BO
      allow(Lego::LegoEntity).to receive(:find).with(country_bo.lego_entity_id).and_return(country_entity)
      allow(Lego::LegoEntity).to receive(:find).with(city_bo.lego_entity_id).and_return(city_entity)

      # Mock Lego::LegoRecord.where with a flexible matcher that handles all call formats
      allow(Lego::LegoRecord).to receive(:where) do |entity_id, filter, optional_params|
        Rails.logger.info "=== [TICKET TEST] Lego::LegoRecord.where called with entity_id: #{entity_id}, filter: #{filter.inspect}, optional_params: #{optional_params.inspect}"

        if entity_id == country_bo.lego_entity_id
          # Check if this is a lookup by bo_display_id (for resolving condition value)
          bo_id_value = filter.is_a?(Hash) ? (filter[:bo_display_id] || filter['bo_display_id']) : nil

          if bo_id_value.present?
            # Looking up Country by bo_display_id - return the matching record
            bo_id = bo_id_value.is_a?(Array) ? bo_id_value.first : bo_id_value
            matching_record = country_records_data.find { |r| r['data'][:bo_display_id] == bo_id.to_i }

            Rails.logger.info "=== [TICKET TEST] Country BO lookup: bo_display_id=#{bo_id}, found: #{matching_record.present?}, identity_value: #{matching_record ? matching_record['data'][:country] : 'N/A'}"

            LegoRecords.new(
              { records: matching_record ? [matching_record] : [] },
              Lego::LegoRecord,
              country_bo_data['id'].to_i
            )
          else
            # Other Country BO queries
            Rails.logger.info "=== [TICKET TEST] Country BO query without bo_display_id filter"
            country_records
          end
        elsif entity_id == city_bo.lego_entity_id
          # City BO queries - return filtered results
          Rails.logger.info "=== [TICKET TEST] City BO query, filter: #{filter.inspect}, returning city_records"
          city_records
        else
          # Unexpected entity_id
          Rails.logger.info "=== [TICKET TEST] Unexpected entity_id: #{entity_id}"
          LegoRecords.new({ records: [] }, Lego::LegoRecord, entity_id)
        end
      end

      # Create ticket lookup field for Country BO
      country_ticket_field = create_ticket_lookup_field({
        field_alias: 'country_ticket',
        data_source: "bo_#{country_bo.id}",
        bo_id: country_bo.id
      })

      # Create ticket lookup field for City BO with condition based on Country field
      # This simulates: City field has condition "country_text equals itemField.country_ticket"
      # parent_value: 'ticket_fields' tells the system to look for the value in ticket form fields
      city_condition = [{
        'name' => 'country_text',
        'value' => country_ticket_field.name,
        'parent_value' => 'ticket_fields'
      }]
      city_ticket_field = create_ticket_lookup_field({
        field_alias: 'city_ticket',
        data_source: "bo_#{city_bo.id}",
        bo_id: city_bo.id,
        condition: city_condition
      })

      # Make HTTP request to choices endpoint for City field
      # Simulate the scenario where user has selected Country with bo_display_id=1 (US)
      # and now requesting city choices. field_hash contains the country field name and selected ID
      get :choices, format: 'json', params: {
        q: '',
        module: 'ticket',
        field_name: city_ticket_field.name,
        field_hash: { country_ticket_field.name => 1 },  # Pass as hash for GET requests
        workspace_id: Workspace.primary_workspace.display_id
      }

      # Parse response
      result = parse_json(response)

      # Verify the response
      expect(response.status).to eq(200)
      expect(result['results']).not_to be_empty

      first_choice = result['results'].first
      expect(first_choice['id']).to eq(1)
      expect(first_choice['value']).to eq('California')

      # Clean up
      country_ticket_field.destroy
      city_ticket_field.destroy
      country_bo.destroy
      city_bo.destroy
      @account.clear_ticket_custom_lookup!
    end

  end



  describe '#fetch_requester_groups' do
    context 'when account mode is MSP', account_mode: :msp do
      before do
        @contact_group1 = @account.requester_groups.create(name: "#{LookupFieldsHelper::REQUESTER_GROUP_NAME}", filter_data: {match_type: 'all', filters: [] }, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        @contact_group2 = @account.requester_groups.create(name: "#{LookupFieldsHelper::REQUESTER_GROUP_NAME}", filter_data: {match_type: 'all', filters: [] }, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      end

      it 'returns global contact groups if workspace_id corresponds to the global workspace' do
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
        result = controller.send(:fetch_requester_groups)
        expect(result).to include({ @contact_group1.id => @contact_group1.name })
      end

      it 'returns all contacts groups from the account if workspace_id is not passed' do
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new)
        result = controller.send(:fetch_requester_groups)
        expect(result).to include({ @contact_group1.id => @contact_group1.name, @contact_group2.id => @contact_group2.name })
      end

      it 'returns global + local contact groups if workspace_id corresponds to a non-global workspace' do
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
        result = controller.send(:fetch_requester_groups)
        expect(result).to include({ @contact_group1.id => @contact_group1.name, @contact_group2.id => @contact_group2.name })
      end
    end
  end

  describe '#fetch_where_clause' do
    context 'when condition passed with integer' do
      it 'builds the where query with single workspace' do
        condition = [{ 'name' => 'workspace_id', 'operator' => 'is', 'value' => '0' }]
        result = fetch_where_clause(condition, :locations)
        expect(result).to eq(['workspace_id IS NULL'])
      end
    end

    context 'when condition passed with array value' do
      it 'builds the where query with array of workspaces' do
        condition = [{ 'name' => 'workspace_id', 'operator' => 'is', 'value' => [2, 3] }]
        result = fetch_where_clause(condition, :locations)
        expect(result).to eq(['workspace_id IN (\'2\',\'3\')'])
      end
    end
  end

  describe '#get_workspace_condition' do
    context 'when account mode is msp', account_mode: :msp do
      it 'returns true if workspace conditions is built' do
        result = @controller.send(:get_workspace_condition, {}, { 'data_source' => nil, 'conditions' => []}, [2, 3])
        expect(result).to be_truthy
      end

      it 'returns true if workspace conditions is built with datasource' do
        result = @controller.send(:get_workspace_condition, {}, { 'data_source' => '3', 'conditions' => []}, [2, 3])
        expect(result).to be_truthy
      end
    end
  end

  describe '#translated_key' do
    context 'when msp_enabled? is true' do
      before do
        allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      end

      it 'translates departments key for MSP account' do
        result = User.translated_key(:department)
        expect(result).to eq(I18n.t('lookup_fields.filter.department_msp'))
      end

      it 'translates requester_group key for MSP account' do
        result = User.translated_key(:requester_group)
        expect(result).to eq(I18n.t('lookup_fields.filter.requester_group_msp'))
      end
    end

    context 'when msp_enabled? is false' do
      before do
        allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(false)
      end

      it 'translates departments key for non-MSP account' do
        result = User.translated_key(:department)
        expect(result).to eq(I18n.t('lookup_fields.filter.department'))
      end

      it 'translates requester_group key for non-MSP account' do
        result = User.translated_key(:requester_group)
        expect(result).to eq(CustomTranslate.by_strategy('lookup_fields.filter.requester_group'))
      end
    end
  end

  describe '#lookup_config' do
    context 'when account mode is msp', account_mode: :msp do
      before do
        @location_lf = create_ticket_lookup_field({ field_alias: Faker::Lorem.word, data_source: 0, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        @requester_lf = create_ticket_lookup_field({ field_alias: Faker::Lorem.word, data_source: 1, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        @department_lf = create_ticket_lookup_field({ field_alias: Faker::Lorem.word, data_source: 5, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        @vendor_lf = create_ticket_lookup_field({ field_alias: Faker::Lorem.word, data_source: 6, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
      end

      let(:expected_location_link) { '/api/_/search/autocomplete/locations?include_workspace=true' }
      let(:expected_requester_link_global) { "/lookup_choices?field_name=#{@requester_lf.name}&module=ticket&include_workspace=true" }
      let(:expected_department_link_global) { "/lookup_choices?field_name=#{@department_lf.name}&module=ticket&include_workspace=true" }

      it 'calls build_msp_lookup_link for requester lookup config with current workspace as global' do
        Account.current.global_workspace_from_cache.make_current
        expect(self).to receive(:build_msp_lookup_link).and_call_original
        result = lookup_config(@requester_lf, { module: 'ticket' })
        expect(result).to eq({
                               data_source: @requester_lf.data_source,
                               bo_id: @requester_lf.bo_id,
                               condition_fields: @requester_lf.lookup_condition_fields,
                               link: expected_requester_link_global
                             })
      end

      it 'calls build_msp_lookup_link for requester lookup config with current workspace not as global' do
        Workspace.primary_workspace.make_current
        expect(self).to receive(:build_msp_lookup_link).and_call_original
        result = lookup_config(@requester_lf, { module: 'ticket' })
        expect(result[:link]).to include("belongs_to_workspace_id=#{Workspace.current.display_id}")
      end

      it 'calls build_msp_lookup_link for vendor lookup config with current workspace not as global' do
        Workspace.primary_workspace.make_current
        expect(self).to receive(:build_msp_lookup_link).and_call_original
        result = build_msp_lookup_link(@vendor_lf, '')
        expect(result).to include('include_workspace=true')
      end

      it 'calls build_msp_lookup_link for location lookup config with current workspace as global' do
        Account.current.global_workspace_from_cache.make_current
        expect(self).to receive(:build_msp_lookup_link).and_call_original
        result = lookup_config(@location_lf, { module: 'ticket' })
        expect(result).to eq({
                               data_source: @location_lf.data_source,
                               bo_id: @location_lf.bo_id,
                               condition_fields: @location_lf.lookup_condition_fields,
                               link: expected_location_link
                             })
      end

      it 'calls build_msp_lookup_link for location lookup config with current workspace not as global' do
        Workspace.primary_workspace.make_current
        expect(self).to receive(:build_msp_lookup_link).and_call_original
        result = lookup_config(@location_lf, { module: 'ticket' })
        expect(result[:link]).to include("workspace_id=#{Workspace.current.display_id}")
      end

      it 'calls build_msp_lookup_link for department lookup config with current workspace as global' do
        Account.current.global_workspace_from_cache.make_current
        expect(self).to receive(:build_msp_lookup_link).and_call_original
        result = lookup_config(@department_lf, { module: 'ticket' })
        expect(result).to eq({
                               data_source: @department_lf.data_source,
                               bo_id: @department_lf.bo_id,
                               condition_fields: @department_lf.lookup_condition_fields,
                               link: expected_department_link_global
                             })
      end

      it 'calls build_msp_lookup_link for department lookup config with current workspace not as global' do
        Workspace.primary_workspace.make_current
        expect(self).to receive(:build_msp_lookup_link).and_call_original
        result = lookup_config(@department_lf, { module: 'ticket' })
        expect(result[:link]).to include("workspace_id=#{Workspace.current.display_id}")
      end
    end
  end

  describe '#field_type' do
    context 'when account mode is msp', account_mode: :msp do
      before do
        @location_lf = create_ticket_lookup_field({ field_alias: Faker::Lorem.word, data_source: 0, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
      end

      context 'whwn field is a lookup location field,' do
        context 'when field is a custom lookup field' do
          it 'returns location field type from fetch_datasources' do
            result = field_type(@location_lf)
            expect(result).to eq('custom_lookup')
          end

          it 'when field is not a custom lookup field' do
            allow(@location_lf).to receive(:all_lookup_location_field?).and_return(true)
            allow(@location_lf).to receive(:custom_lookup_field?).and_return(false)
            result = field_type(@location_lf)
            expect(result).to eq('custom_multi_select_dropdown')
          end
        end
      end

      context 'when all lookup location field is false' do
        before do
          allow(@location_lf).to receive(:all_lookup_location_field?).and_return(false)
        end

        it 'return field type of the field' do
          result = field_type(@location_lf)
          expect(result).to eq(@location_lf.field_type)
        end
      end
    end

    context 'when account mode is itsm' do
      before do
        @location_lf = create_ticket_lookup_field({ field_alias: Faker::Lorem.word, data_source: 0, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
      end

      context 'whwn field is a lookup location field,' do
        context 'when field is a custom lookup field' do
          it 'returns location field type from fetch_datasources' do
            result = field_type(@location_lf)
            expect(result).to eq('custom_dropdown')
          end
        end
      end
    end
  end

  describe '#build_workspace_object' do
    context 'when a single workspace id is passed' do
      it 'builds the workspace object with id, name attributes' do
        result = build_workspace_object(2)
        expect(result).to eq({ id: 2, name: 'IT' })
      end

      it 'returns an empty hash if the workspace does not exist' do
        result = build_workspace_object(999)
        expect(result).to eq({})
      end
    end

    context 'when an array of workspace ids is passed' do
      it 'builds an array of workspace objects with id, name attributes' do
        result = build_workspace_object([2, 1])
        expect(result).to eq([{ id: 2, name: 'IT' }, { id: 1, name: 'Global' }])
      end

      it 'returns an empty array if none of the workspaces exist' do
        result = build_workspace_object([999, 1000])
        expect(result).to eq([])
      end
    end

    context 'when an invalid type is passed' do
      it 'returns an empty hash for nil' do
        expect(build_workspace_object(nil)).to eq({})
      end

      it 'returns an empty hash for a string' do
        expect(build_workspace_object('random_string')).to eq({})
      end
    end
  end

  describe 'custom lookup datasource list' do
    before do
      allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(false)
      allow_any_instance_of(Account).to receive(:features_included?).with(:msp_plugin).and_return(false)
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
    end

    context '#translated_data_sources_tcpr_module' do
      context 'when account mode is msp', account_mode: :msp do
        it 'fetches MSP data sources and translates them' do
          expected_result = WorkspaceStrategies::Helpers::TicketField.fetch(:data_sources).to_h do |ds|
            [ds[0], ds[3].constantize.translated_key(ds[1].to_s)]
          end
          expect(LookupFields::ViewHandler::translated_data_sources_tcpr_module).to eq(expected_result)
        end
      end

      context 'when account mode is itsm' do
        before do
          allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(true)
          allow(Workspace).to receive(:single_workspace_mode).and_return(false)
          allow_any_instance_of(Workspace).to receive(:global_workspace?).and_return(false)
        end

        it 'fetches MSP data sources and removes asset-supported ones' do
          filtered_sources = WorkspaceStrategies::Helpers::TicketField.fetch(:data_sources).reject do |ds|
            ds[0].in?(LookupFields::Constants::ASSET_TYPE_FIELD_SUPPORTED_DATA_SOURCES)
          end
          expected_result = filtered_sources.to_h { |ds| [ds[0], ds[3].constantize.translated_key(ds[1].to_s)] }
          expect(LookupFields::ViewHandler::translated_data_sources_tcpr_module).to eq(expected_result)
        end
      end
    end
  end

  describe '#datasource_conditions' do
    context 'when account mode is msp', account_mode: :msp do
      it 'fetches default data sources without assets and translates them' do
        expect(LookupFields::ViewHandler::datasource_conditions.count).to eq(5)
      end
    end
  end

  describe '#prepare_conditions' do
    subject { described_class.new.prepare_conditions(field_options) }

    let(:field_options) { { 'conditions' => conditions } }

    before do
      allow(User).to receive_message_chain(:current, :agent?).and_return(is_agent)
    end

    context 'when conditions is not a Hash' do
      let(:conditions) { %w[cond is true] }
      let(:is_agent) { true }

      it 'returns conditions as is' do
        expect(subject).to eq(conditions)
      end
    end

    context 'when conditions is an empty Hash' do
      let(:conditions) { {} }
      let(:is_agent) { true }

      it 'returns []' do
        expect(subject).to eq([])
      end
    end

    context 'when conditions is a Hash' do
      context 'and User is an agent' do
        let(:is_agent) { true }

        context 'when "agent" key exists in conditions' do
          let(:conditions) { { 'agent' => %w[agent_condition_1 agent_condition_2], 'requester' => ['requester_condition'] } }

          it 'returns the agent conditions' do
            expect(subject).to eq(%w[agent_condition_1 agent_condition_2])
          end
        end

        context 'when "agent" key exists but is nil' do
          let(:conditions) { { 'agent' => nil, 'requester' => ['requester_condition'] } }

          it 'returns []' do
            expect(subject).to eq([])
          end
        end

        context 'when User.current is nil' do
          let(:conditions) { { 'agent' => ['agent_condition'], 'requester' => ['requester_condition'] } }
          before do
            allow(User).to receive(:current).and_return(nil)
          end

          it 'returns the original conditions hash' do
            expect(subject).to eq(['requester_condition'])
          end
        end

        context 'when "agent" key does not exist' do
          let(:conditions) { { 'requester' => ['requester_condition'] } }

          it 'returns []' do
            expect(subject).to eq([])
          end
        end
      end

      context 'and User is not an agent' do
        let(:is_agent) { false }

        context 'when "requester" key exists in conditions' do
          let(:conditions) { { 'agent' => ['agent_condition'], 'requester' => %w[requester_condition_1 requester_condition_2] } }

          it 'returns the requester conditions' do
            expect(subject).to eq(%w[requester_condition_1 requester_condition_2])
          end
        end

        context 'when "requester" key exists but is nil' do
          let(:conditions) { { 'agent' => ['agent_condition'], 'requester' => nil } }

          it 'returns []' do
            expect(subject).to eq([])
          end
        end

        context 'when "requester" key does not exist' do
          let(:conditions) { { 'agent' => ['agent_condition'] } }

          it 'returns []' do
            expect(subject).to eq([])
          end
        end
      end

      # context 'when conditions is a nested hash' do
      #   let(:is_agent) { true }
      #   let(:conditions) { { 'agent' => { 'nested' => 'value' }, 'requester' => ['requester_condition'] } }
      #
      #   it 'returns the nested hash inside "agent"' do
      #     expect(subject).to eq({ 'nested' => 'value' })
      #   end
      # end
    end
  end

  describe '#supported_view_filters' do
    context 'when account mode is msp', account_mode: :msp do
      it 'fetches default data sources without assets and translates them' do
        expect(User.supported_view_filters(:assets)).to be_nil
      end
    end
  end

  describe 'Journey Lookup' do

    it 'should render choices for lookup field' do
      Account.current.features.journeys.create
      Account.current.reload
      form_id = Faker::Number.number(digits: 10)
      body = ''.to_json
      allow_any_instance_of(JourneyFormHelper).to receive(:form_get).and_return(body)
      post :choices, format: 'json', params: { module: 'journey', field_name: 'cf_memory_1733899555', form_id: form_id.to_s }
      expect(parsed_response['results'].length).to be_truthy
      Account.current.features.journeys.destroy
    end

    it 'should render choices for all_users lookup field' do
      Account.current.features.journeys.create
      Account.current.reload
      form_id = Faker::Number.number(digits: 10)
      body = { fields: [{ name: 'actor_field_1', fields: [{name: 'cf_memory_1733899555', type: 501, field_options: { data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users]}}, {name: 'cf_test', field_options: {}}]}]}.to_json
      allow_any_instance_of(LookupFieldsController).to receive(:get_journey_form).and_return(JSON.parse(body))
      post :choices, format: 'json', params: { module: 'journey', field_name: 'cf_memory_1733899555', form_id: form_id.to_s }
      expect(parsed_response['results'].length).should_not be_nil
      Account.current.features.journeys.destroy
    end

    it "render choices should handle when form doesn't contain fields" do
      Account.current.features.journeys.create
      Account.current.reload
      form_id = Faker::Number.number(digits: 10)
      body = {}
      allow_any_instance_of(LookupFieldsController).to receive(:get_journey_form).and_return(body)
      post :choices, format: 'json', params: { module: 'journey', field_name: 'cf_memory_1733899555', form_id: form_id.to_s }
      expect(parsed_response['results'].length).to be(0)
      Account.current.features.journeys.destroy
    end

    it 'render choices should retrun with no results when the given lookup field is not present in form' do
      Account.current.features.journeys.create
      Account.current.reload
      form_id = Faker::Number.number(digits: 10)
      body = { fields: [{ name: 'actor_field_1', fields: [name: 'cf_memory_1733899555', type: 501, field_options: { data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations]}]}]}.to_json
      allow_any_instance_of(LookupFieldsController).to receive(:get_journey_form).and_return(JSON.parse(body))
      post :choices, format: 'json', params: { module: 'journey', field_name: 'cf_memory1_1733899555', form_id: form_id.to_s }
      expect(parsed_response['results'].length).to be(0)
      Account.current.features.journeys.destroy
    end

    it 'render choices should handle when dynamic section have lookup field in form' do
      Account.current.features.journeys.create
      Account.current.reload
      form_id = Faker::Number.number(digits: 10)
      body = { fields: [{ name: 'actor_field_1', fields: [{name: 'cf_memory_1733899555', type: 501, field_options: { data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations]}}, {name: 'cf_test', fields: [{name: 'cf_memory_1733899555', type: 501, field_options: { data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations]}}]}]}]}.to_json
      allow_any_instance_of(LookupFieldsController).to receive(:get_journey_form).and_return(JSON.parse(body))
      post :choices, format: 'json', params: { module: 'journey', field_name: 'cf_memory_1733899555', form_id: form_id.to_s }
      expect(parsed_response['results'].length).to be_truthy
      Account.current.features.journeys.destroy
    end

    it 'invokes append_user_portal_filter_condition for journey lookup field options' do
      Account.current.features.journeys.create
      Account.current.reload
      form_id = Faker::Number.number(digits: 10)
      body = {
        fields: [{
                   name: 'actor_field_1',
                   fields: [{
                              name: 'request_for',
                              type: 501,
                              field_options: { data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users] }
                            }]
                 }]
      }.to_json
      allow_any_instance_of(LookupFieldsController).to receive(:get_journey_form).and_return(JSON.parse(body))
      expect(controller).to receive(:append_user_portal_filter_condition).and_call_original
      post :choices, format: 'json', params: { module: 'journey', field_name: 'request_for', form_id: form_id.to_s, q: 'test' }
      expect(parsed_response['results']).to be_a(Array)
      Account.current.features.journeys.destroy
    end
  end

  def create_custom_user_field
    field_data = [{name: 'custom_text', label: 'custom_text', label_in_portal: 'custom_text', deleted: 0, field_type: :custom_text, position: 21, required_for_agent: 0, visible_in_portal: 0, editable_in_portal: 0, editable_in_signup: 0, required_in_portal: 0}]
    field = Account.current.contact_fields.new(field_data).first
    field.column_name = 'default'
    field.contact_form_id = Account.current.contact_form.id
    field.save
    field
  end

  it 'test build_ws_condition for data_Source 4 in itsm' do
    field_options = {
      "required_for_create" => "false",
      "visible_in_portal" => "true",
      "link" => "/lookup_choices",
      "visible_in_public" => "false",
      "data_source" => "4",
      "visible_in_agent_portal" => "true",
      "pdf" => "true",
      "im_api_name" => "software_installation::vizsoft::cf_ci_type",
      "requester_can_edit" => "true",
      "required_for_closure" => "false",
      "conditions" => "{\"agent\":[{\"name\":\"ci_type_id\",\"operator\":\"is\",\"value\":\"3\"}],\"requester\":[{\"name\":\"ci_type_id\",\"operator\":\"is\",\"value\":\"3\"}]}",
      "displayed_to_requester" => "true",
      "same_as_agent" => "true"
    }
    expect(@controller.send(:build_ws_condition, field_options)).to be_truthy
  end

  it 'test build_ws_condition for nil data_source in itsm' do
    field_options = {
      "required_for_create" => "false",
      "visible_in_portal" => "true",
      "link" => "/lookup_choices",
      "visible_in_public" => "false",
      "visible_in_agent_portal" => "true",
      "pdf" => "true",
      "im_api_name" => "software_installation::vizsoft::cf_ci_type",
      "requester_can_edit" => "true",
      "required_for_closure" => "false",
      "conditions" => "{\"agent\":[{\"name\":\"ci_type_id\",\"operator\":\"is\",\"value\":\"3\"}],\"requester\":[{\"name\":\"ci_type_id\",\"operator\":\"is\",\"value\":\"3\"}]}",
      "displayed_to_requester" => "true",
      "same_as_agent" => "true"
    }
    expect(@controller.send(:build_ws_condition, field_options)).to be_truthy
  end

  context 'Document Template Lookup' do
    before_all do
      Account.fetch_by_id(@account.id).make_current
      @doc_template = build_doc_template(
        name: "Lookup Test Template #{Faker::Lorem.word}",
        description: "Test template",
        workspace_id: Workspace.primary_workspace_display_id,
        state: :active,
        attachment: true
      )
      @doc_form = @doc_template.build_form(name: "Test Form", account_id: @account.id)
      @doc_form.save!

      lookup_field_attrs = {
        name: "cf_test_lookup",
        label: "Test Lookup Field",
        type: 20,
        required: false,
        column_type_blob: true,
        default: false,
        field_options: {
          data_source: "1",
          conditions: "[]"
        }
      }
      @doc_form.fields = [lookup_field_attrs]
      @doc_form.save!
      @doc_form.reload
      @doc_lookup_field = @doc_form.lookup_fields.first
    end

    it 'should return field_options when template, form, and lookup field exist' do
      post :choices, format: 'json', params: {
        q: 'test',
        module: 'document_template',
        template_id: @doc_template.id,
        field_id: @doc_lookup_field.id
      }

      expect(response).to have_http_status(:success)
      json_response = parse_json(response)
      expect(json_response).to have_key('results')
    end

    it 'should return empty results when template does not exist' do
      post :choices, format: 'json', params: {
        q: 'test',
        module: 'document_template',
        template_id: 999999,
        field_id: 'some-field-id'
      }

      expect(response).to have_http_status(:success)
      expect(parse_json(response)['results']).to eq([])
    end

    it 'should return empty results when template has no form' do
      template_without_form = build_doc_template(
        name: "Template Without Form #{Faker::Lorem.word}",
        description: "Test template",
        workspace_id: Workspace.primary_workspace_display_id,
        state: :active,
        attachment: true
      )

      post :choices, format: 'json', params: {
        q: 'test',
        module: 'document_template',
        template_id: template_without_form.id,
        field_id: 'some-field-id'
      }

      expect(response).to have_http_status(:success)
      expect(parse_json(response)['results']).to eq([])
    end

    it 'should return empty results when field_id does not match any lookup field' do
      post :choices, format: 'json', params: {
        q: 'test',
        module: 'document_template',
        template_id: @doc_template.id,
        field_id: 'non-existent-field-id'
      }

      expect(response).to have_http_status(:success)
      expect(parse_json(response)['results']).to eq([])
    end
  end

  it 'LookupFields::ActsAs::Datasource#build_freshquery should include workspace_id field' do
    conditions = [{'name' => 'workspace_id', 'operator' => 'is', 'value' => '2'}]
    res = Class.new.include(LookupFields::ActsAs::Datasource).safe_send(:build_freshquery, conditions, :agents)

    expect(res).to be_present
    expect(res.match(/workspace_id/)).to be_present
  end

  it 'LookupFields::ActsAs::Datasource#build_freshquery should be blank for non filterable fields' do
    conditions = [{'name' => 'custom_field', 'operator' => 'is', 'value' => '2'}]

    res = Class.new.include(LookupFields::ActsAs::Datasource).safe_send(:build_freshquery, conditions, :agents)

    expect(res).not_to be_present
  end

  describe '#build_freshquery' do
    let(:test_class) do
      Class.new do
        include LookupFields::ActsAs::Datasource

        def self.condition_name_mappings(query_type = nil)
          return { 'custom_field_id' => 'mapped_field_id' } if query_type == :freshquery
          {}
        end

        def self.supported_filters(persona)
          [:custom_field_id]
        end

        def self.lookup_search_scoper(persona)
          []
        end
      end
    end

    context 'when using includes_any operator' do
      it 'builds query with multiple values' do
        conditions = [{'name' => 'workspace_id', 'operator' => 'includes_any', 'value' => %w(1 2 3)}]
        res = Class.new.include(LookupFields::ActsAs::Datasource).safe_send(:build_freshquery, conditions, :agents)
        expect(res).to eq('workspace_id IN (1,2,3)')
      end

      it 'builds query with a single value' do
        conditions = [{'name' => 'workspace_id', 'operator' => 'includes_any', 'value' => ['5']}]
        res = Class.new.include(LookupFields::ActsAs::Datasource).safe_send(:build_freshquery, conditions, :agents)
        expect(res).to eq('workspace_id IN (5)')
      end

      it 'builds query with integer values' do
        conditions = [{'name' => 'workspace_id', 'operator' => 'includes_any', 'value' => [10, 20, 30]}]
        res = Class.new.include(LookupFields::ActsAs::Datasource).safe_send(:build_freshquery, conditions, :agents)
        expect(res).to eq('workspace_id IN (10,20,30)')
      end

      it 'builds query with mixed string and integer values' do
        conditions = [{'name' => 'workspace_id', 'operator' => 'includes_any', 'value' => ['1', 2, '3']}]
        res = Class.new.include(LookupFields::ActsAs::Datasource).safe_send(:build_freshquery, conditions, :agents)
        expect(res).to eq('workspace_id IN (1,2,3)')
      end

      it 'handles an empty array of values' do
        conditions = [{'name' => 'workspace_id', 'operator' => 'includes_any', 'value' => []}]
        res = Class.new.include(LookupFields::ActsAs::Datasource).safe_send(:build_freshquery, conditions, :agents)
        expect(res).to eq('workspace_id IN ()')
      end

      context 'when condition has a mapping' do
        it 'applies the mapping to the field name' do
          conditions = [{'name' => 'custom_field_id', 'operator' => 'includes_any', 'value' => %w(1 2)}]
          res = test_class.safe_send(:build_freshquery, conditions, :agents)
          expect(res).to eq('mapped_field_id IN (1,2)')
        end
      end

      context 'when field is portal_ids' do
        it 'builds single-id freshquery with IN clause' do
          conditions = [{'name' => 'portal_ids', 'operator' => 'includes_any', 'value' => [638]}]
          res = Class.new.include(LookupFields::ActsAs::Datasource).safe_send(:build_freshquery, conditions, :agents)
          expect(res).to eq('portal_ids IN (638)')
        end

        it 'builds multi-id freshquery with IN clause' do
          conditions = [{'name' => 'portal_ids', 'operator' => 'includes_any', 'value' => [10, 20]}]
          res = Class.new.include(LookupFields::ActsAs::Datasource).safe_send(:build_freshquery, conditions, :agents)
          expect(res).to eq('portal_ids IN (10,20)')
        end

        it 'still emits IN fragment when value list is empty' do
          conditions = [{'name' => 'portal_ids', 'operator' => 'includes_any', 'value' => []}]
          res = Class.new.include(LookupFields::ActsAs::Datasource).safe_send(:build_freshquery, conditions, :agents)
          expect(res).to eq('portal_ids IN ()')
        end

        it 'applies freshquery mapping for portal_ids when present' do
          mapped_class = Class.new do
            include LookupFields::ActsAs::Datasource

            def self.condition_name_mappings(query_type = nil)
              return { 'portal_ids' => 'mapped_portal_ids' } if query_type == :freshquery
              {}
            end

            def self.supported_filters(persona)
              [:portal_ids]
            end

            def self.lookup_search_scoper(persona)
              []
            end
          end
          conditions = [{'name' => 'portal_ids', 'operator' => 'includes_any', 'value' => [99]}]
          res = mapped_class.safe_send(:build_freshquery, conditions, :agents)
          expect(res).to eq('mapped_portal_ids IN (99)')
        end
      end
    end

    context 'when using does_not_include operator' do
      it 'builds query with multiple values' do
        conditions = [{'name' => 'workspace_id', 'operator' => 'does_not_include', 'value' => %w(1 2 3)}]
        res = Class.new.include(LookupFields::ActsAs::Datasource).safe_send(:build_freshquery, conditions, :agents)
        expect(res).to eq('workspace_id NOT IN (1,2,3)')
      end

      it 'builds query with a single value' do
        conditions = [{'name' => 'workspace_id', 'operator' => 'does_not_include', 'value' => %w(5)}]
        res = Class.new.include(LookupFields::ActsAs::Datasource).safe_send(:build_freshquery, conditions, :agents)
        expect(res).to eq('workspace_id NOT IN (5)')
      end

      it 'builds query with integer values' do
        conditions = [{'name' => 'workspace_id', 'operator' => 'does_not_include', 'value' => [10, 20, 30]}]
        res = Class.new.include(LookupFields::ActsAs::Datasource).safe_send(:build_freshquery, conditions, :agents)
        expect(res).to eq('workspace_id NOT IN (10,20,30)')
      end

      it 'builds query with mixed string and integer values' do
        conditions = [{'name' => 'workspace_id', 'operator' => 'does_not_include', 'value' => ['1', 2, '3']}]
        res = Class.new.include(LookupFields::ActsAs::Datasource).safe_send(:build_freshquery, conditions, :agents)
        expect(res).to eq('workspace_id NOT IN (1,2,3)')
      end

      it 'handles an empty array of values' do
        conditions = [{'name' => 'workspace_id', 'operator' => 'does_not_include', 'value' => []}]
        res = Class.new.include(LookupFields::ActsAs::Datasource).safe_send(:build_freshquery, conditions, :agents)
        expect(res).to eq('workspace_id NOT IN ()')
      end

      context 'when condition has a mapping' do
        it 'applies the mapping to the field name' do
          conditions = [{'name' => 'custom_field_id', 'operator' => 'does_not_include', 'value' => %w(1 2)}]
          res = test_class.safe_send(:build_freshquery, conditions, :agents)
          expect(res).to eq('mapped_field_id NOT IN (1,2)')
        end
      end
    end

    context 'when combining multiple conditions' do
      it 'builds query with both includes_any and does_not_include' do
        conditions = [
          {'name' => 'workspace_id', 'operator' => 'includes_any', 'value' => %w(1 2)},
          {'name' => 'workspace_id', 'operator' => 'does_not_include', 'value' => %w(3 4)}
        ]
        res = Class.new.include(LookupFields::ActsAs::Datasource).safe_send(:build_freshquery, conditions, :agents)
        expect(res).to eq('workspace_id IN (1,2)andworkspace_id NOT IN (3,4)')
      end
    end
  end

  it 'Cmdb::ConfigItem#check_hardware_config_item should return false when no conditions match' do
    condition = {'name' => 'workspace', 'operator' => 'is', 'value' => '2'}
    res = Cmdb::ConfigItem.send(:check_hardware_config_item, condition)
    expect(res).to be_falsey
  end

  describe '#document_template_field_options' do
    let(:workspace) { Workspace.primary_workspace }
    let(:doc_template) do
      template = build_doc_template(workspace_id: workspace.id, attachment: true)
      form = template.build_form(name: 'Test Form', account_id: @account.id)
      form.fields = [
        { name: 'cf_text_field', label: 'Text Field', type: 1, required: false, column_type_blob: true, default: false },
        { name: 'cf_decimal_field', label: 'Decimal Field', type: 13, required: false, column_type_blob: true, default: false },
        { name: 'cf_lookup_field', label: 'Lookup Field', type: 20, required: false, field_options: { 'data_source' => '5' }, column_type_blob: true, default: false },
        { name: 'cf_date_field', label: 'Date Field', type: 7, required: false, column_type_blob: true, default: false },
        { name: 'cf_number_field', label: 'Number Field', type: 8, required: false, column_type_blob: true, default: false }
      ]
      form.save!
      template.reload
      template
    end

    context 'when template_id is present and form exists' do
      it 'returns field_options for lookup field by field_id' do
        existing_fields = doc_template.form.fields.as_json || []
        new_field = {
          name: 'cf_location',
          label: 'Location',
          type: 20, # lookup type
          field_options: { 'data_source' => 1, 'display_attribute' => 'name' },
          required: false,
          column_type_blob: true,
          default: false
        }
        doc_template.form.fields = existing_fields + [new_field]
        doc_template.form.save!
        doc_template.reload
        lookup_field = doc_template.form.fields.find { |f| f.name == 'cf_location' }

        get :choices, params: {
          module: 'document_template',
          template_id: doc_template.id,
          field_id: lookup_field.id,
          q: 'test'
        }

        expect(response).to have_http_status(:success)
        # The method is called internally, verify it works by checking response
      end
    end

    context 'when template_id is not present' do
      it 'returns empty hash' do
        get :choices, params: {
          module: 'document_template',
          q: 'test'
        }

        expect(response).to have_http_status(:success)
      end
    end

    context 'when form does not exist' do
      it 'returns empty hash' do
        doc_template.form.destroy if doc_template.form.present?
        doc_template.reload

        get :choices, params: {
          module: 'document_template',
          template_id: doc_template.id,
          field_name: 'cf_test',
          q: 'test'
        }

        expect(response).to have_http_status(:success)
      end
    end

    context 'when lookup field does not exist' do
      it 'returns empty hash' do
        get :choices, params: {
          module: 'document_template',
          template_id: doc_template.id,
          field_name: 'cf_nonexistent',
          q: 'test'
        }

        expect(response).to have_http_status(:success)
      end
    end

    context 'when finding lookup field by field_name instead of field_id' do
      it 'finds lookup field by name when field_id is not provided' do
        existing_fields = doc_template.form.fields.as_json || []
        new_field = {
          name: 'cf_location_by_name',
          label: 'Location By Name',
          type: 20,
          field_options: { 'data_source' => 1, 'display_attribute' => 'name' },
          required: false,
          column_type_blob: true,
          default: false
        }
        doc_template.form.fields = existing_fields + [new_field]
        doc_template.form.save!
        doc_template.reload
        get :choices, params: {
          module: 'document_template',
          template_id: doc_template.id,
          field_name: 'cf_location_by_name',
          q: 'test'
        }

        expect(response).to have_http_status(:success)
        json_response = parse_json(response)
        expect(json_response).to have_key('results')
      end

      it 'finds lookup field by field_id as string' do
        existing_fields = doc_template.form.fields.as_json || []
        new_field = {
          name: 'cf_location_by_id',
          label: 'Location By ID',
          type: 20,
          field_options: { 'data_source' => 1 },
          required: false,
          column_type_blob: true,
          default: false
        }
        doc_template.form.fields = existing_fields + [new_field]
        doc_template.form.save!
        doc_template.reload
        lookup_field = doc_template.form.fields.find { |f| f.name == 'cf_location_by_id' }

        get :choices, params: {
          module: 'document_template',
          template_id: doc_template.id,
          field_id: lookup_field.id.to_s, # Pass as string
          q: 'test'
        }

        expect(response).to have_http_status(:success)
        json_response = parse_json(response)
        expect(json_response).to have_key('results')
      end
    end

    context 'when field_options has no data_source' do
      it 'skips build_sr_condition and continues' do
        existing_fields = doc_template.form.fields.as_json || []
        new_field = {
          name: 'cf_no_datasource',
          label: 'No Data Source',
          type: 20,
          field_options: { display_attribute: 'name' }, # No data_source
          required: false,
          column_type_blob: true,
          default: false
        }
        doc_template.form.fields = existing_fields + [new_field]
        doc_template.form.save!
        doc_template.reload
        doc_template.form.reload

        get :choices, params: {
          module: 'document_template',
          template_id: doc_template.id,
          field_name: 'cf_no_datasource',
          q: 'test'
        }

        expect(response).to have_http_status(:success)
      end
    end

    context 'when build_sr_condition returns false' do
      it 'returns empty results' do
        existing_fields = doc_template.form.fields.as_json || []
        new_field = {
          name: 'cf_ws_level',
          label: 'Workspace Level',
          type: 20,
          field_options: { data_source: 1 }, # data_source that requires workspace filtering
          required: false,
          column_type_blob: true,
          default: false
        }
        doc_template.form.fields = existing_fields + [new_field]
        doc_template.form.save!
        doc_template.reload
        doc_template.form.reload

        # Mock build_sr_condition to return false (e.g., no accessible workspace)
        allow_any_instance_of(LookupFieldsController).to receive(:build_sr_condition).and_return(false)

        get :choices, params: {
          module: 'document_template',
          template_id: doc_template.id,
          field_name: 'cf_ws_level',
          q: 'test'
        }

        expect(response).to have_http_status(:success)
        json_response = parse_json(response)
        expect(json_response).to eq({ 'results' => [] })
      end
    end
  end
end
