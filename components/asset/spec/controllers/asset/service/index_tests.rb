require_relative("./shared_index_tests")
require_relative("../../../spec_helper")

shared_examples 'index_tests' do
  include_examples 'shared_index_tests' do

  end

  Asset::ServiceConstants.base_services_features.each do |feature|
    define_method("test_index_without_#{feature}_feature") do
      begin
        (@account.features.public_send(feature).destroy
        @account.reload
        get(:index, controller_params)
        assert_response(403)
        match_json(request_error_pattern(:require_feature, :feature => "Cmdb,Display Alert Management,Service Awareness")))
      ensure
        (@account.features.public_send(feature).create
        @account.reload)
      end
    end
  end

  it("index") do
    get(:index, controller_params)
    assert_response(200)
  end

  it 'should search and filter services with workspace_id' do
    assets_array = [create_config_item(workspace_id: Workspace.current.display_id, ci_type_id: Cmdb::CiType.services.id)]
    allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(Search::Utils.wrap_paginate([assets_array.last], 1, 1, 1))
    get :index, controller_params
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    actual_response = parse_response(response.body)
    meta_hash = { 'total_items' => 1, 'total_pages' => 1, 'current_page' => 1 }
    expected_response = service_index_pattern(assets_array, meta_hash, false)
    assert_equal expected_response, actual_response
  end

  it("index for listing active services") do
    assets_array = []
    asset_type_id = @account.ci_types.services.id
    3.times do
      (assets_array << create_config_item(:ci_type_id => asset_type_id))
    end
    trashed_asset = assets_array.first
    trashed_asset.update_attribute(:deleted, true)
    get(:index, controller_params(:order_by => "id", :order_type => "asc"))
    assert_response(200)
    actual_response = parse_response(response.body)
    meta_hash = { "total_items" => 2, "total_pages" => 1, "current_page" => 1 }
    expected_response = service_index_pattern(assets_array[(1..-1)], meta_hash)
    expect(actual_response).to(eq(expected_response))
  end

  it("index for ordering by name") do
    assets_array = []
    asset_type_id = @account.ci_types.services.id
    3.times do |n|
      (assets_array << create_config_item(:name => ("test service - #{n}"), :ci_type_id => asset_type_id))
    end
    get(:index, controller_params(:order_by => "name", :order_type => "desc"))
    assert_response(200)
    actual_response = parse_response(response.body)
    meta_hash = { "total_items" => 3, "total_pages" => 1, "current_page" => 1 }
    expected_response = service_index_pattern(assets_array.reverse, meta_hash)
    expect(actual_response).to(eq(expected_response))
  end

  it("index with no results") do
    get(:index, controller_params)
    assert_response(200)
    actual_response = parse_response(response.body)
    meta_hash = { "total_items" => 0, "total_pages" => 1, "current_page" => 1 }
    expected_response = service_index_pattern([], meta_hash)
    expect(actual_response).to(eq(expected_response))
  end

  it("index with sideloads") do
    assets_array = []
    asset_type_id = @account.ci_types.services.id
    3.times do
      (assets_array << create_config_item(:ci_type_id => asset_type_id))
    end
    sideloads = ["type_fields"]
    get(:index, controller_params(:order_by => "id", :order_type => "asc", :include => sideloads.join(",")))
    assert_response(200)
    actual_response = parse_response(response.body)
    meta_hash = { "total_items" => 3, "total_pages" => 1, "current_page" => 1 }
    expected_response = service_index_pattern(assets_array, meta_hash, true)
    expect(actual_response).to(eq(expected_response))
  end

  it("index with invalid sideloads") do
    get(:index, controller_params(:order_by => "id", :order_type => "asc", :include => "invalid_sideload"))
    assert_response(400)
    match_json([bad_request_error_pattern('include', :not_included, list: Asset::AssetConstants::SIDE_LOADING.join(', '))])
  end

  it("index for listing trashed services") do
    assets_array = []
    asset_ids = []
    asset_type_id = @account.ci_types.services.id
    3.times do
      asset = create_config_item(:ci_type_id => asset_type_id)
      (asset_ids << asset.id)
      (assets_array << asset)
    end
    Cmdb::ConfigItem.where(:id => asset_ids[(1..-1)]).update_all(:deleted => true)
    get(:index, controller_params(:order_by => "id", :order_type => "asc", :trashed => true))
    assert_response(200)
    actual_response = parse_response(response.body)
    meta_hash = { "total_items" => 2, "total_pages" => 1, "current_page" => 1 }
    expected_response = service_index_pattern(assets_array[(1..-1)], meta_hash)
    expect(actual_response).to(eq(expected_response))
  end

  it("trashed list after perm delete should not show trashed services") do
    services = []
    2.times do
      (services << create_config_item(:ci_type_id => @account.ci_types.services.id, :deleted => true))
    end
    services.last.update(:trashed => true, :from_services => true)
    get(:index, controller_params(:trashed => true))
    assert_response(200)
    actual_response = parse_response(response.body)
    meta_hash = { "total_items" => 1, "total_pages" => 1, "current_page" => 1 }
    expected_response = service_index_pattern([services.first], meta_hash)
    expect(actual_response).to(eq(expected_response))
  end

  it("index with invalid fields") do
    get(:index, controller_params(:invalid_field => "dummy"))
    assert_response(400)
    match_json([bad_request_error_pattern("invalid_field", :invalid_field)])
  end

  it("index for pagination") do
    assets_array = []
    asset_type_id = @account.ci_types.services.id
    10.times do
      (assets_array << create_config_item(:ci_type_id => asset_type_id))
    end
    get(:index, controller_params(:order_by => "id", :order_type => "asc", :per_page => 5, :page => 2))
    assert_response(200)
    actual_response = parse_response(response.body)
    meta_hash = { "total_items" => 10, "total_pages" => 2, "current_page" => 2 }
    expected_response = service_index_pattern(assets_array[(5..-1)], meta_hash)
    expect(actual_response).to(eq(expected_response))
  end

  it("index to list all services for agents with global scope") do
    user = add_test_agent(@account, :group_id => create_group(@account).id, :user_roles_attributes => ([{ :role_id => create_role(:privilege_list => ([:view_ci])).id, :scope => User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"] }]))
    5.times do
      create_config_item(:ci_type_id => @account.ci_types.services.id, :group_id => create_group(@account).id)
    end
    login_as(user)
    @request.headers['Authorization'] = "Token #{auth_header}"
    @request.headers['run-as-user'] = user.email
    get(:index, controller_params)
    assert_response(200)
    expect(JSON.parse(response.body)["services"].count).to(eq(5))
  end

  it("index to list only group services for agents with group scope") do
    new_group = create_group(@account)
    asset_type_id = @account.ci_types.services.id
    create_config_item(:ci_type_id => asset_type_id, :group_id => new_group.id)
    create_config_item(:ci_type_id => asset_type_id, :group_id => create_group(@account).id)
    user = add_agent(@account, {group_id: new_group.id, user_roles_attributes: ([{ role_id: create_role(privilege_list: ([:view_ci])).id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }])})
    login_as(user)
    @request.headers['Authorization'] = "Token #{auth_header}"
    @request.headers['run-as-user'] = user.email
    get(:index, controller_params)
    assert_response(200)
    expect(JSON.parse(response.body)["services"].count).to(eq(1))
  end

  it("search with disabled service asset type") do
    begin
      (asset_name = Faker::Lorem.words(number: 1).join
      services_type = @account.ci_types.services
      services_type.update(:disabled => true)
      get(:index, controller_params(:search => asset_name))
      assert_response(400)
      match_json([bad_request_error_pattern("asset_type_id", nil, :code => :invalid_value, :prepend_msg => "Service asset type is disabled")]))
    ensure
      (services_type.update(:disabled => false)
      Cmdb::CiType.clear_from_cache)
    end
  end

  it("search with invalid params") do
    get(:index, controller_params(:search => "abc", :order_by => "1", :order_type => "1", :page => 0, :per_page => 0))
    assert_response(400)
    match_json([bad_request_error_pattern('order_by', :not_included, list: (Asset::ServiceConstants.sortable_base_fields + Asset::ServiceConstants.associated_order_by).join(',')), bad_request_error_pattern('order_type', :not_included, list: ApiConstants::ORDER_TYPE.map { |ord_typ| ord_typ.to_s }.uniq.join(',')), bad_request_error_pattern('page', :datatype_mismatch, expected_data_type: 'Positive Integer', code: :invalid_value), bad_request_error_pattern('per_page', :per_page_invalid, max_value: 100, code: :invalid_value)])
  end

  it("index with search order by name asc") do
    begin
      (service_type = @account.ci_types.services.id
      asset_names = ["mac book", "mac book pro", "air pods", "air pods pro", "samsung tab"]
      assets = []
      execute_in_utc_zone do
        5.times do |i|
          (assets << create_config_item(name: asset_names[i], ci_type_id: service_type))
        end
        (assets << create_config_item(name: 'air pods new', ci_type_id: service_type, deleted: true))
      end
      allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_asset_search_response(assets.select { |asset| asset.name =~ /mac book/ and (not asset.deleted) }, 2)))
      get(:index, controller_params(:search => "mac book", :order_by => "name", :order_type => "asc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      meta_hash = { "total_items" => 2, "total_pages" => 1, "current_page" => 1 }
      expected_response = service_index_pattern(assets[0, 2], meta_hash)
      expect(actual_response).to(eq(expected_response)))
    ensure
      (unstub_search_v2_query_handler_results
      destroy_created_ci_in_tests(assets))
    end
  end

  it("index with search order by name desc") do
    begin
      (service_type = @account.ci_types.services
      asset_names = ["mac book", "mac book pro", "air pods", "air pods pro", "samsung tab"]
      assets = []
      execute_in_utc_zone do
        5.times do |i|
          (assets << create_config_item(:name => asset_names[i], :ci_type_id => service_type.id))
        end
        (assets << create_config_item(:name => "mac book desktop", :ci_type_id => service_type.id, :deleted => true))
      end
      allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(stubbed_asset_search_response(assets.select { |asset| asset.name =~ /mac book/ and (not asset.deleted) }.reverse, 2)))
      get(:index, controller_params(:search => "mac book", :order_by => "name", :order_type => "desc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      meta_hash = { "total_items" => 2, "total_pages" => 1, "current_page" => 1 }
      expected_response = service_index_pattern(assets[0, 2].reverse, meta_hash)
      expect(actual_response).to(eq(expected_response)))
    ensure
      (unstub_search_v2_query_handler_results
      destroy_created_ci_in_tests(assets))
    end
  end

  it("search with pagination params") do
    begin
      (service_type = @account.ci_types.services
      asset_names = ["mac book", "mac book pro", "air pods", "air pods pro", "samsung tab"]
      assets = []
      execute_in_utc_zone do
        5.times do |i|
          (assets << create_config_item(:name => asset_names[i], :ci_type_id => service_type.id))
        end
        (assets << create_config_item(:name => "mac book desktop", :ci_type_id => service_type.id, :deleted => true))
      end
      allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(Search::V2::PaginationWrapper.new([assets.select { |asset| asset.name =~ /mac book/ and (not asset.deleted) }.reverse.first], :total_entries => 2, :page => 2, :per_page => 1)))
      get(:index, controller_params(:search => "mac book", :page => 2, :per_page => 1))
      assert_response(200)
      actual_response = parse_response(response.body)
      meta_hash = { "total_items" => 2, "total_pages" => 2, "current_page" => 2 }
      expected_response = service_index_pattern([assets[1]], meta_hash)
      expect(actual_response).to(eq(expected_response)))
    ensure
      (unstub_search_v2_query_handler_results
      destroy_created_ci_in_tests(assets))
    end
  end

  it("index for filter with valid field page num") do
    assets_array = []
    service_id = @account.ci_types.services.id
    5.times { (assets_array << create_config_item(:ci_type_id => service_id)) }
    search_service_filter_stub(assets_array, service_id, "ci_type_id: #{service_id} AND ( deleted:false AND disabled:false )", 5, 2, 2)
    meta_hash = { "total_items" => 5, "total_pages" => 3, "current_page" => 2 }
    get(:index, controller_params(page: 2, per_page: 2))
    assert_response(200)
    actual_response = parse_response(response.body)
    expected_response = service_index_pattern([assets_array.last], meta_hash, false)
    expect(actual_response).to(eq(expected_response))
  end

  it("index for filter with valid field trashed") do
    assets_array = []
    service_id = @account.ci_types.services.id
    2.times { (assets_array << create_config_item(:ci_type_id => service_id)) }
    search_service_filter_stub([assets_array.first], service_id, "ci_type_id: #{service_id} AND health: 2 AND ( deleted:true OR disabled:true )", 2, 1)
    meta_hash = { "total_items" => 2, "total_pages" => 1, "current_page" => 1 }
    assets_array.first.deleted = true
    get(:index, controller_params(trashed: true))
    assert_response(200)
    actual_response = parse_response(response.body)
    expected_response = service_index_pattern([assets_array.first], meta_hash, false)
    expect(actual_response).to(eq(expected_response))
  end

  it('index for filter with valid value page') do
    assets_array = []
    service = @account.ci_types.services.id
    2.times { (assets_array << create_config_item(ci_type_id: service)) }
    allow_any_instance_of(Freshquery::Runner).to(receive(:validate_and_transform_es_query).and_return(Freshquery::Response.new(true, "ci_type_id: #{service}")))
    get(:index, controller_params(page: 500))
    assert_response(200)
  end

  it("index for filter with group id") do
    service = @account.ci_types.services.id
    create_config_item(:ci_type_id => service)
    asset_with_group = create_config_item(:ci_type_id => service, :group_id => @account.groups.first.id)
    search_service_filter_stub([asset_with_group], service, "ci_type_id: #{service} AND group_id: #{asset_with_group.group_id} AND ( deleted:false AND disabled:false )", 1, 1)
    meta_hash = { "total_items" => 1, "total_pages" => 1, "current_page" => 1 }
    get(:index, controller_params)
    assert_response(200)
    actual_response = parse_response(response.body)
    expected_response = service_index_pattern([asset_with_group], meta_hash, false)
    expect(actual_response).to(eq(expected_response))
  end

  it("index for filter sub service types") do
    business_service_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:business_service]).id
    asset = create_config_item(:ci_type_id => business_service_id)
    search_service_filter_stub([asset], business_service_id, "ci_type_id: #{business_service_id} AND ( deleted:false AND disabled:false )", 1, 1)
    meta_hash = { "total_items" => 1, "total_pages" => 1, "current_page" => 1 }
    get(:index, controller_params)
    assert_response(200)
    actual_response = parse_response(response.body)
    expected_response = service_index_pattern([asset], meta_hash, false)
    expect(actual_response).to(eq(expected_response))
  end

  it("index for filter with invalid asset type id") do
    assets_array = []
    hardware = @account.ci_types.hardware
    (assets_array << create_config_item(ci_type_id: hardware.id))
    get(:index, controller_params(query_hash: [{ value: ([hardware.id + 100]), condition: 'asset_type_id', operator: 'is' }].to_json))
    assert_response(400)
    match_json([bad_request_error_pattern('query_hash', 'Asset type must be service', code: :invalid_value)])
  end

  it("index for filter with non service asset type id") do
    assets_array = []
    hardware = @account.ci_types.hardware
    (assets_array << create_config_item(ci_type_id: hardware.id))
    get(:index, controller_params(query_hash: [{ value: ([hardware.id]), condition: 'asset_type_id', operator: 'is' }].to_json))
    assert_response(400)
    match_json([bad_request_error_pattern('query_hash', 'Asset type must be service', code: :invalid_value)])
  end

  it("index for ember filter with valid field page num") do
    assets_array = []
    service_ci_type = @account.ci_types.services
    (assets_array << create_config_item(:ci_type_id => service_ci_type.id))
    (assets_array << create_config_item(:ci_type_id => @account.ci_types.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:business_service]).id))
    (assets_array << create_config_item(:ci_type_id => @account.ci_types.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:sales_service]).id))
    meta_hash = { "total_items" => 3, "total_pages" => 2, "current_page" => 2 }
    get(:index, controller_params(:query_hash => [{ :value => ([service_ci_type.id]), :condition => "asset_type_id", :operator => "is" }].to_json, :page => 2, :per_page => 2))
    assert_response(200)
    actual_response = parse_response(response.body)
    expected_response = service_index_pattern([assets_array.first], meta_hash, false)
    expect(actual_response).to(eq(expected_response))
  end

  it("index for ember filter with valid field trashed") do
    Timecop.freeze do
      assets_array = []
      asset_ids = []
      asset_type_id = @account.ci_types.services.id
      3.times do
        asset = create_config_item(ci_type_id: asset_type_id)
        (asset_ids << asset.id)
        (assets_array << asset)
      end
      Cmdb::ConfigItem.where(id: asset_ids[(1..-1)]).each { |item| item.update(deleted: true) }
      get(:index, controller_params(order_by: 'id', order_type: 'asc', trashed: true))
      assert_response(200)
      actual_response = parse_response(response.body)
      meta_hash = { 'total_items' => 2, 'total_pages' => 1, 'current_page' => 1 }
      expected_response = service_index_pattern(assets_array[(1..-1)], meta_hash)
      expect(actual_response).to(eq(expected_response))
    end
  end

  it("index for ember filter with invalid value page") do
    assets_array = []
    service = @account.ci_types.services.id
    2.times { (assets_array << create_config_item(:ci_type_id => service)) }
    get(:index, controller_params(query_hash: [{ value: (['2']), condition: 'health', operator: 'is' }].to_json, page: 500))
    assert_response(400)
    match_json([bad_request_error_pattern("page", "It should be a Positive Integer less than or equal to 40", :code => :invalid_value)])
  end

  it("index for ember filter with group id") do
    service = @account.ci_types.services.id
    asset_with_group = create_config_item(:ci_type_id => service, :group_id => @account.groups.first.id)
    meta_hash = { "total_items" => 1, "total_pages" => 1, "current_page" => 1 }
    get(:index, controller_params(query_hash: [{ value: ([asset_with_group.group_id.to_s]), condition: 'group_id', operator: 'is' }].to_json))
    assert_response(200)
    actual_response = parse_response(response.body)
    expected_response = service_index_pattern([asset_with_group], meta_hash, false)
    expect(actual_response).to(eq(expected_response))
  end

  it("index for ember filter sub service types") do
    business_service_ci_type = @account.ci_types.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:business_service])
    sales_service_id = @account.ci_types.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:sales_service]).id
    assets_array = []
    (assets_array << create_config_item(:ci_type_id => business_service_ci_type.id))
    allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(Search::V2::PaginationWrapper.new(assets_array, :total_entries => 2, :page => 1, :per_page => 30)))
    meta_hash = { "total_items" => 2, "total_pages" => 1, "current_page" => 1 }
    get(:index, controller_params(:query_hash => [{ :value => ([business_service_ci_type.id]), :condition => "asset_type_id", :operator => "is" }].to_json))
    assert_response(200)
    actual_response = parse_response(response.body)
    expected_response = service_index_pattern(assets_array, meta_hash, false)
    expect(actual_response).to(eq(expected_response))
  end

  it("index for ember filter with custom service asset type") do
    begin
      (service_ci_type = @account.ci_types.services
      custom_ci_type, assets_array = generate_bulk_services_for_filter(service_ci_type)
      expect_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).once.and_return(Search::V2::PaginationWrapper.new(assets_array, :total_entries => 4, :page => 1, :per_page => 30)))
      meta_hash = { "total_items" => 4, "total_pages" => 1, "current_page" => 1 }
      get(:index, controller_params(:query_hash => [{ :value => ([service_ci_type.id]), :condition => "asset_type_id", :operator => "is" }].to_json))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = service_index_pattern(assets_array, meta_hash, false)
      expect(actual_response).to(eq(expected_response)))
    ensure
      custom_ci_type.destroy
    end
  end

  it("index for ember filter with invalid asset type id") do
    assets_array = []
    hardware = @account.ci_types.hardware
    (assets_array << create_config_item(ci_type_id: hardware.id))
    get(:index, controller_params(query_hash: [{ value: ([hardware.id]), condition: 'asset_type_id', operator: 'is' }].to_json))
    assert_response(400)
    match_json([bad_request_error_pattern("query_hash", "Asset type must be service", :code => :invalid_value)])
  end

  it("index for ember filter with non service asset type id") do
    assets_array = []
    hardware = @account.ci_types.hardware
    (assets_array << create_config_item(:ci_type_id => hardware.id))
    get(:index, controller_params(:query_hash => [{ :value => ([hardware.id]), :condition => "asset_type_id", :operator => "is" }].to_json))
    assert_response(400)
    match_json([bad_request_error_pattern("query_hash", "Asset type must be service", :code => :invalid_value)])
  end

  it("index for ember filter with default created at filters") do
    service = @account.ci_types.services.id
    asset = create_config_item(:ci_type_id => service)
    meta_hash = { "total_items" => 1, "total_pages" => 1, "current_page" => 1 }
    get(:index, controller_params(:query_hash => [{ :value => "today", :condition => "created_at", :operator => "is_greater_than" }].to_json))
    assert_response(200)
    actual_response = parse_response(response.body)
    expected_response = service_index_pattern([asset], meta_hash, false)
    expect(actual_response['services'][0]['id']).to(eq(expected_response['services'][0]['id']))
  end

  it("index for ember filter with custom date range created at filters") do
    asset = create_config_item(:ci_type_id => @account.ci_types.services.id)
    meta_hash = { "total_items" => 1, "total_pages" => 1, "current_page" => 1 }
    get(:index, controller_params(:query_hash => [{ :value => ({ :from => Time.zone.now.yesterday, :to => Time.zone.now }), :condition => "created_at", :operator => "is_greater_than" }].to_json))
    assert_response(200)
    actual_response = parse_response(response.body)
    expected_response = service_index_pattern([asset], meta_hash, false)
    expect(actual_response['services'][0]['id']).to(eq(expected_response['services'][0]['id']))
  end

  ApiConstants::ORDER_TYPE.map { |ord_typ| ord_typ.to_s.downcase }.uniq.each do |order_by|
    define_method("test_index_for_ember_filter_sorted_by_health_#{order_by}}") do
      begin
        (assets_array = []
        service_id = @account.ci_types.services.id
        2.times { (assets_array << create_config_item(:ci_type_id => service_id)) }
        health_needs_attention = assets_array.first
        urgent_priority_ticket = create_ticket
        urgent_priority_ticket.update(:priority => TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])
        cmdb_request_params = { :item => health_needs_attention, :requestable => urgent_priority_ticket }
        health_needs_attention.update(:cmdb_requests => ([create_cmdb_request(cmdb_request_params)]))
        health_needs_attention.reload
        expect(health_needs_attention.health).to(eq(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention]))
        expect(Search::V2::QueryHandler).to receive(:new).with(includes(:freshquery => ("ci_type_id: #{service_id}"), :sort_by => (ServiceConstants::HEALTH_FIELD), :sort_direction => order_by))
        expect_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(Search::V2::PaginationWrapper.new(assets_array, :total_entries => 2, :page => 1, :per_page => 30)).once)
        assets_array.reverse! if order_by.eql?("desc")
        meta_hash = { "total_items" => 2, "total_pages" => 1, "current_page" => 1 }
        get(:index, controller_params(:query_hash => [{ :value => ([service_id]), :condition => "asset_type_id", :operator => "is" }].to_json, :order_by => (ServiceConstants::HEALTH_FIELD), :order_type => order_by))
        assert_response(200)
        match_json(service_index_pattern(assets_array, meta_hash, false)))
      ensure
        urgent_priority_ticket.destroy
      end
    end
  end

  ((Asset::ServiceConstants.sortable_base_fields + Asset::ServiceConstants.associated_order_by) - ["created_at", "updated_at", "health"]).each do |order_by_field|
    ApiConstants::ORDER_TYPE.map { |ord_typ| ord_typ.to_s.downcase }.uniq.each do |order_by|
      define_method("test_index_for_sort_by_#{order_by_field}_#{order_by}") do
        begin
          (assets_array = []
          params_hash = { :order_by => order_by_field, :order_type => order_by }
          (1..2).each do |n|
            user = add_agent_to_account(@account, :first_name => ("user_#{n}_#{Time.now.to_i}"), :active => true).user
            group = create_group(@account, :name => ("Group_#{n}_#{Time.now.to_i}"))
            group.agent_groups.create(:user_id => user.id, :group_id => group.id)
            (assets_array << create_config_item(:name => ("Test_Asset_#{n}"), :ci_type_id => @account.ci_types.create(:name => ("services_#{n}_#{Time.now.to_i}"), :label => ("services_#{n}_#{Time.now.to_i}"), :parent_ci_type => @account.ci_types.services.id, :ancestry => @account.ci_types.services.id.to_s), :group_id => group.id, :impact => Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN.values[(n - 1)], :agent_id => user.id))
          end
          get(:index, controller_params(params_hash))
          assert_response(200)
          actual_response = parse_response(response.body)
          meta_hash = { "total_items" => 2, "total_pages" => 1, "current_page" => 1 }
          assets_array.reverse! if order_by.eql?("desc")
          expected_response = service_index_pattern(assets_array, meta_hash)
          expect(actual_response).to(eq(expected_response)))
        ensure
          assets_array.each do |asset|
            ci_type = asset.ci_type
            asset.destroy
            ci_type.destroy
          end
        end
      end
    end
  end

  ApiConstants::ORDER_TYPE.map { |ord_typ| ord_typ.to_s.downcase }.uniq.each do |order_by|
    define_method("test_index_for_sort_by_health_#{order_by}") do
      begin
        (assets_array = []
        (1..2).each do
          (assets_array << create_config_item(:ci_type_id => @account.ci_types.services.id))
        end
        health_needs_attention = assets_array.first
        urgent_priority_ticket = create_ticket
        urgent_priority_ticket.update(:priority => TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])
        cmdb_request_params = { :item => health_needs_attention, :requestable => urgent_priority_ticket }
        health_needs_attention.cmdb_requests = [create_cmdb_request(cmdb_request_params)]
        health_needs_attention.save
        health_needs_attention.reload
        expect(health_needs_attention.health).to(eq(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention]))
        assets_array.reverse! if order_by.eql?("desc")
        expect(Search::V2::QueryHandler).to receive(:new).with(includes(:freshquery => ("(#{Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS.values.map do |val|
        "#{ServiceConstants::HEALTH_FIELD}: #{val}"
        end.join(" OR ")})"), :sort_by => (ServiceConstants::HEALTH_FIELD), :sort_direction => order_by))
        expect_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(Search::V2::PaginationWrapper.new(assets_array, :total_entries => 2, :page => 1, :per_page => 30)).once)
        get(:index, controller_params(:order_by => (ServiceConstants::HEALTH_FIELD), :order_type => order_by))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = service_index_pattern(assets_array, "total_items" => 2, "total_pages" => 1, "current_page" => 1)
        expect(actual_response).to(eq(expected_response)))
      ensure
        urgent_priority_ticket.destroy
      end
    end
  end

  it("index invalid order by input") do
    get(:index, controller_params(:order_by => "invalid", :order_type => "aa"))
    assert_response(400)
    match_json([bad_request_error_pattern('order_by', :not_included, list: (Asset::ServiceConstants.sortable_base_fields + Asset::ServiceConstants.associated_order_by).join(',')), bad_request_error_pattern('order_type', :not_included, list: ApiConstants::ORDER_TYPE.map { |ord_typ| ord_typ.to_s }.uniq.join(','))])
  end

  it("index invalid order by input with dot") do
    get(:index, controller_params(:order_by => "name.health_1"))
    assert_response(400)
    match_json([bad_request_error_pattern("order_by", :not_included, :list => (Asset::ServiceConstants.sortable_base_fields + Asset::ServiceConstants.associated_order_by).join(","))])
  end

  it("index with ids filter") do
    asset_type_id = @account.ci_types.services.id
    asset_ids = []
    assets_array = []
    2.times do
      asset = create_config_item(:ci_type_id => asset_type_id)
      (asset_ids << asset.display_id)
      (assets_array << asset)
    end
    get(:index, controller_params(:ids => asset_ids.join(",")))
    assert_response(200)
    meta_hash = { "total_items" => 2, "total_pages" => 1, "current_page" => 1 }
    match_json(service_index_pattern(assets_array, meta_hash))
  end

  it("index with ids filter with sub service types") do
    asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:business_service]).id
    asset_ids = []
    assets_array = []
    2.times do
      asset = create_config_item(:ci_type_id => asset_type_id)
      (asset_ids << asset.display_id)
      (assets_array << asset)
    end
    get(:index, controller_params(:ids => asset_ids.join(",")))
    assert_response(200)
    meta_hash = { "total_items" => 2, "total_pages" => 1, "current_page" => 1 }
    match_json(service_index_pattern(assets_array, meta_hash))
  end

  it("index with ids filter with non service assets") do
    asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
    asset_ids = []
    assets_array = []
    2.times do
      asset = create_config_item(:ci_type_id => asset_type_id)
      (asset_ids << asset.display_id)
      (assets_array << asset)
    end
    service_asset = create_config_item(:ci_type_id => @account.ci_types.services.id)
    get(:index, controller_params(:ids => (asset_ids << service_asset.display_id).join(",")))
    assert_response(200)
    meta_hash = { "total_items" => 1, "total_pages" => 1, "current_page" => 1 }
    match_json(service_index_pattern([service_asset], meta_hash))
  end

  it("index with empty ids filter") do
    asset_type_id = @account.ci_types.services.id
    assets_array = []
    2.times do
      asset = create_config_item(:ci_type_id => asset_type_id)
      (assets_array << asset)
    end
    get(:index, controller_params(:ids => nil))
    assert_response(200)
    meta_hash = { "total_items" => 2, "total_pages" => 1, "current_page" => 1 }
    match_json(service_index_pattern(assets_array, meta_hash))
  end

  it("index with non integer ids filter") do
    get(:index, controller_params(:ids => "invalid1, invalid2, invalid3"))
    assert_response(200)
    meta_hash = { "total_items" => 0, "total_pages" => 1, "current_page" => 1 }
    match_json(service_index_pattern([], meta_hash))
  end

  it("index with array of ids filter") do
    asset_type_id = @account.ci_types.services.id
    asset_ids = []
    assets_array = []
    2.times do
      asset = create_config_item(:ci_type_id => asset_type_id)
      (asset_ids << asset.display_id)
      (assets_array << asset)
    end
    get(:index, controller_params(:ids => asset_ids))
    assert_response(200)
    meta_hash = { "total_items" => 2, "total_pages" => 1, "current_page" => 1 }
    match_json(service_index_pattern(assets_array, meta_hash))
  end

  it("index with large integers") do
    get(:index, controller_params(:ids => ([(Cmdb::CmdbConstants::MAX_BIGINT_VAL + 1)])))
    assert_response(200)
    meta_hash = { "total_items" => 0, "total_pages" => 1, "current_page" => 1 }
    match_json(service_index_pattern([], meta_hash))
  end

  it("index should not list services from archived workspace") do
    begin
      asset_type_id = @account.ci_types.services.id
      deleted_workspace = create_workspace(:state => Workspace::WORKSPACE_STATE[:archived], :primary => false)

      primary_workspace_asset, _deleted_workspace_asset = create_config_item(:ci_type_id => asset_type_id, :workspace_id => Workspace.primary_workspace.display_id), create_config_item(:workspace_id => deleted_workspace.display_id)
      get(:index, controller_params(workspace_id: deleted_workspace.display_id))
      assert_response(403)
    ensure

    end
  end

  it("index should list services from different workspaces") do
    begin
      (asset_type_id = @account.ci_types.services.id
      workspaces = []

      2.times do
        (workspaces << create_workspace(:state => Workspace::WORKSPACE_STATE[:active], :primary => false))
      end
      ci_role = create_role(:privilege_list => (["view_ci", "manage_ci", "delete_ci"]))
      ws_info = { :workspace_info => ([{ :workspace_id => Workspace.primary_workspace.display_id, :roles => ([{ :role_id => ci_role.id, :scope => 0 }]) }]) }
      ws_info[:workspace_info].concat(workspaces.each_with_object([]) do |item, obj|
        (obj << { :workspace_id => item.display_id, :roles => ([{ :role_id => ci_role.id, :scope => 0 }]) })
      end)
      test_agent = add_test_esm_agent(@account, ws_info)
      login_as(test_agent)
       @request.headers['Authorization'] = "Token #{auth_header}"
       @request.headers['run-as-user'] = test_agent.email
      assets = []
      (assets << create_config_item(:ci_type_id => asset_type_id, :workspace_id => Workspace.primary_workspace.display_id))
      (assets << create_config_item(:ci_type_id => asset_type_id, :workspace_id => workspaces.first.display_id))
      (assets << create_config_item(:ci_type_id => asset_type_id, :workspace_id => workspaces.last.display_id))
      get(:index, controller_params)
      assert_response(200)
      meta_hash = { "total_items" => 3, "total_pages" => 1, "current_page" => 1 }
      match_json(service_index_pattern(assets, meta_hash)))
    ensure

    end
  end

  it("index for filter with workspace id without workspace privilege") do
    begin
      service_id = @account.ci_types.services.id
      workspace = create_workspace(:state => Workspace::WORKSPACE_STATE[:active], :primary => false)
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: Faker::Lorem.word, privilege_list: %w[view_ci manage_ci delete_ci])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      assets_array = []
      5.times do
        (assets_array << create_config_item(:ci_type_id => service_id, :workspace_id => workspace.display_id))
      end
      search_service_filter_stub(assets_array, service_id, "workspace_id: #{Workspace.primary_workspace.display_id} AND ( deleted:false AND disabled:false )", 5, 1)
      meta_hash = { "total_items" => 5, "total_pages" => 1, "current_page" => 1 }
      get(:index, controller_params(workspace_id: workspace.display_id))
      assert_response(403)
    ensure
    end
  end
end
