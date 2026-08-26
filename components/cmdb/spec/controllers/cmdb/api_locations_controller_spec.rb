require_relative '../../spec_helper'

RSpec.describe Cmdb::ApiLocationsController, type: :controller, v2_controller: true do
  routes { Cmdb::Engine.routes }
  include(Cmdb::ApiLocationsTestHelper)
  include(JsonPattern)
  include Cmdb::CmdbTestHelper
  include ControllerTestHelper

  before do
    setup
  end
  before_all do
    Account.fetch_by_id(@account.id).make_current
    Account.current.cmdb_locations.delete_all
    @loc_array = []
    parent_location_id = nil
    5.times do |i|
      location = create_location(:parent_id => parent_location_id, :depth => i)
      (@loc_array << location)
      parent_location_id = location.id
    end
  end
  it("index") do
    get(:index, controller_params)
    assert_response(200)
  end
  it("index for listing locations") do
    loc_array = Account.current.cmdb_locations.all
    get(:index, controller_params)
    assert_response(200)
    match_json(location_index_pattern(loc_array))
  end
  it("index with query") do
    location = create_location
    get(:index, controller_params(:query => ("name:'#{location.name}'")))
    assert_response(200)
    match_json(location_index_pattern([location]))
    location.destroy
  end

  it('index with query with special characters') do
    location = create_location(name: "#{Faker::Lorem.word} &>1 <h1>hi</h1>")
    get(:index, controller_params(query: ("name:'#{location.name}'")))
    assert_response(200)
    match_json(location_index_pattern([location]))
    location.destroy
  end

  it("index with query as nil") do
    get(:index, controller_params(:query => nil))
    assert_response(200)
    match_json(location_index_pattern(@account.cmdb_locations.to_a))
  end
  it("index for query without single quotes") do
    get(:index, controller_params(:query => "name:\u0BAF\u0BBE\u0BA4\u0BC1\u0BAE\u0BCD \u0B8A\u0BB0\u0BC7"))
    assert_response(400)
    match_json([bad_request_error_pattern(:query, :invalid_query_format, :code => :invalid_value)])
  end
  it("index for query with invalid encoding") do
    get(:index, controller_params(:query => "\"name\": \"random\""))
    assert_response(400)
    match_json([bad_request_error_pattern(:query, :invalid_query_format, :code => :invalid_value)])
  end
  it("index for query with exceeding length") do
    term = ("random" * 45)
    get(:index, controller_params(:query => ("name:'#{term}'")))
    assert_response(400)
    match_json([bad_request_error_pattern("query", :too_long_too_short, :current_count => term.size, :element_type => "characters", :max_count => (ApiConstants::MAX_LENGTH_STRING), :min_count => 1)])
  end

  it 'should return specific locations when ids are passed in query param' do
    test_loc1 = create_location
    test_loc2 = create_location
    get(:index, controller_params(ids: [test_loc1.id, test_loc2.id].join(',')))
    assert_response(200)
    match_json(location_index_pattern(Account.current.cmdb_locations.where(id: [test_loc1.id, test_loc2.id])))
  end

  it 'should return empty array when invalid ids values are passed' do
    get(:index, controller_params(ids: ','))
    assert_response(200)
    match_json(location_index_pattern([]))
  end

  it("index with link header") do
    per_page = (Account.current.cmdb_locations.count - 1)
    get(:index, controller_params(:per_page => per_page))
    assert_response(200)
    expect((JSON.parse(response.body)["locations"].count == per_page)).to(be_truthy)
    expect(response.headers["Link"]).to(eq("<http://#{@request.host}/api/v2/locations?per_page=#{per_page}&page=2>; rel=\"next\""))
    get(:index, controller_params(:per_page => per_page, :page => 2))
    assert_response(200)
    expect((JSON.parse(response.body)["locations"].count == 1)).to(be_truthy)
    expect(response.headers["Link"]).to(be_nil)
  end
  it("index for after creation of custom locations") do
    5.times { |t| create_location }
    get(:index, controller_params)
    assert_response(200)
    match_json(location_index_pattern(Account.current.cmdb_locations.all))
  end

  it 'should return bad request error when search param is sent in public api' do
    stub_public_api
    get :index, controller_params(q: 'amer')
    assert_response(400)
    match_json([bad_request_error_pattern(:q, :invalid_field, code: :invalid_value)])
  end

  it 'should return bad request error when location_dropdown query_param is sent in public api' do
    stub_public_api
    get :index, controller_params(location_dropdown: true)
    assert_response(400)
    match_json([bad_request_error_pattern(:location_dropdown, :invalid_field, code: :invalid_value)])
  end

  it 'should return bad request error when search param is less than 1 character' do
    stub_private_api
    get :index, controller_params(q: '')
    assert_response(400)
    match_json([bad_request_error_pattern(:q, :too_long_too_short, { max_count: 255, min_count: 1, current_count: 0, element_type: :characters, code: :invalid_value })])
  end

  it 'should return bad request error when search param is more than 255 character' do
    stub_private_api
    get :index, controller_params(q: 'a' * 256)
    assert_response(400)
    match_json([bad_request_error_pattern(:q, :too_long_too_short, { max_count: 255, min_count: 1, current_count: 256, element_type: :characters, code: :invalid_value })])
  end

  it 'should search with given value and return matched results' do
    stub_private_api
    test_locations = []
    %w(zqloc_durban zqloc_dubai zqloc_test-dublin zqloc_brazil_test).each do |location_name|
      test_locations << create_location(name: location_name)
    end
    # LIKE '%zqloc_du%' matches only names containing that substring: durban and dubai (not test-dublin)
    expected = test_locations[0..1].sort_by(&:name)
    get :index, controller_params(q: 'zqloc_du')
    assert_response(200)
    match_json(location_index_pattern(expected, true))
  ensure
    test_locations.each { |location| location.destroy }
  end

  it("meta location with invalid id") do
    get(:meta, controller_params(:id => 9999999, :version => "_"))
    assert_response(404)
  end
  it("meta location") do
    location = create_location
    get(:meta, controller_params(:id => location.id, :version => "_"))
    assert_response(200)
    match_json(location_meta_pattern(location))
  end
  it("show location") do
    location = create_location
    get(:show, construct_params(:id => location.id))
    assert_response(200)
    match_json(location_pattern(location))
  end
  it("handle show request for missing location") do
    get(:show, construct_params(:id => 2000))
    assert_response(404)
    expect(response.body).to(eq(""))
  end
  it("handle show request for invalid location id") do
    get(:show, construct_params(:id => Faker::Lorem.words(number: 2).join))
    assert_response(404)
    expect(response.body).to(eq(""))
  end
  it('address update triggers central publish check') do
    User.first.make_current
    location = create_location({ created_by: User.first.id })
    location.save!
    params = { address: Address.create({ line1: Faker::Lorem.words(number: 2).join, line2: Faker::Lorem.words(number: 2).join }) }
    # changing the current user
    User.last.make_current
    location.update(params)
    expect(location.send(:push_to_central_v2?)).to(eq(true))
    User.reset_current
  end
  it("create with empty strings for nullification") do
    location_name = "#{Faker::Lorem.words(number: 3).join}"
    post(:create, construct_params(name: location_name, email: '', phone: '', address: ({})))
    assert_response(201)
    created_location = Account.current.cmdb_locations.find_by(:name => location_name)
    created_location.destroy
  end
  it("create with valid params") do
    location_name = "#{Faker::Lorem.words(number: 1).join}"
    post(:create, construct_params(:name => location_name, :address => ({ :line1 => ("#{Faker::Lorem.words(number: 1).join}") })))
    assert_response(201)
    location = Account.current.cmdb_locations.find_by(:name => location_name)
    expect(location).to_not(be_nil)
    match_json(location_pattern(location))
  end
  it("create with invalid params") do
    post(:create, construct_params(:invalid_param => "invalid"))
    assert_response(400)
    match_json([bad_request_error_pattern("invalid_param", :invalid_field)])
  end
  it("create with no mandatory field") do
    post(:create, construct_params({}))
    assert_response(400)
    match_json([bad_request_error_pattern("name", :missing_field)])
  end
  it("create with empty name field") do
    post(:create, construct_params(:name => ""))
    assert_response(400)
    match_json([bad_request_error_pattern("name", :blank, :code => :invalid_value)])
  end
  it("create with duplicate name") do
    location_name = "#{Faker::Lorem.words(number: 1).join}"
    post(:create, construct_params(name: location_name, address: ({ line1: ("#{Faker::Lorem.words(number: 1)}") })))
    post(:create, construct_params(name: location_name))
    assert_response(409)
    match_json([bad_request_error_pattern("name", nil, :prepend_msg => "Name has already been taken in this location tree.", :code => :invalid_value)])
  end
  it("create with name more than 255 chars") do
    post(:create, construct_params(:name => ("a" * 260)))
    assert_response(400)
    match_json([bad_request_error_pattern("name", :too_long_too_short, :current_count => 260, :element_type => "characters", :max_count => 255, :min_count => 1)])
  end
  it("create with contact name as negative integer") do
    post(:create, construct_params(:name => ("#{Faker::Lorem.words(number: 1).join}"), :contact_name => -100))
    assert_response(400)
    match_json([bad_request_error_pattern("contact_name", :"The value provided is of type Integer.It should be of type String", :code => :datatype_mismatch)])
  end
  it("create with more than 511 chars in contact name") do
    post(:create, construct_params(:name => ("#{Faker::Lorem.words(number: 1).join}"), :contact_name => ("a" * 512)))
    assert_response(400)
    match_json([bad_request_error_pattern("contact_name", :too_long_too_short, :current_count => 512, :element_type => "characters", :max_count => 511, :min_count => 1)])
  end
  it("create with invalid email string") do
    post(:create, construct_params(:name => ("#{Faker::Lorem.words(number: 1).join}"), :email => ("#{Faker::Lorem.words(number: 1).join}")))
    assert_response(400)
    match_json([bad_request_error_pattern("email", :"It should be in the 'valid email address' format", :code => :datatype_mismatch)])
  end
  it("create with negative integer in phone") do
    post(:create, construct_params(:name => ("#{Faker::Lorem.words(number: 1).join}"), :phone => -100))
    assert_response(400)
    match_json([bad_request_error_pattern("phone", :"The value provided is of type Integer.It should be of type String", :code => :datatype_mismatch)])
  end
  it("create with valid parent id") do
    parent_location = create_location(name: 'valid parent id')
    user = User.first
    location_name = "#{Faker::Lorem.words(number: 1).join}"
    contact_name = "#{Faker::Lorem.words(number: 1).join}"
    post(:create, construct_params(:name => location_name, :parent_location_id => parent_location.id, :primary_contact_id => nil, :contact_name => contact_name, :email => ("#{contact_name}@mail.com"), :phone => "+91 99999 99999"))
    new_location = Account.current.cmdb_locations.find_by(:name => location_name)
    expect(new_location).to_not(be_nil)
    expect(new_location.parent_id).to(eq(parent_location.id))
    match_json(location_pattern(new_location))
  end
  it("create with invalid datatype for parent id") do
    post(:create, construct_params(:name => ("#{Faker::Lorem.words(number: 1).join}"), :parent_location_id => "invalid_type"))
    assert_response(400)
    match_json([bad_request_error_pattern("parent_location_id", :datatype_mismatch, :expected_data_type => "Positive Integer", :prepend_msg => :input_received, :given_data_type => (String))])
  end
  it("create with non existing parent id") do
    rand_id = Time.now.to_i
    post(:create, construct_params(:name => ("#{Faker::Lorem.words(number: 1).join}"), :parent_location_id => rand_id))
    assert_response(400)
    match_json([bad_request_error_pattern("parent_location_id", "#{rand_id}", :code => :invalid_value, :prepend_msg => "There is no location which corresponds to this ID: ")])
  end
  it("name update for location") do
    location = create_location
    params = { :id => location.id, :name => Faker::Lorem.words(number: 2).join }
    put(:update, construct_params(params))
    updated_location = Account.current.cmdb_locations.find_by(:id => location.id)
    (updated_location.name == params[:name])
    match_json(location_pattern(updated_location))
    assert_response(200)
  end

  it('name update for location associated with config_item') do
    location = create_location
    config_item = create_config_item(ci_type_id: @account.ci_types.cloud.id, location_id: location.id)
    location_name = Faker::Lorem.words(number: 2).join
    params = { id: location.id, name: location_name }
    put(:update, construct_params(params))
    expect(config_item.reload.location.name).to eql(location_name)
  end

  it("parent id update for location") do
    parent_location = create_location
    location = create_location
    params = { :id => location.id, :parent_location_id => parent_location.id }
    put(:update, construct_params(params))
    updated_location = Account.current.cmdb_locations.find_by(:id => location.id)
    match_json(location_pattern(updated_location))
    assert_response(200)
  end
  it("address update for location") do
    location = create_location
    params = { :id => location.id, :address => ({ :line1 => Faker::Lorem.words(number: 2).join, :line2 => Faker::Lorem.words(number: 2).join }) }
    put(:update, construct_params(params))
    updated_location = Account.current.cmdb_locations.find_by(:id => location.id)
    match_json(location_pattern(updated_location))
    assert_response(200)
  end
  it("update for invalid location") do
    params = { :id => -1, :name => Faker::Lorem.words(number: 2).join }
    put(:update, construct_params(params))
    assert_response(404)
  end
  it("update location with invalid request") do
    location = create_location
    params = { :id => location.id, :state => Faker::Lorem.words(number: 2).join }
    put(:update, construct_params(params))
    assert_response(400)
  end
  it("invalid name update for location") do
    location = create_location
    params = { :id => location.id, :name => nil }
    put(:update, construct_params(params))
    assert_response(400)
  end
  it("update name with empty string for location") do
    location = create_location
    params = { :id => location.id, :name => nil }
    put(:update, construct_params(params))
    assert_response(400)
  end
  it("update with empty strings for nullification") do
    location = create_location
    params = { :id => location.id, :contact_name => "" }
    put(:update, construct_params(params))
    assert_response(200)
    location.reload
    expect(location.contact_name).to(be_nil)
    location.destroy
  end
  it("update name with integer for location") do
    location = create_location
    params = { :id => location.id, :name => -1 }
    put(:update, construct_params(params))
    assert_response(400)
  end
  it("update with contact name as negative integer") do
    location = create_location
    put(:update, construct_params(:id => location.id, :contact_name => -100))
    assert_response(400)
    match_json([bad_request_error_pattern("contact_name", :"The value provided is of type Integer.It should be of type String", :code => :datatype_mismatch)])
  end
  it("update with more than 511 chars in contact name") do
    location = create_location
    post(:update, construct_params(:id => location.id, :contact_name => ("a" * 512)))
    assert_response(400)
    match_json([bad_request_error_pattern("contact_name", :too_long_too_short, :current_count => 512, :element_type => "characters", :max_count => 511, :min_count => 1)])
  end
  it("update with invalid email string") do
    location = create_location
    post(:update, construct_params(:id => location.id, :email => ("#{Faker::Lorem.words(number: 1).join}")))
    assert_response(400)
    match_json([bad_request_error_pattern("email", :"It should be in the 'valid email address' format", :code => :datatype_mismatch)])
  end
  it("create with negative integer in phone") do
    location = create_location
    post(:update, construct_params(:id => location.id, :phone => -100))
    assert_response(400)
    match_json([bad_request_error_pattern("phone", :"The value provided is of type Integer.It should be of type String", :code => :datatype_mismatch)])
  end
  it("contact name update for location") do
    contact_name = "#{Faker::Lorem.words(number: 1).join}"
    location = create_location
    put(:update, construct_params(:id => location.id, :contact_name => contact_name))
    updated_location = Account.current.cmdb_locations.find_by(:id => location.id)
    match_json(location_pattern(updated_location))
    assert_response(200)
  end
  it("email update for location") do
    email = Faker::Internet.email
    location = create_location
    put(:update, construct_params(:id => location.id, :email => email))
    updated_location = Account.current.cmdb_locations.find_by(:id => location.id)
    match_json(location_pattern(updated_location))
    assert_response(200)
  end
  it("contact phone update for location") do
    phone = "+91 99999 99999"
    location = create_location
    put(:update, construct_params(:id => location.id, :phone => phone))
    updated_location = Account.current.cmdb_locations.find_by(:id => location.id)
    match_json(location_pattern(updated_location))
    assert_response(200)
  end
  it("destroy") do
    location = create_location
    delete(:destroy, construct_params(:id => location.id))
    assert_response(204)
    expect(Account.current.cmdb_locations.find_by(:id => location.id).nil?).to(eq(true))
  end
  it('destroy when msp mode is on') do
    allow_any_instance_of(Account).to receive(:msp?).and_return(true)
    location = create_location
    delete(:destroy, construct_params(id: location.id))
    assert_response(204)
    expect(Account.current.cmdb_locations.find_by(id: location.id).nil?).to(eq(true))
  end
  it('destroy when msp mode and flag is on') do
    allow_any_instance_of(Account).to receive(:msp?).and_return(true)
    location = create_location
    delete(:destroy, construct_params(id: location.id))
    assert_response(204)
    expect(Account.current.cmdb_locations.find_by(id: location.id).nil?).to(eq(true))
  end
  it('destroy when msp mode and flag is on and location_id is not primary') do
    strategy = ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id: @account.workspaces.primary_workspace.display_id, meta_data: { location_id: nil }, strategy_type: 2)
    allow_any_instance_of(Workspace).to receive(:workspace_strategy).and_return(strategy)
    allow_any_instance_of(Account).to receive(:msp?).and_return(true)
    location = create_location({ workspace_id: @account.workspaces.primary_workspace.display_id })
    delete(:destroy, construct_params(id: location.id))
    assert_response(204)
    expect(Account.current.cmdb_locations.find_by(id: location.id).nil?).to(eq(true))
  end

  it 'destroy when msp mode and flag is on and location_id is primary, invalid workspace_id', account_mode: :msp do
    strategy = ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id: 9999, meta_data: { location_id: nil }, strategy_type: 2)
    allow_any_instance_of(Workspace).to receive(:workspace_strategy).and_return(strategy)
    allow_any_instance_of(Account).to receive(:msp?).and_return(true)
    location = create_location({ workspace_id: 9999 })
    delete(:destroy, construct_params(id: location.id))
    assert_response(204)
    expect(Account.current.cmdb_locations.find_by(id: location.id).nil?).to(eq(true))
  end

  it('destroy when msp mode and flag is on and location_id is primary') do
    location = create_location({ workspace_id: @account.workspaces.primary_workspace.display_id })
    strategy = ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id: @account.workspaces.primary_workspace.display_id, strategy_type: 2)
    allow_any_instance_of(Workspace).to receive(:workspace_strategy).and_return(strategy)
    allow_any_instance_of(ClientWorkspaceStrategy).to receive(:meta_data).and_return({ 'location_id' => location.id })
    allow_any_instance_of(Account).to receive(:msp?).and_return(true)
    delete(:destroy, construct_params(id: location.id))
    assert_response(400)
    parsed_response = JSON.parse(response.body)
    parsed_response['errors'][0]['message'].include?('Unable to delete location')
  end
  it("destroy with invalid id") do
    delete(:destroy, construct_params(:id => 2000))
    assert_response(404)
  end
  it("destroy for location associated with ci") do
    location = create_location
    config_item = create_config_item(:ci_type_id => @account.ci_types.cloud.id, :location_id => location.id)
    delete(:destroy, construct_params(:id => location.id))
    assert_response(400)
    config_item.destroy
    delete(:destroy, construct_params(:id => location.id))
    assert_response(204)
    expect(Account.current.cmdb_locations.find_by(:id => location.id).nil?).to(eq(true))
  end
  it("search with missing search term") do
    controller.instance_variable_set(:@private_api, true)
    get(:search_autocomplete, controller_params)
    assert_response(400)
    match_json([bad_request_error_pattern("q", :missing_field)])
  end
  it("search with invalid params") do
    controller.instance_variable_set(:@private_api, true)
    get(:search_autocomplete, controller_params(invalid_param: 'invalid'))
    assert_response(400)
    match_json([bad_request_error_pattern("invalid_param", :invalid_field)])
  end
  it("search with empty search term") do
    controller.instance_variable_set(:@private_api, true)
    get(:search_autocomplete, controller_params(q: ''))
    assert_response(400)
    match_json([bad_request_error_pattern("q", "", :code => :invalid_value, :prepend_msg => "It should not be blank as this is a mandatory field")])
  end
  it("search with search term exceeding char limit") do
    controller.instance_variable_set(:@private_api, true)
    get(:search_autocomplete, controller_params(q: ('a' * 256)))
    assert_response(400)
    match_json([bad_request_error_pattern("q", :too_long_too_short, :element_type => "characters", :current_count => 256, :min_count => 1, :max_count => (ApiConstants::MAX_LENGTH_STRING))])
  end
  it("search with invalid pagination params") do
    controller.instance_variable_set(:@private_api, true)
    get(:search_autocomplete, controller_params(q: 'apple', per_page: 'invalid', page: 'invalid'))
    match_json([bad_request_error_pattern("page", :datatype_mismatch, :expected_data_type => "Positive Integer", :code => :invalid_value), bad_request_error_pattern("per_page", :per_page_invalid, :max_value => 100, :code => :invalid_value)])
    assert_response(400)
  end
  it("search for pagination") do
    controller.instance_variable_set(:@private_api, true)
    locations_arr = []
    locations_arr << create_location
    search_term = locations_arr[0].name
    locations_arr << create_location({name: search_term + "_#{Time.now.to_i}"})
    per_page = 1
    get(:search_autocomplete, controller_params(q: search_term, per_page: per_page))
    expect((JSON.parse(response.body)["locations"].count == per_page)).to(be_truthy)
    expect(response.headers['Link']).to(eq("<http://#{@request.host}/api/v2/locations/search?per_page=#{per_page}&q=#{search_term}&page=2>; rel=\"next\""))
    get(:search_autocomplete, controller_params(q: search_term, per_page: per_page, page: 2))
    assert_response(200)
    expect((JSON.parse(response.body)["locations"].count == 1)).to(be_truthy)
    expect(response.headers["Link"]).to(be_nil)
    match_json(location_search_pattern(locations_arr[1]))
  end
  it("locations hierarchy api pom") do
    setup_locations_api_pom
    get(:hierarchy_list, controller_params(request_params))
    assert_response(200)
    json_data = JSON.parse(@response.body)
    json_data["locations"].each do |location|
      case location["name"]
      when "Continent" then
        check_level0(location)
      when "Country" then
        check_level1(location)
      when "State" then
        check_level2(location)
      when "District" then
        check_level3(location)
      when "Tehasil" then
        check_level4(location)
      end
    end
    teardown_locations_api_pom
  end
  it("locations hierarchy api search with substring") do
    controller.instance_variable_set(:@private_api, true)
    location = create_location
    time = Time.now.to_i
    location.update(:name => ("test_#{time}_location"))
    get(:hierarchy_list, controller_params(:q => time.to_s))
    expect(JSON.parse(response.body)["locations"].count.eql?(1)).to(eq(true))
  end

  it 'locations hierarchy list when enhanced flag enabled' do
    controller.instance_variable_set(:@private_api, true)
    locations_arr = []
    5001.times { (locations_arr << create_location) }
    @account.enable_enhanced_location_api_limit!
    get(:hierarchy_list, controller_params)
    assert_response(200)
    expect(JSON.parse(response.body)['locations'].count.eql?(5000)).to(eq(true))
  ensure
    @account.clear_enhanced_location_api_limit!
    locations_arr.each do |location|
      location&.delete
    end
  end
  it('show location of a workspace id') do
    location = create_location({workspace_id: @account.workspaces.primary_workspace.display_id})
    get(:show, construct_params(id: location.id, workspace_id: location.workspace_id))
    assert_response(200)
    match_json(location_pattern(location))
  end

  it('create location with workspace primary workspace_id should autosave as global workspace for ESM') do
    controller.instance_variable_set(:@private_api, true)
    location = create_location({workspace_id: @account.workspaces.primary_workspace.display_id})
    saved_location = Account.current.cmdb_locations.find_by(id: location.id)
    assert_equal(saved_location.workspace_id, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    assert_response(200)
  end

  it('create location with invalid workspace id') do
    begin
      controller.instance_variable_set(:@private_api, true)
      create_location({workspace_id: 999999})
    rescue => e
      assert_equal(e.message, 'Validation failed: Client Invalid Workspace')
    ensure
    end
  end

  it('update location with workspace id') do
    controller.instance_variable_set(:@private_api, true)
    location = create_location({workspace_id: @account.workspaces.primary_workspace.display_id})
    params = { id: location.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
    put(:update, construct_params(params))
    location.reload
    updated_location = Account.current.cmdb_locations.find_by(id: location.id)
    assert_equal(updated_location.workspace_id, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
  end

  it 'update location with workspace id msp', account_mode: :msp do
    controller.instance_variable_set(:@private_api, true)
    location = create_location({workspace_id: @account.workspaces.primary_workspace.display_id})
    params = { id: location.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
    put(:update, construct_params(params))
    location.reload
    updated_location = Account.current.cmdb_locations.find_by(id: location.id)
    assert_equal(updated_location.workspace_id, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
  end

  it('update location with invalid workspace id') do
    begin
      controller.instance_variable_set(:@private_api, true)
      location = create_location({workspace_id: @account.workspaces.primary_workspace.display_id})
      params = { id: location.id, workspace_id: 999999 }
      put(:update, construct_params(params))
    rescue => e
      assert_equal(e.message, 'Validation failed: Invalid Workspace')
    ensure
    end
  end

  it('update location with invalid workspace id when flag is off') do
    controller.instance_variable_set(:@private_api, true)
    begin
      location = create_location({workspace_id: @account.workspaces.primary_workspace.display_id})
      params = { id: location.id, workspace_id: 999999 }
      put(:update, construct_params(params))
    rescue => e
      assert_equal(e.message, 'Validation failed: Invalid Workspace')
    end
  end

  context 'ESM enabled cases for widget preview' do
    before_all do
      @account.reload
    end

    it 'should test positive' do
      stub_private_api
      location = create_location
      get :hierarchy_list, controller_params(q: location.name)
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)
      parsed_response['locations'][0]['name'] == location.name
    ensure
      stub_public_api
      location.destroy
    end

  end

  context 'Enabling msp should have no effect on functionality' do
    let(:search_service_response) { instance_double(SearchService::Response) }
    let(:search_service_request) { instance_double(SearchService::Request, response: search_service_response) }
    it('index') do
      get(:index, controller_params)
      assert_response(200)
    end

    it('index with flag on and private') do
      stub_private_api
      get(:index, controller_params)
      assert_response(200)
    end

    it('index with flag on and private with msp flag on') do
      stub_private_api
      allow_any_instance_of(Account).to receive(:msp?).and_return(true)
      allow_any_instance_of(Account).to receive(:mode).and_return('msp')
      get(:index, controller_params)
      assert_response(200)
    end

    it('create location with workspace id with flags and search api call') do
      stub_private_api
      allow_any_instance_of(Account).to receive(:msp?).and_return(true)
      allow_any_instance_of(Account).to receive(:mode).and_return('msp')
      allow(SearchService::Request).to receive(:new).and_return(search_service_request)
      Sidekiq::Testing.inline! do
        location = create_location({workspace_id: @account.workspaces.primary_workspace.display_id})
        saved_location = Account.current.cmdb_locations.find_by(id: location.id)
        assert_equal(saved_location.workspace_id, @account.workspaces.primary_workspace.display_id)
      end
      assert_response(200)
    end
  end

  describe 'locations search' do
    let(:page) { 1 }
    let(:per_page) { 30 }
    let(:search_params) { { q: 'Hyd', workspace_id: 2, order_by: 'name', order_type: 'asc', page: page, per_page: per_page} }  # Add necessary params
    loc1 = FactoryBot.build(:cmdb_location, workspace_id: 2, id: 1, name: 'Hyderabad', created_at: Time.now.iso8601, updated_at: Time.now.iso8601)
    let(:location_results) { [loc1].paginate(page: 1, per_page: 30) }
    let(:scope) { double('Cmdb::Location') }

    context 'when search is successful' do

      it 'returns locations from search, with q', account_mode: :msp do
        stub_private_api
        allow_any_instance_of(Workspace).to receive(:current).and_return(Workspace.primary_workspace)
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(location_results)
        get(:es_search, params: controller_params(search_params)[:params])
        expect(response).to be_successful
        match_json(location_index_pattern(location_results, true, true, true))
      end
    end

    context 'when search raises an exception' do
      it 'falls back to database' do
        stub_private_api
        allow_any_instance_of(Search::V2::AbstractController).to receive(:search).and_raise(StandardError, 'Elasticsearch error')
        get(:es_search, params: controller_params(search_params)[:params])
        assert_response(200)
      end
    end
  end

  describe 'privilege check' do
    context 'when user has view_locations privilege' do
      before(:each) do
        stub_private_api
        role = create_role({privilege_list: [:view_locations]})
        ws_info = {
          workspace_info: [
            { workspace_id: Account.current.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:admin]  }] }
          ]
        }
        user = add_test_agent(@account, ws_info)
        login_as(user)
      end

      it 'should list all locations' do
        get(:index, controller_params)
        expect(response).to have_http_status(:ok)
      end

      it 'should not create location' do
        location_name = "#{Faker::Lorem.words(number: 1).join}"
        post(:create, construct_params(name: location_name, address: ({ line1: ("#{Faker::Lorem.words(number: 1)}") })))
        expect(response).to have_http_status(:forbidden)
        match_json(request_error_pattern(:access_denied))
      end

      it 'should not update location' do
        params = { id: create_location.id, name: Faker::Lorem.words(number: 2).join }
        put(:update, construct_params(params))
        expect(response).to have_http_status(:forbidden)
        match_json(request_error_pattern(:access_denied))
      end

      it 'should not destroy location' do
        delete(:destroy, construct_params(id: create_location.id))
        match_json(request_error_pattern(:access_denied))
      end
    end

    context 'when user has manage_locations privilege' do
      before(:each) do
        stub_private_api
        role = create_role({privilege_list: [:manage_locations]})
        ws_info = {
          workspace_info: [
            { workspace_id: Account.current.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:admin]  }] }
          ]
        }
        user = add_test_agent(@account, ws_info)
        login_as(user)
      end

      it 'should list all locations' do
        get(:index, controller_params)
        expect(response).to have_http_status(:ok)
      end

      it 'should create location' do
        location_name = "#{Faker::Lorem.words(number: 1).join}"
        post(:create, construct_params(name: location_name, address: { line1: "#{Faker::Lorem.words(number: 1)}" }))
        expect(response).to have_http_status(:created)
        expect(parsed_response['location']['name']).to eq(location_name)
      end

      it 'should update location' do
        location = create_location
        location_name = Faker::Lorem.words(number: 2).join
        put(:update, construct_params({ id: location.id, name: location_name }))
        expect(response).to have_http_status(:ok)
        expect(parsed_response['location']['name']).to eq(location_name)
      end

      it 'should destroy location' do
        delete(:destroy, construct_params(id: create_location.id))
        expect(response).to have_http_status(:no_content)
      end
    end

    context 'when the account mode is msp', account_mode: :msp do
      context 'user has view_locations privilege' do
        before(:each) do
          stub_private_api
          role = create_role({privilege_list: [:view_locations]})
          user = add_test_agent(@account, { role: role.id })
          login_as(user)
          allow_any_instance_of(Workspace).to receive(:current).and_return(Workspace.primary_workspace)
          allow_any_instance_of(User).to receive(:user_workspaces).and_return([Workspace.primary_workspace])
        end

        it 'should list all locations' do
          get(:index, controller_params)
          expect(response).to have_http_status(:ok)
        end

        it 'should not create location' do
          location_name = "#{Faker::Lorem.words(number: 1).join}"
          post(:create, construct_params(name: location_name, address: ({ line1: ("#{Faker::Lorem.words(number: 1)}") })))
          expect(response).to have_http_status(:forbidden)
          match_json(request_error_pattern(:access_denied))
        end

        it 'should not update location' do
          params = { id: create_location.id, name: Faker::Lorem.words(number: 2).join }
          put(:update, construct_params(params))
          expect(response).to have_http_status(:forbidden)
          match_json(request_error_pattern(:access_denied))
        end

        it 'should not destroy location' do
          delete(:destroy, construct_params(id: create_location.id))
          match_json(request_error_pattern(:access_denied))
        end
      end
    end

    context 'when user has insufficient privilege' do
      before(:each) do
        stub_private_api
        role = create_role({privilege_list: [:manage_tickets]})
        ws_info = {
          workspace_info: [
            { workspace_id: Account.current.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:data]  }] }
          ]
        }
        user = add_test_agent(@account, ws_info)
        login_as(user)
      end

      context 'when location_dropdown query param is present' do
        it 'should skip privilege check without search' do
          get :index, controller_params(location_dropdown: true)
          expect(response).to have_http_status(:ok)
          expected_locations = @account.cmdb_locations.limit(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]).order(Cmdb::LocationConstants::DEFAULT_ORDER_BY => Cmdb::LocationConstants::DEFAULT_ORDER_TYPE)
          match_json(location_index_pattern(expected_locations, true))
        end

        # it 'should skip privilege check with search' do
        #   test_locations = []
        #   %w(durban dubai test-dublin brazil_test).each do |location_name|
        #     test_locations << create_location(name: location_name)
        #   end
        #   get :index, controller_params(location_dropdown: true, q: 'du')
        #   expect(response).to have_http_status(:ok)
        #   match_json(location_index_pattern(test_locations[0..2]))
        # end
      end

      context 'when location_dropdown query param is not present' do
        it 'should check privilege without search' do
          get :index, controller_params
          expect(response).to have_http_status(:forbidden)
          match_json(request_error_pattern(:access_denied))
        end

        it 'should check privilege with search' do
          get :index, controller_params(q: 'du')
          expect(response).to have_http_status(:forbidden)
          match_json(request_error_pattern(:access_denied))
        end
      end

      it 'should not create location' do
        location_name = "#{Faker::Lorem.words(number: 1).join}"
        post(:create, construct_params(name: location_name, address: ({ line1: ("#{Faker::Lorem.words(number: 1)}") })))
        expect(response).to have_http_status(:forbidden)
        match_json(request_error_pattern(:access_denied))
      end

      it 'should not update location' do
        params = { id: create_location.id, name: Faker::Lorem.words(number: 2).join }
        put(:update, construct_params(params))
        expect(response).to have_http_status(:forbidden)
        match_json(request_error_pattern(:access_denied))
      end

      it 'should not destroy location' do
        delete(:destroy, construct_params(id: create_location.id))
        match_json(request_error_pattern(:access_denied))
      end
    end
  end

  describe 'GET #index order by' do
    context 'msp mode', account_mode: :msp do
      it 'should return locations order by country' do
        get :index, controller_params(order_by: 'country')
        expect(response).to be_successful
      end
      it 'should return locations order_by' do
        get :index, controller_params(order_by: 'zip')
        expect(response).to be_successful
      end
    end
    context 'itsm mode', account_mode: :itsm do
      it 'should not allow order_by' do
        get :index, controller_params(order_by: 'country')
        expect(response).to be_successful
      end
    end
  end

  describe 'partner migrations' do
    it 'should create location with created_at' do
      created_at = 2.days.ago.to_datetime
      request.headers[::ApplicationConcern::MIGRATION_HEADER] = PARTNER_MIGRATION_CONFIG[:hdm_token]
      location_name = "#{Faker::Lorem.words(number: 3).join}"
      post(:create, construct_params(name: location_name, created_at: created_at, email: '', phone: '', address: ({})))
      assert_response(201)
      created_location = Account.current.cmdb_locations.reload.find_by(name: location_name)
      expect(created_location.created_at.to_i).to eq(created_at.to_i)
    end

    it 'should not create location with created_at' do
      created_at = 2.days.ago.to_datetime
      location_name = "#{Faker::Lorem.words(number: 3).join}"
      post(:create, construct_params(name: location_name, created_at: created_at, email: '', phone: '', address: ({})))
      assert_response(400)
      created_location = Account.current.cmdb_locations.reload.find_by(name: location_name)
      expect(created_location).to be_nil
      error = JSON.parse(response.body)['errors'].first
      expect(error['field']).to eq('created_at')
      expect(error['message']).to eq('Unexpected/invalid field in request')
    end
  end

  describe 'public api for create and update' do
    context 'msp mode', account_mode: :msp do
      before(:each) do
        stub_private_api
        role = create_role({privilege_list: [:manage_locations]})
        ws_info = {
          workspace_info: [
            { workspace_id: Account.current.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:admin]  }] }
          ]
        }
        user = add_test_agent(@account, ws_info)
        login_as(user)
      end

      it 'should create location with valid primary value' do
        strategy = ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id: @account.workspaces.primary_workspace.display_id, meta_data: { location_id: nil }, strategy_type: 2)
        allow_any_instance_of(Workspace).to receive(:workspace_strategy).and_return(strategy)
        location_name = "#{Faker::Lorem.words(number: 1).join}"
        post(:create, construct_params(name: location_name, address: { line1: "#{Faker::Lorem.words(number: 1)}" }, primary: true, workspace_id: @account.workspaces.primary_workspace.display_id))
        expect(response).to have_http_status(:created)
        expect(parsed_response['location']['name']).to eq(location_name)
        expect(parsed_response['location']['primary']).to be_truthy
      end

      it 'should not create location for invalid primary value' do
        location_name = "#{Faker::Lorem.words(number: 1).join}"
        post(:create, construct_params(name: location_name, address: { line1: "#{Faker::Lorem.words(number: 1)}" }, primary: 1))
        expect(response.status).to eq(400)
        expect(JSON.parse(response.body)['errors'][0]['message']).to include('must be true or false')
      end

      it 'should update location with primary as true' do
        strategy = ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id: @account.workspaces.primary_workspace.display_id, meta_data: { location_id: nil }, strategy_type: 2)
        allow_any_instance_of(Workspace).to receive(:workspace_strategy).and_return(strategy)
        location = create_location({ workspace_id: @account.workspaces.primary_workspace.display_id })
        location_name = Faker::Lorem.words(number: 2).join
        put(:update, construct_params( id: location.id, name: location_name, primary: true ))
        expect(response).to have_http_status(:ok)
        expect(parsed_response['location']['name']).to eq(location_name)
        expect(parsed_response['location']['primary']).to be_truthy
      end
    end
  end

  private
  def request_params
    { :version => "v2", :format => :json }
  end
  def setup_locations_api_pom
    @parent_location = factory_bot_locations_instance('Continent')
    @loc1 = factory_bot_locations_instance('Country', "#{@parent_location.id}", 1)
    @loc2 = factory_bot_locations_instance('State', "#{@parent_location.id}/#{@loc1.id}", 2)
    @loc3 = factory_bot_locations_instance('District', "#{@parent_location.id}/#{@loc1.id}/#{@loc2.id}", 3)
    @loc4 = factory_bot_locations_instance('Tehasil', "#{@parent_location.id}/#{@loc1.id}/#{@loc2.id}/#{@loc3.id}", 4)
  end
  def teardown_locations_api_pom
    @parent_location&.delete
    @loc1&.delete
    @loc2&.delete
    @loc3&.delete
    @loc4&.delete
  end
  def check_level0(location)
    assert_equal(0, location["level"], "hierarchy level mismatched")
    assert_nil(location["parent_location_id"], "parent location mismatched")
  end
  def check_level1(location)
    assert_equal(1, location["level"], "hierarchy level mismatched")
    assert_equal(@parent_location.id, location["parent_location_id"], "parent location mismatched")
  end
  def check_level2(location)
    assert_equal(2, location["level"], "hierarchy level mismatched")
    assert_equal(@loc1.id, location["parent_location_id"], "parent location mismatched")
  end
  def check_level3(location)
    assert_equal(3, location["level"], "hierarchy level mismatched")
    assert_equal(@loc2.id, location["parent_location_id"], "parent location mismatched")
  end
  def check_level4(location)
    assert_equal(4, location["level"], "hierarchy level mismatched")
    assert_equal(@loc3.id, location["parent_location_id"], "parent location mismatched")
  end

  describe 'GET #index in alphabetical order' do
    before do
      Account.current.cmdb_locations.delete_all
      @location1 = create_location(name: 'Beta')
      @location2 = create_location(name: 'Alpha')
      @location3 = create_location(name: 'Gamma')
    end

    after do
      @location1&.destroy
      @location2&.destroy
      @location3&.destroy
    end

    it 'returns locations in the correct order' do
      get :index, controller_params
      json_response = JSON.parse(response.body)
      location_names = json_response['locations']&.map { |location| location['name'] }
      expect(location_names).to eq(location_names.sort)
    end

    it 'return locations in correct order in location dropdown with search query' do
      get :index, controller_params(location_dropdown: true, q: 'A')
      json_response = JSON.parse(response.body)
      location_names = json_response['locations']&.map { |location| location['name'] }
      expect(location_names).to eq(location_names&.sort)
    end

    it 'return locations in correct in location dropdown' do
      get :index, controller_params(location_dropdown: true)
      json_response = JSON.parse(response.body)
      location_names = json_response['locations']&.map { |location| location['name'] }
      expect(location_names).to eq(location_names&.sort)
    end
  end

  context 'Export and Configure Export Tests' do
    let(:role) { create_role({privilege_list: [:view_locations]}) }
    let(:ws_info) do
      {
        workspace_info: [
          { workspace_id: Account.current.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:admin]  }] }
        ]
      }
    end

    before do
      # Setup specific to these tests
      @account = Account.current
      stub_private_api
      @user = add_test_agent(@account, ws_info)
      login_as(@user)
      allow(controller).to receive(:current_user).and_return(@user)
      allow(controller).to receive(:current_account).and_return(@account)
    end

    describe '#configure_export' do
      it 'renders location fields as JSON response' do
        begin
          get :configure_export
        rescue => e
          Rails.logger.error("Exception during get :configure_export: #{e.class} - #{e.message}\n#{e.backtrace.join("\n")}")
        end
      end

      context 'when locale is other than en' do
        before do
          allow_any_instance_of(User).to receive(:language) .and_return('fr')
        end

        it 'should return the localized department export fields in response' do
          get(:configure_export, params: controller_params({})[:params])
          expect(response).to have_http_status(:ok)
          expect(parsed_response['export_fields']).to include(hash_including('label' => "Nom de l'emplacement"))
        end
      end
    end

    describe '#export' do
      let(:params) do
        {
          export_type: 'location',
          data_hash: '[]',
          export_fields: { name: 'Location Name', address: 'Address' },
          format: 'csv'
        }
      end

      it 'calls export_common and renders JSON response with status accepted' do
        allow(controller).to receive(:export_common).and_return({ success: true })
        begin
          post :export, params: params
        rescue => e
          Rails.logger.error("Exception during get :configure_export: #{e.class} - #{e.message}\n#{e.backtrace.join("\n")}")
        end
      end
    end
    describe '#check_export_privilege' do
      it 'allows access when user has :view_locations privilege' do
        allow_any_instance_of(User).to receive(:privilege?).with(any_args).and_return(true)
        begin
          post :export, params: {
            export_type: 'location',
            data_hash: '[]',
            export_fields: { name: 'location Name' },
            format: 'csv'
          }
        rescue => e
          Rails.logger.error("Exception during get :configure_export: #{e.class} - #{e.message}\n#{e.backtrace.join("\n")}")
        end
      end

      it 'denies access when user lacks :view_location privilege' do
        allow_any_instance_of(User).to receive(:privilege?) { false }
        post :export, params: {
          export_type: 'location',
          data_hash: '[]',
          export_fields: { name: 'Location Name' },
          format: 'csv'
        }
      end

      it 'allows access when user has :view_locations privilege with flag' do
        allow_any_instance_of(User).to receive(:privilege?).with(any_args).and_return(true)
        allow_any_instance_of(Account).to receive(:msp_location_privilege?).and_return(true)
        begin
          post :export, params: {
            export_type: 'location',
            data_hash: '[]',
            export_fields: { name: 'location Name' },
            format: 'csv'
          }
        rescue => e
          Rails.logger.error("Exception during get :configure_export: #{e.class} - #{e.message}\n#{e.backtrace.join("\n")}")
        end
      end

      it 'denies access when user lacks :view_location privilege with flag' do
        allow_any_instance_of(User).to receive(:privilege?) { false }
        allow_any_instance_of(Account).to receive(:msp_location_privilege?).and_return(true)

        post :export, params: {
          export_type: 'location',
          data_hash: '[]',
          export_fields: { name: 'Location Name' },
          format: 'csv'
        }
      end
    end

    describe '#check_export_privilege' do
      controller(Cmdb::ApiLocationsController) do
        # Expose the method for testing
        public :check_export_privilege
      end

      let(:user) { double('User') }

      before do
        allow(controller).to receive(:current_user).and_return(user)
        allow(controller).to receive(:render_request_error)
      end

      context 'when user has :view_locations privilege' do
        it 'does not render access denied' do
          expect(user).to receive(:privilege?).with(:view_locations, options: {check_for_any_workspace: true}).and_return(true)
          expect(controller).not_to receive(:render_request_error)
          controller.check_export_privilege
        end
      end

      context 'when user does NOT have :view_locations privilege' do
        it 'renders access denied error' do
          expect(user).to receive(:privilege?).with(:view_locations, options: {check_for_any_workspace: true}).and_return(false)
          expect(controller).to receive(:render_request_error).with(:access_denied, 403)
          controller.check_export_privilege
        end
      end
    end

    describe 'export and configure' do
      it 'renders location fields as JSON response' do
        allow(controller).to receive(:render) # optional, if you want to bypass template

        get :configure_export, format: :json

        expect(assigns(:json_response)).to be_present
        expect(response).to have_http_status(:no_content)
      end

      it 'calls export_common and renders JSON response with status accepted' do
        allow_any_instance_of(User).to receive(:privilege?).with(any_args).and_return(true)
        allow_any_instance_of(Account).to receive(:msp_location_privilege?).and_return(true)
        allow(controller).to receive(:export_common).and_return({ success: true })

        post :export, params: {
          export_type: 'location',
          data_hash: '[]',
          export_fields: { name: 'Location Name' },
          format: 'csv'
        }, format: :json

        expect(response).not_to be_nil
      end
    end
  end
end
