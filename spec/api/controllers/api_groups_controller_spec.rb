# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ApiGroupsController, type: :controller, v2_controller: true do
  include JsonPattern
  include GroupsTestHelper
  include ControllerTestHelper
  include BusinessCalendarsHelper

  def wrap_cname(params)
    {api_group: params}
  end

  before { setup }

  context 'when the account mode is ITSM' do
    before_all do
      @account = Account.fetch_by_id(@account.id).make_current
      add_agent(@account, role_ids: ([@account.roles.agent_role.id]))
      add_agent(@account, role_ids: ([@account.roles.agent_role.id]))
    end
    before(:each) do
      User.first.make_current
      allow(Account.current).to receive(:restricted_groups_for_secondary_workspaces?).and_return(true)
      @account.clear_account_features_cache
    end
    it "create group" do
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph)[:params])
      assert_response(201)
      match_json(group_pattern(Group.last))
    end
    it "create group with empty description" do
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: "")[:params])
      assert_response(201)
      match_json(group_pattern(Group.last))
    end
    it "create group with existing name" do
      existing_group = create_group(@account)
      post(:create, params: construct_params({}, name: existing_group.name, description: Faker::Lorem.paragraph)[:params])
      assert_response(409)
      match_json([bad_request_error_pattern("name", :"has already been taken")])
    ensure
      existing_group.destroy!
    end
    it "create group with all fields" do
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.sentence(word_count: 2), escalate_to: 1, unassigned_for: "30m", auto_ticket_assign: true, agent_ids: ([1]))[:params])
      assert_response(201)
      match_json(group_pattern({ agent_ids: ([1]) }, Group.last))
    end
    it "restrict group creation without name" do
      post(:create, params: construct_params({}, name: "", description: Faker::Lorem.paragraph)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("name", :blank)])
    end
    it "create group with invalid fields" do
      post(:create, params: construct_params({}, id: 123, business_hours_id: 2, name: "TestGroups1", description: Faker::Lorem.paragraph)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("id", :invalid_field)])
    end
    it "create group with invalid field values" do
      post(:create, params: construct_params({}, escalate_to: Faker::Lorem.characters(number: 5), unassigned_for: Faker::Lorem.characters(number: 5), name: Faker::Lorem.characters(number: 300), description: Faker::Lorem.paragraph, auto_ticket_assign: Faker::Lorem.characters(number: 5))[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("escalate_to", :datatype_mismatch, expected_data_type: "Positive Integer", prepend_msg: :input_received, given_data_type: (String)), bad_request_error_pattern("unassigned_for", :not_included, list: "15m,30m,1h,2h,4h,8h,12h,1d,2d,3d"), bad_request_error_pattern("name", :"Has 300 characters, it can have maximum of 255 characters"), bad_request_error_pattern("auto_ticket_assign", :datatype_mismatch, expected_data_type: "Boolean", prepend_msg: :input_received, given_data_type: (String))])
    end
    it "create group with valid with trailing spaces" do
      post(:create, params: construct_params({}, name: (Faker::Lorem.characters(number: 20) + white_space))[:params])
      assert_response(201)
      match_json(group_pattern({}, Group.last))
    end
    it "create group with invalid agent list" do
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 5), description: Faker::Lorem.paragraph, agent_ids: (%w[asd asd1]))[:params])
      assert_response(400)
      match_json([bad_request_error_pattern_with_nested_field("agent_ids", [0], :datatype_mismatch, expected_data_type: :"Positive Integer")])
    end
    it "create group with deleted or invalid agent id" do
      agent_id = rand((5000..10000))
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 5), description: Faker::Lorem.paragraph, agent_ids: ([agent_id]))[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("agent_ids", :invalid_list, list: agent_id.to_s)])
    end
    it "index" do
      3.times { create_group(@account) }
      get(:index, params: controller_params[:params])
      pattern = []
      pattern_array = []
      Account.current.groups.order(:name).all.each do |group|
        (pattern << group_pattern_for_index(Group.find(group.id)))
      end
      pattern.each { |p| (pattern_array << p[:group]) unless p.nil? }
      pattern_hash = {}
      pattern_hash["groups"] = pattern_array
      assert_response(200)
      match_json(pattern_hash.ordered!)
    end
    it "index with filter params" do
      begin
        @account.groups.clear
        (create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: ([User.current.id]))
        stub_private_api
        get(:index, params: controller_params.merge(filter: "my_agent_groups")[:params])
        assert_response(200)
        expect((JSON.parse(response.body)["groups"].map { |group| group["id"] } == Account.current.groups.my_agent_groups.order(:name).ids)).to be_truthy)
      ensure
        stub_public_api
      end
    end
    it 'load objects with valid ids using ids parameter' do
      group = create_group(@account)
      get :index, params: controller_params(ids: group.id.to_s)[:params]
      assert_response(200)
      expect(JSON.parse(response.body)['groups'].first['id']).to eq(group.id)
      expect(JSON.parse(response.body)['groups'].first['name']).to eq(group.name)
    end
    it 'load objects with multiple valid ids using ids parameter' do
      group1 = create_group(@account)
      group2 = create_group(@account)
      group_ids = "#{group1.id},#{group2.id}"
      get :index, params: controller_params(ids: group_ids)[:params]
      assert_response(200)
      returned_ids = JSON.parse(response.body)['groups'].map { |g| g['id'] }
      expect(returned_ids).to include(group1.id, group2.id)
      expect(JSON.parse(response.body)['groups'].count).to eq(2)
    end
    it 'load objects when scoper returns an Array (groups_from_cache)' do
      group1 = create_group(@account)
      group2 = create_group(@account)
      # Ensure scoper returns groups_from_cache (Array) by ensuring it's not create/show action
      # and there's no @privilege_workspace set
      allow_any_instance_of(ApiGroupsController).to receive(:scoper).and_return(@account.groups_from_cache)
      get :index, params: controller_params[:params]
      assert_response(200)
      returned_ids = JSON.parse(response.body)['groups'].map { |g| g['id'] }
      expect(returned_ids).to include(group1.id, group2.id)
    end
    it "create with invalid boolean value" do
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 5), description: Faker::Lorem.paragraph, auto_ticket_assign: 232)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("auto_ticket_assign", :datatype_mismatch, expected_data_type: "Boolean", prepend_msg: :input_received, given_data_type: (Integer))])
    end
    it "show group" do
      group = create_group(@account)
      get(:show, params: construct_params(id: group.id)[:params])
      assert_response(200)
      match_json(group_pattern(Group.find(group.id)))
    end
    it "handle show request for missing group" do
      get(:show, params: construct_params(id: 2000)[:params])
      assert_response(:missing)
      expect(response.body).to(eq(""))
    end
    it "handle show request for invalid group id" do
      get(:show, params: construct_params(id: Faker::Name.name)[:params])
      assert_response(:missing)
      expect(response.body).to(eq(""))
    end
    it "delete group" do
      group = create_group(@account)
      delete(:destroy, params: construct_params(id: group.id)[:params])
      expect(@response.body).to(eq(""))
      assert_response(204)
      expect(Group.find_by(id: group.id)).to(be_nil)
    end
    it "delete group with invalid id" do
      delete(:destroy, params: construct_params(id: (1000 + Random.rand(11)))[:params])
      expect(@response.body).to(eq(""))
      assert_response(:missing)
    end
    it "update group" do
      group = create_group(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      put(:update, params: construct_params({ id: group.id }, escalate_to: 1, unassigned_for: "30m", auto_ticket_assign: true, agent_ids: ([1]))[:params])
      assert_response(200)
      match_json(group_pattern({ escalate_to: 1, unassigned_for: "30m", auto_ticket_assign: 1, agent_ids: ([1]) }, group.reload))
    end
    it "update group with blank name" do
      group = create_group(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      put(:update, params: construct_params({ id: group.id }, name: "")[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("name", :blank)])
    end
    it "create group with ocs schedule id" do
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 7), ocs_schedule_id: 41000)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("ocs_schedule_id", :invalid_field)])
    end
    it "update group with ocs schedule id" do
      group = create_group(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      put(:update, params: construct_params({ id: group.id }, ocs_schedule_id: 41000)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("ocs_schedule_id", :invalid_field)])
    end
    it "update group with invalid field values" do
      group = create_group(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      put(:update, params: construct_params({ id: group.id }, escalate_to: Faker::Lorem.characters(number: 5), unassigned_for: Faker::Lorem.characters(number: 5), name: Faker::Lorem.characters(number: 300), description: Faker::Lorem.paragraph, auto_ticket_assign: Faker::Lorem.characters(number: 5), business_hours_id: Faker::Lorem.characters(number: 5))[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("escalate_to", :datatype_mismatch, expected_data_type: "Positive Integer", prepend_msg: :input_received, given_data_type: (String)), bad_request_error_pattern("business_hours_id", :datatype_mismatch, expected_data_type: "Positive Integer", prepend_msg: :input_received, given_data_type: (String)), bad_request_error_pattern("unassigned_for", :not_included, list: "15m,30m,1h,2h,4h,8h,12h,1d,2d,3d"), bad_request_error_pattern("name", :"Has 300 characters, it can have maximum of 255 characters"), bad_request_error_pattern("auto_ticket_assign", :datatype_mismatch, expected_data_type: "Boolean", prepend_msg: :input_received, given_data_type: (String))])
    end
    it "update group with deleted or invalid agent id" do
      agent_id = rand((5000..10000))
      group = create_group(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      post(:update, params: construct_params({ id: group.id }, escalate_to: 898989, agent_ids: ([agent_id]))[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("agent_ids", :invalid_list, list: agent_id.to_s), bad_request_error_pattern("escalate_to", :absent_in_db, resource: :agent, attribute: :escalate_to)])
    end
    it "update group with valid business hours id" do
      business_hours_id = @account.business_calendar.first
      group = create_group(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, business_calendar_id: business_hours_id.id)
      post(:update, params: construct_params({ id: group.id }, business_hours_id: business_hours_id.id)[:params])
      assert_response(200)
    end
    it "update group valid with trailing spaces" do
      group = create_group(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      put(:update, params: construct_params({ id: group.id }, name: (Faker::Lorem.characters(number: 20) + white_space))[:params])
      assert_response(200)
      match_json(group_pattern({}, group.reload))
    end
    it "update group with invalid id" do
      put(:update, params: construct_params({ id: (Random.rand(9) + 999) }, description: Faker::Lorem.paragraph)[:params])
      expect(@response.body).to(eq(""))
      assert_response(:missing)
    end
    it "update agents of group" do
      group = create_group(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      put(:update, params: construct_params({ id: group.id }, agent_ids: ([1]))[:params])
      assert_response(200)
      match_json(group_pattern({ agent_ids: ([1]) }, group.reload))
    end
    it "validate agent list" do
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, agent_ids: ([""]))[:params])
      assert_response(400)
      match_json([bad_request_error_pattern_with_nested_field("agent_ids", [0], :datatype_mismatch, expected_data_type: :"Positive Integer")])
    end
    it "delete existing agents while update" do
      group = create_group_with_agents(@account, agent_ids: ([1, 2, 3]), name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      put(:update, params: construct_params({ id: group.id }, agent_ids: ([1]))[:params])
      assert_response(200)
      match_json(group_pattern({ agent_ids: ([1]) }, group.reload))
    end
    it "show group with round robin disabled" do
      allow_any_instance_of(Account).to receive(:features?).and_return(false)
      group = create_group(@account)
      get(:show, params: construct_params(id: group.id)[:params])
      assert_response(200)
      match_json(group_pattern_without_assingn_type(Group.find(group.id)))
    end
    it "update auto ticket assign with round robin disabled" do
      @account.remove_feature(:round_robin)
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: ([1, 2, 3]))
      allow(Account.current).to receive(:features?).and_return(false)
      put(:update, params: construct_params({ id: group.id }, auto_ticket_assign: true)[:params])

      assert_response(400)
      match_json([bad_request_error_pattern("auto_ticket_assign", :invalid_field)])
      @account.add_feature(:round_robin)
    end
    it "destroy all agents in a group" do
      @account.add_feature(:round_robin)
      @account.clear_account_features_cache
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_ids: ([1, 2, 3]))
      put(:update, params: construct_params({ id: group.id }, agent_ids: ([]))[:params])
      assert_response(200)
      match_json(group_pattern({ agent_ids: ([]), members: ([]) }, group.reload))
    end
    it "group with pagination enabled" do
      3.times { create_group(@account) }
      get(:index, params: controller_params(per_page: 1)[:params])
      assert_response(200)
      expect((JSON.parse(response.body).count == 1)).to be_truthy
      get(:index, params: controller_params(per_page: 1, page: 2)[:params])
      assert_response(200)
      expect((JSON.parse(response.body).count == 1)).to be_truthy
      get(:index, params: controller_params(per_page: 1, page: 3)[:params])
      assert_response(200)
      expect((JSON.parse(response.body).count == 1)).to be_truthy
    end
    it "groups with pagination exceeds limit" do
      get(:index, params: controller_params(per_page: 101)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("per_page", :per_page_invalid, max_value: 100)])
    end
    it "update group with existing name" do
      group1 = create_group(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      group2 = create_group(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      put(:update, params: construct_params({ id: group2.id }, name: group1.name)[:params])
      assert_response(409)
      match_json([bad_request_error_pattern("name", :"has already been taken")])
    end
    it "index with link header" do
      3.times { create_group(@account) }
      per_page = (@account.groups.all.count - 1)
      get(:index, params: controller_params(per_page: ((per_page < 100) ? (per_page) : (100)))[:params])
      assert_response(200)
      expect((JSON.parse(response.body)["groups"].count == per_page)).to be_truthy
      expect(response.headers["Link"]).to(eq("<http://#{@request.host}/api/v2/groups?per_page=#{per_page}&page=2>; rel=\"next\""))
      get(:index, params: controller_params(per_page: per_page, page: 2)[:params])
      assert_response(200)
      expect((JSON.parse(response.body)["groups"].count == 1)).to be_truthy
      expect(response.headers["Link"]).to(be_nil)
    end
    it "create group with members" do
      ag_usr1 = add_test_agent(@account, role: Role.find_by(name: "IT Agent").id)
      ag_usr2 = add_test_agent(@account, role: Role.find_by(name: "IT Agent").id)
      ag_usr3 = add_test_agent(@account, role: Role.find_by(name: "IT Agent").id)
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, members: ([ag_usr1.id, ag_usr2.id, ag_usr3.id]), agent_ids: ([1]))[:params])
      assert_response(201)
      response_data = JSON.parse(response.body)
      response_data["group"]["members"].each do |item|
        assert_includes([ag_usr1.id, ag_usr2.id, ag_usr3.id], item)
      end
      response_data["group"]["agent_ids"].each do |item|
        assert_includes([ag_usr1.id, ag_usr2.id, ag_usr3.id], item)
      end
      refute_includes(response_data["group"]["members"], 1)
      match_json(group_pattern(Group.last))
    end
    it "create group with invalid members list" do
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 5), description: Faker::Lorem.paragraph, members: (%w[asd asd1]))[:params])
      assert_response(400)
      match_json([bad_request_error_pattern_with_nested_field("members", [0], :datatype_mismatch, expected_data_type: :"Positive Integer")])
    end
    it "create group with invalid member id" do
      agent_id = rand((5000..10000))
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 5), description: Faker::Lorem.paragraph, members: ([agent_id]))[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("members", :invalid_list, list: agent_id.to_s)])
    end
    it "delete existing members while update" do
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      final_agent_usr = agent_usr_arr.sample(1).first
      group = create_group_with_agents(@account, agent_list: agent_usr_arr, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      put(:update, params: construct_params({ id: group.id }, members: ([final_agent_usr]))[:params])
      assert_response(200)
      match_json(group_pattern({ members: ([final_agent_usr]) }, group.reload))
    end
    it "destroy all members in a group" do
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: agent_usr_arr)
      put(:update, params: construct_params({ id: group.id }, members: ([]))[:params])
      assert_response(200)
      match_json(group_pattern({ members: ([]), agent_ids: ([]) }, group.reload))
    end
    it "destroy all members even when agent ids passed" do
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: agent_usr_arr)
      put(:update, params: construct_params({ id: group.id }, members: ([]), agent_ids: agent_usr_arr)[:params])
      assert_response(200)
      match_json(group_pattern({ members: ([]), agent_ids: ([]) }, group.reload))
    end
    it "create group with observers" do
      @account.add_feature(:agent_assignability)
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, observers: agent_usr_arr)[:params])
      assert_response(201)
      response_data = JSON.parse(response.body)
      response_data["group"]["observers"].each do |item|
        assert_includes(agent_usr_arr, item)
      end
      match_json(group_pattern(Group.last))
      @account.remove_feature(:agent_assignability)
    end
    it "create group with observers and members" do
      @account.add_feature(:agent_assignability)
      agent_usr_arr = @account.technicians.sample(3).map(&:id)
      member_arr, observer_arr = agent_usr_arr.partition.with_index { |_, index| (index > 0) }
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, members: member_arr, observers: observer_arr)[:params])
      assert_response(201)
      response_data = JSON.parse(response.body)
      response_data["group"]["observers"].each do |item|
        assert_includes(observer_arr, item)
      end
      response_data["group"]["members"].each do |item|
        assert_includes(member_arr, item)
      end
      response_data["group"]["agent_ids"].each do |item|
        assert_includes(member_arr, item)
      end
      match_json(group_pattern(Group.last))
      @account.remove_feature(:agent_assignability)
    end
    it "create group with agent ids observers and members" do
      @account.add_feature(:agent_assignability)
      agent_usr_arr = @account.technicians.sample(3).map(&:id)
      member_arr, observer_arr = agent_usr_arr.partition.with_index { |_, index| (index > 0) }
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, agent_ids: member_arr, members: member_arr, observers: observer_arr)[:params])
      assert_response(201)
      response_data = JSON.parse(response.body)
      response_data["group"]["observers"].each do |item|
        assert_includes(observer_arr, item)
      end
      response_data["group"]["members"].each do |item|
        assert_includes(member_arr, item)
      end
      response_data["group"]["agent_ids"].each do |item|
        assert_includes(member_arr, item)
      end
      match_json(group_pattern(Group.last))
      @account.remove_feature(:agent_assignability)
    end
    it "create group with invalid member observer" do
      @account.add_feature(:agent_assignability)
      member_id = rand((5000..10000))
      observer_id = rand((10001..15000))
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 5), description: Faker::Lorem.paragraph, members: ([member_id]), observers: ([observer_id]), agent_ids: ([member_id]))[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("members", :invalid_list, list: member_id.to_s), bad_request_error_pattern("observers", :invalid_list, list: observer_id.to_s)])
      @account.remove_feature(:agent_assignability)
    end
    it "invalid member observer combo create" do
      @account.add_feature(:agent_assignability)
      agent_usr_arr = @account.technicians.sample(3).map(&:id)
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, members: agent_usr_arr, observers: agent_usr_arr)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("members", :invalid_member_observer, list: agent_usr_arr.join(", "))])
      @account.remove_feature(:agent_assignability)
    end
    it "delete existing observers while update" do
      @account.add_feature(:agent_assignability)
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      final_agent_usr = agent_usr_arr.sample(1).first
      group = create_group_with_agents(@account, agent_list: agent_usr_arr, observer_list: agent_usr_arr, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      put(:update, params: construct_params({ id: group.id }, observers: ([final_agent_usr]))[:params])
      assert_response(200)
      match_json(group_pattern({ observers: ([final_agent_usr]) }, group.reload))
      @account.remove_feature(:agent_assignability)
    end
    it "update with members and observers" do
      @account.add_feature(:agent_assignability)
      agent_usr_arr = @account.technicians.sample(3).map(&:id)
      member_arr, observer_arr = agent_usr_arr.partition.with_index { |_, index| (index > 0) }
      group = create_group(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      put(:update, params: construct_params({ id: group.id }, members: member_arr, observers: observer_arr)[:params])
      assert_response(200)
      match_json(group_pattern({ observers: observer_arr, members: member_arr }, group.reload))
      @account.remove_feature(:agent_assignability)
    end
    it "conversion of members and observers" do
      @account.add_feature(:agent_assignability)
      agent_usr_arr = @account.technicians.sample(3).map(&:id)
      member_arr, observer_arr = agent_usr_arr.partition.with_index { |_, index| (index > 0) }
      group = create_group_with_agents(@account, agent_list: agent_usr_arr, observer_list: observer_arr, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      put(:update, params: construct_params({ id: group.id }, observers: member_arr, members: observer_arr)[:params])
      assert_response(200)
      match_json(group_pattern({ observers: member_arr, members: observer_arr }, group.reload))
      @account.remove_feature(:agent_assignability)
    end
    it "conversion of members to observers without members key in params" do
      @account.add_feature(:agent_assignability)
      agent_usr_arr = @account.technicians.sample(3).map(&:id)
      group = create_group_with_agents(@account, agent_list: agent_usr_arr, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      put(:update, params: construct_params({ id: group.id }, observers: agent_usr_arr)[:params])
      assert_response(200)
      match_json(group_pattern({ observers: agent_usr_arr }, group.reload))
      @account.remove_feature(:agent_assignability)
    end
    it "conversion of observers to members without observers key in params" do
      @account.add_feature(:agent_assignability)
      agent_usr_arr = @account.technicians.sample(3).map(&:id)
      group = create_group_with_agents(@account, agent_list: agent_usr_arr, observer_list: agent_usr_arr, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      put(:update, params: construct_params({ id: group.id }, members: agent_usr_arr)[:params])
      assert_response(200)
      match_json(group_pattern({ members: agent_usr_arr }, group.reload))
      @account.remove_feature(:agent_assignability)
    end
    it "invalid member observer combo update" do
      @account.add_feature(:agent_assignability)
      agent_usr_arr = @account.technicians.sample(3).map(&:id)
      observer_arr = agent_usr_arr.partition.with_index { |_, index| (index > 0) }
      group = create_group_with_agents(@account, agent_list: agent_usr_arr, observer_list: observer_arr, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      put(:update, params: construct_params({ id: group.id }, observers: agent_usr_arr, members: agent_usr_arr)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("members", :invalid_member_observer, list: agent_usr_arr.join(", "))])
      @account.remove_feature(:agent_assignability)
    end
    it "show group with members and observers" do
      @account.add_feature(:agent_assignability)
      agent_usr_arr = @account.technicians.sample(3).map(&:id)
      observer_arr = agent_usr_arr.partition.with_index { |_, index| (index > 0) }
      group = create_group_with_agents(@account, agent_list: agent_usr_arr, observer_list: observer_arr, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      get(:show, params: construct_params(id: group.id)[:params])
      assert_response(200)
      match_json(group_pattern(Group.find(group.id)))
      @account.remove_feature(:agent_assignability)
    end
    it "destroy all observers in a group" do
      @account.add_feature(:agent_assignability)
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: agent_usr_arr, observers: agent_usr_arr)
      put(:update, params: construct_params({ id: group.id }, observers: ([]))[:params])
      assert_response(200)
      match_json(group_pattern({ observers: ([]) }, group.reload))
      @account.remove_feature(:agent_assignability)
    end
    it "destroy all members and observers in a group" do
      @account.add_feature(:agent_assignability)
      agent_usr_arr = @account.technicians.sample(3).map(&:id)
      observer_arr = agent_usr_arr.partition.with_index { |_, index| (index > 0) }
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: agent_usr_arr, observers: observer_arr)
      put(:update, params: construct_params({ id: group.id }, members: ([]), observers: ([]))[:params])
      assert_response(200)
      match_json(group_pattern({ members: ([]), observers: ([]) }, group.reload))
      @account.remove_feature(:agent_assignability)
    end
    it "create secret group" do
      @account.add_feature(:secret_groups)
      @account.clear_account_features_cache
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, restricted: true, members: agent_usr_arr, leaders: ([agent_usr_arr[0]]))[:params])
      assert_response(201)
      match_json(group_pattern(Group.last))
      @account.remove_feature(:secret_groups)
    end
    it "create secret group with approval" do
      @account.add_feature(:secret_groups)
      @account.clear_account_features_cache
      agent_usr_arr = @account.technicians.sample(1).map(&:id)
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, restricted: true, members: agent_usr_arr, leaders: ([agent_usr_arr[0]]), approval_required: true)[:params])
      assert_response(201)
      match_json(group_pattern(Group.last))
      @account.remove_feature(:secret_groups)
    end
    it "update group to a secret group" do
      @account.add_feature(:secret_groups)
      @account.clear_account_features_cache
      group = create_group(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      put(:update, params: construct_params({ id: group.id }, restricted: true, members: agent_usr_arr, leaders: ([agent_usr_arr[0]]))[:params])
      assert_response(200)
      match_json(group_pattern({ restricted: true }, group.reload))
      @account.remove_feature(:secret_groups)
    end
    it "update secret group approval required group" do
      @account.add_feature(:secret_groups)
      @account.clear_account_features_cache
      group = create_group(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      agent_usr_arr = @account.technicians.sample(1).map(&:id)
      put(:update, params: construct_params({ id: group.id }, restricted: true, approval_required: true, members: agent_usr_arr, leaders: ([agent_usr_arr[0]]))[:params])
      assert_response(200)
      match_json(group_pattern({ approval_required: true }, group.reload))
      @account.remove_feature(:secret_groups)
    end
    it "create secret group with invalid value" do
      @account.add_feature(:secret_groups)
      @account.clear_account_features_cache
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, restricted: 123, leaders: 124)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("restricted", :datatype_mismatch, expected_data_type: "Boolean", prepend_msg: :input_received, given_data_type: (Integer)), bad_request_error_pattern("leaders", :datatype_mismatch, expected_data_type: "Array", prepend_msg: :input_received, given_data_type: (Integer))])
      @account.remove_feature(:secret_groups)
    end
    it "update secret with invalid value" do
      @account.add_feature(:secret_groups)
      @account.clear_account_features_cache
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      group = create_group(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      put(:update, params: construct_params({ id: group.id }, restricted: 123, members: agent_usr_arr, leaders: 124)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("restricted", :datatype_mismatch, expected_data_type: "Boolean", prepend_msg: :input_received, given_data_type: (Integer)), bad_request_error_pattern("leaders", :datatype_mismatch, expected_data_type: "Array", prepend_msg: :input_received, given_data_type: (Integer))])
      @account.remove_feature(:secret_groups)
    end
    it "create restricted group without leaders" do
      @account.add_feature(:secret_groups)
      @account.clear_account_features_cache
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, restricted: true, members: agent_usr_arr)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("restricted", :group_leader_mandatory)])
      @account.remove_feature(:secret_groups)
    end
    it "update restricted group without leaders" do
      @account.add_feature(:secret_groups)
      @account.clear_account_features_cache
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      group = create_group(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      put(:update, params: construct_params({ id: group.id }, restricted: true, members: agent_usr_arr)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("restricted", :group_leader_mandatory)])
      @account.remove_feature(:secret_groups)
    end
    it "update restricted group with empty leaders" do
      @account.add_feature(:secret_groups)
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, restricted: true, agent_list: agent_usr_arr, leader_list: ([agent_usr_arr[0]]))
      put(:update, params: construct_params({ id: group.id }, leaders: ([]))[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("leaders", :group_leader_mandatory)])
      @account.remove_feature(:secret_groups)
    end
    it "update restricted group with leaders other than member or observers" do
      @account.add_feature(:secret_groups)
      @account.clear_account_features_cache
      agent_usr_arr = [@account.technicians.first.id]
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, restricted: true, agent_list: agent_usr_arr, leader_list: agent_usr_arr)
      new_leader = add_test_agent(@account, role: Role.find_by(name: "IT Agent").id)
      put(:update, params: construct_params({ id: group.id }, leaders: ([new_leader.id]))[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("leaders", :non_mem_obs_leader, list: new_leader.id.to_s)])
      @account.remove_feature(:secret_groups)
    end
    it "create a non restricted group with group leaders" do
      @account.add_feature(:secret_groups)
      @account.clear_account_features_cache
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, members: agent_usr_arr, leaders: agent_usr_arr)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("leaders", :group_leader_not_allowed)])
      @account.remove_feature(:secret_groups)
    end
    it "update a non restricted group with group leaders" do
      @account.add_feature(:secret_groups)
      @account.clear_account_features_cache
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      group = create_group(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      put(:update, params: construct_params({ id: group.id }, members: agent_usr_arr, leaders: agent_usr_arr)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("leaders", :group_leader_not_allowed)])
      @account.remove_feature(:secret_groups)
    end
    it "create a restricted group with invalid group leaders" do
      @account.add_feature(:secret_groups)
      @account.clear_account_features_cache
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      leader = rand((5000..10000))
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, restricted: true, members: agent_usr_arr, leaders: ([leader]))[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("leaders", :invalid_list, list: leader.to_s)])
      @account.remove_feature(:secret_groups)
    end
    it "update a restricted group with invalid group leaders" do
      @account.add_feature(:secret_groups)
      @account.clear_account_features_cache
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      group = create_group(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      leader = rand((5000..10000))
      put(:update, params: construct_params({ id: group.id }, restricted: true, members: agent_usr_arr, leaders: ([leader]))[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("leaders", :invalid_list, list: leader.to_s)])
      @account.remove_feature(:secret_groups)
    end
    it "update approval required to a non restricted group" do
      begin
        @account.add_feature(:secret_groups)
        @account.clear_account_features_cache
        group = create_group(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
        put(:update, params: construct_params({ id: group.id }, approval_required: true)[:params])
        assert_response(400)
        match_json([bad_request_error_pattern('approval_required', :approval_required_not_allowed)])
      ensure
        @account.remove_feature(:secret_groups)
      end
    end
    it "member addition approval on create" do
      @account.features.secret_groups.create
      @account.clear_account_features_cache
      member_agent = add_test_agent(@account)
      group_name = Faker::Name.name
      post(:create, params: construct_params({}, restricted: true, approval_required: true, name: group_name, description: Faker::Lorem.paragraph, members: ([@agent.id, member_agent.id]), leaders: ([@agent.id]))[:params])
      created_group = @account.groups.find_by(name: group_name)
      group_agents = created_group.agents.map(&:id)
      approval_mapping = created_group.approval_module_mappings.find_by(actionable_data: member_agent.id)
      approval_entries = approval_mapping.approvals
      assert_includes(group_agents, @agent.id)
      expect(group_agents).to_not include(member_agent.id)
      expect((approval_entries.count == created_group.leaders.count)).to be_truthy
      expect(approval_mapping).to_not be_nil
      @account.remove_feature(:secret_groups)
    end
    it "member addition approval on update" do
      @account.features.secret_groups.create
      @account.clear_account_features_cache
      member_agent = add_test_agent(@account)
      test_group = create_group_with_agents(@account, restricted: true, approval_required: true, agent_list: ([@agent.id]), leader_list: ([@agent.id]))
      put(:update, params: construct_params({ id: test_group.id }, members: ([@agent.id, member_agent.id]))[:params])
      test_group.reload
      group_agents = test_group.agents.map(&:id)
      approval_mapping = test_group.approval_module_mappings.find_by(actionable_data: member_agent.id)
      approval_entries = approval_mapping.approvals
      assert_includes(group_agents, @agent.id)
      expect(group_agents).to_not include(member_agent.id)
      expect((approval_entries.count == test_group.leaders.count)).to be_truthy
      expect(approval_mapping).to_not be_nil
      @account.remove_feature(:secret_groups)
    end
    it "if leader get created without approval if approval required is set in same transaction" do
      @account.features.secret_groups.create
      @account.clear_account_features_cache
      member_agent = add_test_agent(@account)
      test_group = create_group(@account)
      put(:update, params: construct_params({ id: test_group.id }, restricted: true, approval_required: true, members: ([@agent.id, member_agent.id]), leaders: ([@agent.id]))[:params])
      test_group.reload
      group_agents = test_group.agents.map(&:id)
      approval_mapping = test_group.approval_module_mappings
      approval_entries = approval_mapping.map(&:approvals)
      assert_includes(group_agents, @agent.id)
      expect(group_agents).to_not include(member_agent.id)
      expect((approval_entries.count == test_group.leaders.count)).to be_truthy
      expect((approval_mapping.count == 1)).to be_truthy
      @account.remove_feature(:secret_groups)
    end
    it "approval remainder" do
      @account.features.secret_groups.create
      @account.clear_account_features_cache
      member_agent = add_test_agent(@account)
      test_group = create_group(@account)
      put(:update, params: construct_params({ id: test_group.id }, restricted: true, approval_required: true, members: ([@agent.id, member_agent.id]), leaders: ([@agent.id]))[:params])
      test_group.reload
      approval_mapping = test_group.approval_module_mappings.find_by(actionable_data: member_agent.id)
      put(:restricted_group_approval_remainder, params: construct_params({ id: test_group.id }, approval_mapping_id: approval_mapping.id)[:params])
      approval_mapping.reload
      expect((approval_mapping.approval_status == 0)).to be_truthy
      @account.remove_feature(:secret_groups)
    end
    it 'should throw 403 when user doesnt have required permission for approval remainder' do
      @account.features.secret_groups.create
      @account.clear_account_features_cache
      member_agent = add_test_agent(@account)
      test_group = create_group(@account)
      put :update, params: construct_params({ id: test_group.id }, restricted: true, approval_required: true, members: ([@agent.id, member_agent.id]), leaders: ([@agent.id]))[:params]
      test_group.reload
      approval_mapping = test_group.approval_module_mappings.find_by(actionable_data: member_agent.id)
      allow_any_instance_of(ApiGroupsController).to(receive(:current_user).and_return(@account.all_contacts.first))
      put :restricted_group_approval_remainder, params: construct_params({ id: test_group.id }, approval_mapping_id: approval_mapping.id)[:params]
      assert_response(403)
      @account.remove_feature(:secret_groups)
    end
    it "disable of add agent approval on update" do
      begin
        @account.features.secret_groups.create
        @account.clear_account_features_cache
        agents = [add_test_agent(@account).id, add_test_agent(@account).id, add_test_agent(@account).id]
        test_group = create_group_with_agents(@account, restricted: true, approval_required: true, agent_list: agents, leader_list: ([agents[0]]), observer_list: ([agents[0]]))
        put(:update, params: construct_params({ id: test_group.id }, restricted: true, approval_required: false)[:params])
        test_group.reload
        approval_mapping = test_group.approval_module_mappings.find_by(actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:disable_approval], approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested])
        expect((approval_mapping.approval_status == 0)).to be_truthy
      ensure
        @account.remove_feature(:secret_groups)
      end
    end
    it "can not update disable of add agent approval on update when disable request is pending" do
      begin
        @account.features.secret_groups.create
        @account.clear_account_features_cache
        agents = [add_test_agent(@account).id, add_test_agent(@account).id, add_test_agent(@account).id]
        test_group = create_group_with_agents(@account, restricted: true, approval_required: true, agent_list: agents, leader_list: ([agents[0]]), observer_list: ([agents[0]]))
        put(:update, params: construct_params({ id: test_group.id }, restricted: true, approval_required: false)[:params])
        put(:update, params: construct_params({ id: test_group.id }, restricted: false, approval_required: true)[:params])
        test_group.reload
        assert_response(400)
        match_json([bad_request_error_pattern("approval_required", :cannot_alter_approval_required_disable_add_agent_approval_is_pending), bad_request_error_pattern("restricted", :cannot_alter_restricted_disable_add_agent_approval_is_pending)])
        approval_mapping = test_group.approval_module_mappings.find_by(actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:disable_approval], approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested])
        expect((approval_mapping.approval_status == 0)).to be_truthy
      ensure
        @account.remove_feature(:secret_groups)
      end
    end
    it "withdraw request" do
      begin
        @account.features.secret_groups.create
        @account.clear_account_features_cache
        agents = [add_test_agent(@account).id, add_test_agent(@account).id, add_test_agent(@account).id]
        test_group = create_group_with_agents(@account, restricted: true, approval_required: true, agent_list: agents, leader_list: ([agents[0]]), observer_list: ([agents[0]]))
        put(:update, params: construct_params({ id: test_group.id }, restricted: true, approval_required: false)[:params])
        test_group.reload
        approval_mapping = test_group.approval_module_mappings.find_by(actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:disable_approval], approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested])
        put(:restricted_group_approval_cancel, params: construct_params({ id: test_group.id }, approval_mapping_id: approval_mapping.id)[:params])
        approval_mapping.reload
        expect((approval_mapping.approval_status == 3)).to be_truthy
      ensure
        @account.remove_feature(:secret_groups)
      end
    end
    it "approval cancel" do
      login_as(get_admin)
      enable_resticted_groups_with_approvals
      agent_usr_arr = [add_test_agent(@account).id]
      test_group = create_group_with_agents(@account, restricted: true, agent_list: agent_usr_arr, leader_list: agent_usr_arr)
      test_approval_mapping = create_approval_mapping_with_approvals(test_group)
      put(:restricted_group_approval_cancel, params: construct_params({ id: test_group.id }, approval_mapping_id: test_approval_mapping.id)[:params])
      test_approval_mapping.reload
      remove_resticted_groups_with_approvals
      expect(true).to(eq(test_approval_mapping.cancelled?))
      expect([Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]]).to(eq(test_approval_mapping.approvals.map(&:approval_status).uniq))
    end
    it "disable restriction mode approval required group on update" do
      begin
        @account.features.secret_groups.create
        @account.clear_account_features_cache
        agents = [add_test_agent(@account).id, add_test_agent(@account).id, add_test_agent(@account).id]
        test_group = create_group_with_agents(@account, restricted: true, approval_required: true, agent_list: agents, leader_list: ([agents[0]]), observer_list: ([agents[0]]))
        put(:update, params: construct_params({ id: test_group.id }, restricted: false)[:params])
        test_group.reload
        approval_mapping = test_group.approval_module_mappings.find_by(actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:disable_restriction], approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested])
        expect((approval_mapping.approval_status == 0)).to be_truthy
      ensure
        @account.remove_feature(:secret_groups)
      end
    end
    it "withdraw request of disable restricted mode approval" do
      begin
        @account.features.secret_groups.create
        @account.clear_account_features_cache
        agents = [add_test_agent(@account).id, add_test_agent(@account).id, add_test_agent(@account).id]
        test_group = create_group_with_agents(@account, restricted: true, approval_required: true, agent_list: agents, leader_list: ([agents[0]]), observer_list: ([agents[0]]))
        put(:update, params: construct_params({ id: test_group.id }, restricted: false)[:params])
        test_group.reload
        approval_mapping = test_group.approval_module_mappings.find_by(actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:disable_restriction], approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested])
        put(:restricted_group_approval_cancel, params: construct_params({ id: test_group.id }, approval_mapping_id: approval_mapping.id)[:params])
        approval_mapping.reload
        expect((approval_mapping.approval_status == 3)).to be_truthy
      ensure
        @account.remove_feature(:secret_groups)
      end
    end
    it "can not update restricted when disable request is pending" do
      begin
        @account.features.secret_groups.create
        @account.clear_account_features_cache
        agents = [add_test_agent(@account).id, add_test_agent(@account).id, add_test_agent(@account).id]
        test_group = create_group_with_agents(@account, restricted: true, approval_required: true, agent_list: agents, leader_list: ([agents[0]]), observer_list: ([agents[0]]))
        put(:update, params: construct_params({ id: test_group.id }, restricted: false)[:params])
        put(:update, params: construct_params({ id: test_group.id }, restricted: true, approval_required: false, leaders: ([agents[0]]))[:params])
        test_group.reload
        assert_response(400)
        match_json([bad_request_error_pattern("restricted", :cannot_alter_restricted_disable_restriction_approval_is_pending), bad_request_error_pattern("approval_required", :cannot_alter_approval_required_disable_restriction_approval_is_pending)])
        approval_mapping = test_group.approval_module_mappings.find_by(actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:disable_restriction], approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested])
        expect((approval_mapping.approval_status == 0)).to be_truthy
      ensure
        @account.remove_feature(:secret_groups)
      end
    end
    it "delete approval required group" do
      begin
        @account.features.secret_groups.create
        @account.clear_account_features_cache
        agents = [add_test_agent(@account).id, add_test_agent(@account).id, add_test_agent(@account).id]
        test_group = create_group_with_agents(@account, restricted: true, approval_required: true, agent_list: agents, leader_list: ([agents[0]]), observer_list: ([agents[0]]))
        delete(:destroy, params: construct_params(id: test_group.id)[:params])
        test_group.reload
        approval_mapping = test_group.approval_module_mappings.find_by(actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_group], approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested])
        expect((approval_mapping.approval_status == 0)).to be_truthy
      ensure
        @account.remove_feature(:secret_groups)
      end
    end
    it "withdraw request of delete approval" do
      begin
        @account.features.secret_groups.create
        @account.clear_account_features_cache
        agents = [add_test_agent(@account).id, add_test_agent(@account).id, add_test_agent(@account).id]
        test_group = create_group_with_agents(@account, restricted: true, approval_required: true, agent_list: agents, leader_list: ([agents[0]]), observer_list: ([agents[0]]))
        delete(:destroy, params: construct_params(id: test_group.id)[:params])
        test_group.reload
        approval_mapping = test_group.approval_module_mappings.find_by(actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_group], approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested])
        put(:restricted_group_approval_cancel, params: construct_params({ id: test_group.id }, approval_mapping_id: approval_mapping.id)[:params])
        approval_mapping.reload
        expect((approval_mapping.approval_status == 3)).to be_truthy
      ensure
        @account.remove_feature(:secret_groups)
      end
    end
    it "can not update restricted and approval required delete approval is pending" do
      begin
        @account.features.secret_groups.create
        @account.clear_account_features_cache
        agents = [add_test_agent(@account).id, add_test_agent(@account).id, add_test_agent(@account).id]
        test_group = create_group_with_agents(@account, restricted: true, approval_required: true, agent_list: agents, leader_list: ([agents[0]]), observer_list: ([agents[0]]))
        delete(:destroy, params: construct_params(id: test_group.id)[:params])
        put(:update, params: construct_params({ id: test_group.id }, restricted: false, approval_required: false, leaders: ([agents[0]]))[:params])
        test_group.reload
        assert_response(400)
        match_json([bad_request_error_pattern("restricted", :cannot_alter_restricted_delete_approval_is_pending), bad_request_error_pattern("approval_required", :cannot_alter_approval_required_delete_approval_is_pending)])
        approval_mapping = test_group.approval_module_mappings.find_by(actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_group], approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested])
        expect((approval_mapping.approval_status == 0)).to be_truthy
      ensure
        @account.remove_feature(:secret_groups)
      end
    end
    it "can not delete when disable restricted approval is pending" do
      begin
        @account.features.secret_groups.create
        @account.clear_account_features_cache
        agents = [add_test_agent(@account).id, add_test_agent(@account).id, add_test_agent(@account).id]
        test_group = create_group_with_agents(@account, restricted: true, approval_required: true, agent_list: agents, leader_list: ([agents[0]]), observer_list: ([agents[0]]))
        put(:update, params: construct_params({ id: test_group.id }, restricted: false, leaders: ([agents[0]]))[:params])
        delete(:destroy, params: construct_params(id: test_group.id)[:params])
        test_group.reload
        assert_response(400)
        match_json([bad_request_error_pattern('destroy', :cannot_destroy_disable_restriction_approval_is_pending)])
      ensure
        @account.remove_feature(:secret_groups)
      end
    end
    it "can not delete when disable add agent approval is pending" do
      begin
        @account.features.secret_groups.create
        @account.clear_account_features_cache
        agents = [add_test_agent(@account).id, add_test_agent(@account).id, add_test_agent(@account).id]
        test_group = create_group_with_agents(@account, restricted: true, approval_required: true, agent_list: agents, leader_list: ([agents[0]]), observer_list: ([agents[0]]))
        put(:update, params: construct_params({ id: test_group.id }, approval_required: false, leaders: ([agents[0]]))[:params])
        delete(:destroy, params: construct_params(id: test_group.id)[:params])
        test_group.reload
        assert_response(400)
        match_json([bad_request_error_pattern('destroy', :cannot_destroy_disable_add_agent_approval_is_pending)])
      ensure
        @account.remove_feature(:secret_groups)
      end
    end
    it "can not delete when delete approval is pending" do
      begin
        @account.features.secret_groups.create
        @account.clear_account_features_cache
        agents = [add_test_agent(@account).id, add_test_agent(@account).id, add_test_agent(@account).id]
        test_group = create_group_with_agents(@account, restricted: true, approval_required: true, agent_list: agents, leader_list: ([agents[0]]), observer_list: ([agents[0]]))
        delete(:destroy, params: construct_params(id: test_group.id)[:params])
        delete(:destroy, params: construct_params(id: test_group.id)[:params])
        test_group.reload
        assert_response(400)
        match_json([bad_request_error_pattern('destroy', :cannot_destroy_delete_approval_is_pending)])
      ensure
        @account.remove_feature(:secret_groups)
      end
    end
    it "update existing approvals" do
      begin
        (@account.features.secret_groups.create
        @account.add_feature(:agent_assignability)
        member_agent = add_test_agent(@account)
        observer_agent = add_test_agent(@account)
        member_leader_agent, observer_leader_agent = add_test_agent(@account), add_test_agent(@account)
        test_group = create_group_with_agents(@account, restricted: true, approval_required: true, agent_list: ([@agent.id]), leader_list: ([@agent.id]))
        put(:update, params: construct_params({ id: test_group.id }, members: ([@agent.id, member_agent.id, member_leader_agent.id]), observers: ([observer_agent.id, observer_leader_agent.id]), leaders: ([@agent.id, member_leader_agent.id, observer_leader_agent.id]))[:params])
        put(:update, params: construct_params({ id: test_group.id }, members: ([@agent.id, observer_agent.id, member_leader_agent.id]), observers: ([member_agent.id, observer_leader_agent.id]), leaders: ([@agent.id, member_agent.id]))[:params])
        assert_response(400)
        match_json([bad_request_error_pattern("leaders", :cannot_convert_to_leader_when_approval_request_is_pending, list: [member_agent.id].join(", ")), bad_request_error_pattern("members", :cannot_convert_to_member_when_approval_request_is_pending, list: [observer_agent.id].join(", ")), bad_request_error_pattern("observers", :cannot_convert_to_observer_when_approval_request_is_pending, list: [member_agent.id].join(", ")), bad_request_error_pattern("pending_leaders", :leaders_array_should_contain_pending_leader_users, list: [member_leader_agent.id, observer_leader_agent.id].join(", "))])
      )
      ensure
        (@account.remove_feature(:agent_assignability)
        @account.remove_feature(:secret_groups))
      end
    end
    it "cancel approvals" do
      begin
        (@account.features.secret_groups.create
        member_agent = add_test_agent(@account)
        group_name = Faker::Name.name
        post(:create, params: construct_params({}, restricted: true, approval_required: true, name: group_name, description: Faker::Lorem.paragraph, members: ([@agent.id, member_agent.id]), leaders: ([@agent.id]))[:params])
        created_group = @account.groups.find_by(name: group_name)
        approval_mapping = created_group.approval_module_mappings.find_by(actionable_data: member_agent.id)
        put(:update, params: construct_params({ id: created_group.id }, members: ([@agent.id]))[:params])
        approval_mapping.reload
        approval_entries = approval_mapping.approvals
        expect((approval_mapping.approval_status == 3)).to be_truthy
        expect((approval_entries.map(&:approval_status).uniq[0] == 3)).to be_truthy)
      ensure
        @account.remove_feature(:secret_groups)
      end
    end
    it "remove the only group leader from the group" do
      @account.add_feature(:secret_groups)
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, restricted: true, agent_list: agent_usr_arr, leader_list: ([agent_usr_arr[0]]))
      put(:update, params: construct_params({ id: group.id }, members: ([]))[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("members", :only_group_leader_present, list: agent_usr_arr[0].to_s)])
      @account.remove_feature(:secret_groups)
    end
    it "remove the only group leader from the group with approvals via leaders" do
      enable_resticted_groups_with_approvals
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      test_group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, approval_required: true, restricted: true, agent_list: agent_usr_arr, leader_list: ([agent_usr_arr[0]]))
      put(:update, params: construct_params({ id: test_group.id }, members: agent_usr_arr, leaders: ([agent_usr_arr[1]]))[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("leaders", :only_group_leader_present, list: agent_usr_arr[0].to_s)])
      @account.remove_feature(:secret_groups)
    end
    it "remove the only group leader from the group with approvals via only leaders" do
      enable_resticted_groups_with_approvals
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      test_group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, approval_required: true, restricted: true, agent_list: agent_usr_arr, leader_list: ([agent_usr_arr[0]]))
      put(:update, params: construct_params({ id: test_group.id }, leaders: ([agent_usr_arr[1]]))[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("leaders", :only_group_leader_present, list: agent_usr_arr[0].to_s)])
      @account.remove_feature(:secret_groups)
    end
    it "remove the only group leader from the group with approvals via members" do
      enable_resticted_groups_with_approvals
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      test_group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, approval_required: true, restricted: true, agent_list: agent_usr_arr, leader_list: ([agent_usr_arr[0]]))
      put(:update, params: construct_params({ id: test_group.id }, members: ([agent_usr_arr[1]]), leaders: ([agent_usr_arr[1]]))[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("leaders", :only_group_leader_present, list: agent_usr_arr[0].to_s)])
      @account.remove_feature(:secret_groups)
    end
    it "remove existing leader and new leader to group" do
      @account.add_feature(:secret_groups)
      agent1 = add_test_agent(@account, role: Role.find_by(name: "IT Agent").id)
      agent2 = add_test_agent(@account, role: Role.find_by(name: "IT Agent").id)
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, restricted: true, agent_list: ([agent1.id, agent2.id]), leader_list: ([agent1.id]))
      put(:update, params: construct_params({ id: group.id }, leaders: ([agent2.id]))[:params])
      group.reload
      assert_response(200)
      response_data = JSON.parse(response.body)
      response_data["group"]["leaders"].each do |item|
        assert_includes([agent2.id], item)
      end
      response_data["group"]["leaders"].each do |item|
        expect([agent1.id]).to_not include(item)
      end
      match_json(group_pattern(group))
      @account.remove_feature(:secret_groups)
    end
    it "remove existing members and new member and leader to a group" do
      @account.add_feature(:secret_groups)
      existing_leader = add_test_agent(@account, role: Role.find_by(name: "IT Agent").id)
      new_leader = add_test_agent(@account, role: Role.find_by(name: "IT Agent").id)
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, restricted: true, agent_list: [existing_leader.id, new_leader.id], leader_list: [existing_leader.id])
      put(:update, params: construct_params({ id: group.id }, leaders: [new_leader.id])[:params])
      group.reload
      assert_response(200)
      response_data = JSON.parse(response.body)
      response_data["group"]["leaders"].each do |item|
        assert_includes([new_leader.id], item)
      end
      response_data["group"]["leaders"].each do |item|
        expect([existing_leader.id]).to_not include(item)
      end
      @account.remove_feature(:secret_groups)
    end
    it "grant leader permission to approvals enabled group" do
      enable_resticted_groups_with_approvals
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, approval_required: true, restricted: true, agent_list: agent_usr_arr, leader_list: ([agent_usr_arr[0]]))
      put(:update, params: construct_params({ id: group.id }, members: agent_usr_arr, leaders: agent_usr_arr)[:params])
      assert_response(202)
      pending_leader_approval = group.approval_module_mappings.requested.agent_actions.select(&:grant_leader?).map(&:actionable_data)
      expect([agent_usr_arr[1]]).to(eq(pending_leader_approval))
      remove_resticted_groups_with_approvals
    end
    it "should not cancel grant leader if awaiting grant leader is present" do
      enable_resticted_groups_with_approvals
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      test_group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, approval_required: true, restricted: true, agent_list: agent_usr_arr, leader_list: ([agent_usr_arr[0]]))
      test_approval_mapping = create_approval_mapping_with_approvals(test_group, actionable_data: agent_usr_arr[1], actionable_method: :grant_leader_permission)
      put(:update, params: construct_params({ id: test_group.id }, members: agent_usr_arr, leaders: agent_usr_arr)[:params])
      assert_response(200)
      test_approval_mapping.reload
      expect(true).to(eq(test_approval_mapping.requested?))
      expect([Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]]).to(eq(test_approval_mapping.approvals.map(&:approval_status).uniq))
    end
    it "cancel grant leader permission to approvals enabled group" do
      enable_resticted_groups_with_approvals
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      test_group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, approval_required: true, restricted: true, agent_list: agent_usr_arr, leader_list: ([agent_usr_arr[0]]))
      test_approval_mapping = create_approval_mapping_with_approvals(test_group, actionable_data: agent_usr_arr[1], actionable_method: :grant_leader_permission)
      put(:update, params: construct_params({ id: test_group.id }, members: agent_usr_arr, leaders: ([agent_usr_arr[0]]))[:params])
      assert_response(200)
      test_group.reload
      test_approval_mapping.reload
      expect([agent_usr_arr[0]]).to(eq(test_group.leaders.map(&:id)))
      expect(true).to(eq(test_approval_mapping.cancelled?))
      expect([Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]]).to(eq(test_approval_mapping.approvals.map(&:approval_status).uniq))
    end
    it "add observer and add existing member as leader" do
      @account.add_feature(:secret_groups)
      existing_member = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
      existing_leader = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
      new_observer = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, restricted: true, agent_list: [existing_member.id, existing_leader.id], leader_list: [existing_leader.id])
      put(:update, params: construct_params({ id: group.id }, observers: [new_observer.id], leaders: [existing_member.id])[:params])
      group.reload
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response_data = JSON.parse(response.body)
      response_data['group']['leaders'].each do |item|
        expect(item).to be_in([existing_member.id])
      end
      response_data['group']['observers'].each do |item|
        expect(item).to be_in([new_observer.id])
      end
      @account.remove_feature(:secret_groups)
    end
    it "create secret group approval with invalid value" do
      @account.add_feature(:secret_groups)
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, restricted: true, members: agent_usr_arr, leaders: ([agent_usr_arr[0]]), approval_required: 123)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("approval_required", :datatype_mismatch, expected_data_type: "Boolean", prepend_msg: :input_received, given_data_type: (Integer))])
      @account.remove_feature(:secret_groups)
    end
    it "create non restricted group with approval required" do
      @account.add_feature(:secret_groups)
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, members: agent_usr_arr, approval_required: true)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("approval_required", :approval_required_not_allowed)])
      @account.remove_feature(:secret_groups)
    end
    it "update secret group approval with invalid value" do
      @account.add_feature(:secret_groups)
      group = create_group(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      post(:update, params: construct_params({ id: group.id }, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, restricted: true, members: agent_usr_arr, leaders: ([agent_usr_arr[0]]), approval_required: 123)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("approval_required", :datatype_mismatch, expected_data_type: "Boolean", prepend_msg: :input_received, given_data_type: (Integer))])
      @account.remove_feature(:secret_groups)
    end
    it "update non restricted group with approval required" do
      @account.add_feature(:secret_groups)
      group = create_group(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
      agent_usr_arr = @account.technicians.sample(2).map(&:id)
      post(:create, params: construct_params({ id: group.id }, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, members: agent_usr_arr, approval_required: true)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern("approval_required", :approval_required_not_allowed)])
      @account.remove_feature(:secret_groups)
    end
    it "all groups with schedule id" do
      @account.features.oncall_scheduling.create
      @account.reload
      get(:all_groups, params: controller_params[:params])
      response_data = JSON.parse(response.body)
      assert_response(200)
      expect(response_data["groups"][0].key?("ocs_schedule_id")).to(eq(true))
      expect(@account.groups.size).to(eq(response_data["groups"].size))
      @account.features.oncall_scheduling.destroy!
    end
    it "agents with details" do
      group = @account.groups.first
      get(:agents_with_details, params: construct_params(id: group.id)[:params])
      response_data = JSON.parse(response.body)
      expect(group.agents.size).to(eq(response_data["agents"].size))
      assert_response(200)
    end
    it "agents" do
      group = @account.groups.first
      get(:agents, params: construct_params(id: group.id)[:params])
      response_data = JSON.parse(response.body)
      expect(group.agents.size).to(eq(response_data.size))
      assert_response(200)
    end
    it "autocomplete" do
      groups = @account.groups.where("name like '%c%'")
      get(:autocomplete, params: construct_params(q: "c")[:params])
      response_data = JSON.parse(response.body)
      expect(groups.size).to(eq(response_data["groups"].size))
      assert_response(200)
    end
    it "autocomplete esm enabled" do
      begin
        (test_workspace = Workspace.primary_workspace
        get(:autocomplete, params: construct_params(q: "c", workspace_id: (test_workspace&.display_id))[:params])
        response_data = JSON.parse(response.body)
        expect(response_data['groups']).to be_present
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" })
      ensure
      end
    end
    it "autocomplete esm enabled validation failed" do
      begin
        (ws_id = rand((500..1000))
        get(:autocomplete, params: construct_params(q: "c", workspace_id: ws_id )[:params])
        response_data = JSON.parse(response.body)
        expect("Validation failed").to(eq(response_data["description"]))
        assert_response(400))
      ensure
      end
    end
    it "esm group create when workspace id given" do
      begin
        (workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:it])
        name = Faker::Lorem.characters(number: 10)
        post(:create, params: construct_params({}, name: name, description: Faker::Lorem.paragraph, workspace_id: workspace.display_id)[:params])
        assert_response(201)
        group = Group.find_by(name: name)
        expect(group.workspace_id).to(eq(workspace.display_id)))
      ensure
      end
    end
    it "esm group create when workspace id not given set primary ws" do
      begin
        (
        name = Faker::Lorem.characters(number: 10)
        post(:create, params: construct_params({}, name: name, description: Faker::Lorem.paragraph)[:params])
        assert_response(201)
        group = Group.find_by(name: name)
        primary_workspace = Workspace.primary_workspace
        expect(group.workspace_id).to(eq(primary_workspace.display_id)))
      ensure
      end
    end
    it "esm group create when workspace id not given and member added" do
      begin
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow(Workspace).to(receive(:primary_workspace_display_id).and_return(Workspace.current.display_id))
        primary_workspace = Workspace.primary_workspace
        name = Faker::Lorem.characters(number: 10)
        ag_usr1 = add_test_esm_agent(@account, workspace_info: ([{ workspace_id: primary_workspace.display_id, observer_of: ([]), member_of: ([]), roles: ([{ role_id: Role.find_by(name: "IT Agent").id, scope: 0, group_id: ([]) }]) }]))
        post(:create, params: construct_params({}, name: name, description: Faker::Lorem.paragraph, members: ([ag_usr1.id]))[:params])
        assert_response(201)
        group = Group.find_by(name: name)
        expect(group.workspace_id).to(eq(primary_workspace.display_id))
        response_data = JSON.parse(response.body)
        response_data["group"]["members"].each do |item|
          assert_includes([ag_usr1.id], item)
        end
      ensure
      end
    end
    it "esm group create when wrong workspace id given" do
      begin
        (name = Faker::Lorem.characters(number: 10)
        random_workspace_id = rand((50..100))
        post(:create, params: construct_params({}, name: name, description: Faker::Lorem.paragraph, workspace_id: random_workspace_id )[:params])
        assert_response(400)
        match_json([bad_request_error_pattern("workspace_id", :invalid_group_workspace_id, id: random_workspace_id)]))
      ensure
      end
    end
    it "esm group create when global workspace id given" do
      begin
        (workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
        name = Faker::Lorem.characters(number: 10)
        post(:create, params: construct_params({}, name: name, description: Faker::Lorem.paragraph, workspace_id: workspace.display_id)[:params])
        assert_response(400)
        response = {}
        response[:description] = "Validation failed"
        response[:errors] = [bad_request_error_pattern("workspace_id", :invalid_group_workspace_id, id: workspace.display_id)]
        match_json(response))
      ensure
      end
    end
    it "esm group create with valid business id" do
      begin
        (workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:it])
        name = Faker::Lorem.characters(number: 10)
        businesss_calendar = create_business_calendar
        businesss_calendar.workspace_id = workspace.display_id
        businesss_calendar.save(validate: false)
        post(:create, params: construct_params({}, name: name, description: Faker::Lorem.paragraph, workspace_id: workspace.display_id, business_hours_id: businesss_calendar.id)[:params])
        assert_response(201)
        group = Group.find_by(name: name)
        expect(group.workspace_id).to(eq(workspace.display_id))
        expect(group.business_calendar.id).to(eq(businesss_calendar.id)))
      ensure
      end
    end
    it "esm group create with invalid business id" do
      begin
        (workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:it])
        name = Faker::Lorem.characters(number: 10)
        businesss_calendar_id = rand((50..100))
        post(:create, params: construct_params({}, name: name, description: Faker::Lorem.paragraph, workspace_id: workspace.display_id, business_hours_id: businesss_calendar_id)[:params])
        assert_response(400)
        response = {}
        response[:description] = "Validation failed"
        response[:errors] = [bad_request_error_pattern("business_hours_id", :invalid_business_hours_id, bh_id: businesss_calendar_id, ws_id: workspace.display_id)]
        match_json(response))
      ensure
      end
    end
    it "esm group update when workspace id given" do
      begin
        (workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:it])
        name = Faker::Lorem.characters(number: 10)
        description = "description changed"
        group = create_group(@account, name: name, description: Faker::Lorem.paragraph, workspace_id: workspace.display_id)
        put(:update, params: construct_params({ id: group.id }, description: description, workspace_id: workspace.display_id)[:params])
        assert_response(200)
        group.reload
        expect(group.workspace_id).to(eq(workspace.display_id))
        expect(description).to(eq(group.description)))
      ensure
      end
    end
    it "esm group update while invalid user id given" do
      begin
        (put(:update, params: construct_params(id: rand((5000..10000)))[:params])
        assert_response(404))
      ensure
      end
    end
    it "esm group update when workspace id not given" do
      begin
        (workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:it])
        name = Faker::Lorem.characters(number: 10)
        description = "description changed"
        group = create_group(@account, name: name, description: Faker::Lorem.paragraph, workspace_id: workspace.display_id)
        put(:update, params: construct_params({ id: group.id }, description: description)[:params])
        assert_response(200)
        group.reload
        expect(group.workspace_id).to(eq(workspace.display_id))
        expect(description).to(eq(group.description)))
      ensure
      end
    end
    it "esm group update when non exist workspace id given" do
      workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:it])
      name = Faker::Lorem.characters(number: 10)
      description = "description changed"
      random_workspace_id = Faker::Number.number(digits: 3).to_i
      group = create_group(@account, name: name, description: Faker::Lorem.paragraph, workspace_id: workspace.display_id)
      put(:update, params: construct_params({ id: group.id }, description: description, workspace_id: random_workspace_id)[:params])
      expect(response).to have_http_status(:bad_request)
      match_json([bad_request_error_pattern("workspace_id", :invalid_group_workspace_id_param, group_id: group.id, ws_id: random_workspace_id)])
    end
    it "esm group update when global workspace id given" do
      workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:it])
      global_workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      name = Faker::Lorem.characters(number: 10)
      description = "description changed"
      group = create_group(@account, name: name, description: Faker::Lorem.paragraph, workspace_id: workspace.display_id)
      put(:update, params: construct_params({ id: group.id }, description: description, workspace_id: global_workspace.display_id)[:params])
      expect(response).to have_http_status(:bad_request)
      match_json([bad_request_error_pattern("workspace_id", :invalid_group_workspace_id_param, group_id: group.id, ws_id: global_workspace.display_id)])
    end
    it "esm group update invalid on different workspace id given" do
      begin
        workspace = create_workspace(template_type: Workspace::TEMPLATE_TYPE[:hr])
        name = Faker::Lorem.characters(number: 10)
        description = "description changed"
        new_workspace = create_workspace(template_type: Workspace::TEMPLATE_TYPE[:hr])
        group = create_group(@account, name: name, description: Faker::Lorem.paragraph, workspace_id: workspace.display_id)
        put(:update, params: construct_params({ id: group.id }, description: description, workspace_id: new_workspace.display_id)[:params])
        expect(response).to have_http_status(:bad_request)
      ensure
        workspace&.destroy
        new_workspace&.destroy
      end
    end
    it "esm group index with no workspace id" do
      begin
        workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:it])
        name = Faker::Lorem.characters(number: 10)
        create_group(@account, name: name, description: Faker::Lorem.paragraph, workspace_id: workspace.display_id)
        get(:index, params: controller_params[:params])
        assert_response(200)
        expect(JSON.parse(response.body)['groups'].map { |group| group['workspace_id'] }.include?(workspace.display_id)).to(eq(true))
      ensure
      end
    end
    it 'esm group index with no workspace id, should not fetch non primary ws groups' do
      begin
        (allow_any_instance_of(Account).to receive(:list_all_groups_api_v2_response_change?).and_return(true)
        new_workspace = create_workspace(template_type: Workspace::TEMPLATE_TYPE[:hr])
        name = Faker::Lorem.characters(number: 10)
        create_group(@account, name: name, description: Faker::Lorem.paragraph, workspace_id: new_workspace.display_id)
        get(:index, params: controller_params[:params])
        assert_response(200)
        expect(JSON.parse(response.body)['groups'].map { |group| group['workspace_id'] }.include?(new_workspace.display_id)).to(eq(false)))
      ensure
      end
    end
    it 'esm group index with workspace id given, should fetch ws groups' do
      allow_any_instance_of(Account).to receive(:list_all_groups_api_v2_response_change?).and_return(true)
      new_workspace = create_workspace(template_type: Workspace::TEMPLATE_TYPE[:hr])
      name = Faker::Lorem.characters(number: 10)
      create_group(@account, name: name, description: Faker::Lorem.paragraph, workspace_id: new_workspace.display_id)
      get(:index, params: controller_params(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)[:params])
      assert_response(200)
      expect(JSON.parse(response.body)['groups'].map { |group| group['workspace_id'] }.include?(new_workspace.display_id)).to(eq(false))
    end
    it "esm group index with workspace id" do
      begin
        (workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:it])
        name = Faker::Lorem.characters(number: 10)
        create_group(@account, name: name, description: Faker::Lorem.paragraph, workspace_id: workspace.display_id)
        get(:index, params: controller_params(workspace_id: workspace.display_id)[:params])
        assert_response(200)
        expect(JSON.parse(response.body)["groups"].map { |group| group["workspace_id"] }.include?(workspace.display_id)).to(eq(true))
        expect(1).to(eq(JSON.parse(response.body)["groups"].map { |group| group["workspace_id"] }.uniq.count)))
      ensure
      end
    end
    it "esm group index with wrong workspace id" do
      begin
        name = Faker::Lorem.characters(number: 10)
        workspace_id = rand((500..1000))
        create_group(@account, name: name, description: Faker::Lorem.paragraph, workspace_id: workspace_id)
        get(:index, params: controller_params(workspace_id: rand((500..1000)))[:params])
        assert_response(400)
      ensure
      end
    end
    it "esm group show with correct workspace id" do
      begin
        (workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:it])
        name = Faker::Lorem.characters(number: 10)
        group = create_group(@account, name: name, description: Faker::Lorem.paragraph, workspace_id: workspace.display_id)
        get(:show, params: construct_params(id: group.id, workspace_id: workspace.display_id)[:params])
        assert_response(200)
        match_json(group_pattern(Group.find(group.id))))
      ensure
      end
    end
    it "esm group show without workspace id" do
      begin
        (workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:it])
        name = Faker::Lorem.characters(number: 10)
        group = create_group(@account, name: name, description: Faker::Lorem.paragraph, workspace_id: workspace.display_id)
        get(:show, params: construct_params(id: group.id)[:params])
        assert_response(200)
        match_json(group_pattern(Group.find(group.id))))
      ensure
      end
    end
    it "invalid workspace groups" do
        (get(:workspace_groups, params: construct_params(workspace_id: Faker::Number.number(digits: 5))[:params])
        expect((response.status == 200))).to be_falsey
    end
    it "index and create esm" do
      allow_any_instance_of(ApiGroupsController).to(receive(:params).and_return(groups: ({})))
      allow_any_instance_of(ApiGroupsController).to(receive(:cname).and_return(:groups))
      allow_any_instance_of(ApiGroupsController).to(receive(:current_user).and_return(Account.current.users.first))
      allow_any_instance_of(ApiGroupsController).to(receive(:current_account).and_return(Account.current))
      allow_any_instance_of(ApiGroupsController).to(receive(:user_have_manage_user_in_all_workspace?).and_return(true))
      group = Account.current.groups.new
      api_grps_con = ApiGroupsController.new
      group.workspace_id = nil
      api_grps_con.instance_variable_set("@item", group)
      api_grps_con.safe_send(:check_and_assign_workspace_id)
      group.workspace_id = Workspace.primary_workspace_display_id
      api_grps_con.instance_variable_set("@item", group)
      api_grps_con.safe_send(:check_and_assign_workspace_id)
      api_grps_con.safe_send(:check_and_assign_index_workspace_id)
    end

    context 'single workspace mode' do
      it "should create a group with leader/member/observer/escalate_to even though they aren't mapped to the workspace" do
          allow(Workspace).to receive(:single_workspace_mode).and_return(true)
          group_name = Faker::Lorem.characters(number: 10)
          agent_list = [add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id).id, add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id).id]
          post :create, params: construct_params({}, name: group_name, members: [agent_list.first], observers: [agent_list.last], escalate_to: agent_list.first)[:params]
          assert_response(201)
          group = Group.find_by(name: group_name)
          expect(group.name).to eq(group_name)
          expect(group.agents.map(&:id)).to match_array(agent_list)
          expect(group.escalate_to).to eq(agent_list.first)
      end
    end

    context 'agent groups for current user validate workspaces' do
      it 'should not show  groups if current user doesnot belong to workspace' do
        current_workspace = create_workspace(template_type: Workspace::TEMPLATE_TYPE[:hr])
        get :autocomplete, params: construct_params(q: 'c', workspace_id: current_workspace&.display_id, name: 'HR')[:params]
        assert_response 200
      end

      it 'should show groups if current user validate workspace id' do
        get :autocomplete, params: construct_params(q: 'c', workspace_id: Workspace.current.id, name: 'HR')[:params]
        assert_response 200
      end
    end

    it 'should not throw 403 error if user does not have privilege - in mobile' do
      allow_any_instance_of(ApiGroupsController).to receive(:is_native_mobile?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(:view_agents).and_return(false)
      3.times { create_group(@account, { workspace_id: Workspace.current.id }) }
      get(:index, params: controller_params[:params])
      expect(response).to have_http_status(:ok)
    end
  end

  context 'when the account mode is msp', account_mode: :msp do
    let(:workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

    describe '#index' do
      it 'returns a list of all groups ordered by name' do
        3.times { create_group(@account, { workspace_id: workspace_id }) }
        get(:index, params: controller_params[:params])
        groups = Account.current.groups.where(workspace_id: workspace_id).order(:name)
        pattern_hash = { "groups" => groups.map { |group| group_pattern_for_index(group)[:group] } }
        expect(response).to have_http_status(:ok)
        match_json(pattern_hash.ordered!)
      end

      it 'returns filtered groups based on agent membership' do
        begin
          create_group_with_agents(@account, description: Faker::Lorem.paragraph, agent_list: [@agent.id], workspace_id: workspace_id)
          stub_private_api
          get(:index, params: controller_params.merge(filter: "my_agent_groups")[:params])
          expected_ids = Account.current.groups.where(workspace_id: workspace_id).order(:name).ids
          expect(response).to have_http_status(:ok)
          expect(parsed_response["groups"].map { |group| group["id"] }).to eq(expected_ids)
        ensure
          stub_public_api
        end
      end

      it 'group with pagination enabled' do
        3.times { create_group(@account) }
        get(:index, params: controller_params(per_page: 1, page: 1)[:params])
        expect(response).to have_http_status(:ok)
        expect(parsed_response.count).to eq(1)
      end

      # it 'ensures all fetched groups belong to the specified workspace' do
      #   create_group(@account, description: Faker::Lorem.paragraph, workspace_id: workspace_id)
      #   get(:index, params: controller_params(workspace_id: workspace_id)[:params])
      #   expect(response).to have_http_status(:ok)
      #   expect(parsed_response["groups"].size).to eq(1)
      #   expect(parsed_response["groups"][0]["workspace_id"]).to eq(workspace_id)
      # end

      it 'returns error when workspace_id is invalid' do
        ws_id = Faker::Number.number(digits: 3).to_i
        create_group(@account, description: Faker::Lorem.paragraph, workspace_id: workspace_id)
        get(:index, params: controller_params(workspace_id: ws_id)[:params])
        expect(response).to have_http_status(:bad_request)
        match_json([bad_request_error_pattern("workspace_id", :invalid_id, id: ws_id)])
      end

      context 'when agent_assignability feature is disabled' do
        before do
          allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
          create_group_with_agents(@account, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, restricted: true, leader_list: [@agent.id], agent_list: [@agent.id], observer_list: [@agent.id] })
        end

        it 'skips setting observers attribute for the group' do
          get :index, params: controller_params[:params]
          expect(parsed_response['groups'].first['observers']).to be_nil
        end
      end
    end

    describe '#create' do
      let(:ag_usr1) { add_test_agent(@account, role: Role.find_by(name: "IT Agent").id) }
      let(:ag_usr2) { add_test_agent(@account, role: Role.find_by(name: "IT Agent").id) }
      let(:ag_usr3) { add_test_agent(@account, role: Role.find_by(name: "IT Agent").id) }

      it 'creates a group successfully' do
        post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph)[:params])
        expect(response).to have_http_status(:created)
        match_json(group_pattern(Group.last))
      end

      it 'create group with empty description' do
        post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: "")[:params])
        expect(response).to have_http_status(:created)
        match_json(group_pattern(Group.last))
      end

      it 'create group with existing name' do
        existing_group = create_group(@account)
        post(:create, params: construct_params({}, name: existing_group.name, description: Faker::Lorem.paragraph)[:params])
        expect(response).to have_http_status(:conflict)
        match_json([bad_request_error_pattern("name", :"has already been taken")])
      end

      it 'create group with all fields' do
        post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.sentence(word_count: 2), unassigned_for: "30m", auto_ticket_assign: true)[:params])
        expect(response).to have_http_status(:created)
        match_json(group_pattern(Group.last))
      end

      context 'when group name is not given' do
        it 'renders error' do
          post(:create, params: construct_params({}, name: "", description: Faker::Lorem.paragraph)[:params])
          expect(response).to have_http_status(:bad_request)
          match_json([bad_request_error_pattern("name", :blank)])
        end
      end

      it 'create group with invalid fields' do
        post(:create, params: construct_params({}, id: Faker::Number.number(digits: 3).to_i, name: "TestGroups1", description: Faker::Lorem.paragraph)[:params])
        expect(response).to have_http_status(:bad_request)
        match_json([bad_request_error_pattern("id", :invalid_field)])
      end

      it 'create group with members' do
        post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, members: ([ag_usr1.id, ag_usr2.id, ag_usr3.id]), agent_ids: ([ag_usr1.id, ag_usr2.id, ag_usr3.id]))[:params])
        expect(response).to have_http_status(:created)
        expect(parsed_response["group"]["members"]).to include(ag_usr1.id, ag_usr2.id, ag_usr3.id)
        expect(parsed_response["group"]["agent_ids"]).to include(ag_usr1.id, ag_usr2.id, ag_usr3.id)
        match_json(group_pattern(Group.last))
      end

      it 'create group with observers' do
        @account.add_feature(:agent_assignability)
        agent_usr_arr = @account.technicians.map(&:id)
        post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, observers: agent_usr_arr)[:params])
        expect(response).to have_http_status(:created)
        expect(parsed_response["group"]["observers"]).to eq(agent_usr_arr)
        match_json(group_pattern(Group.last))
      ensure
        @account.remove_feature(:agent_assignability)
      end

      it 'create group with observers and members' do
        @account.add_feature(:agent_assignability)
        agent_usr_arr = @account.technicians.map(&:id)
        member_arr, observer_arr = agent_usr_arr.partition.with_index { |_, index| (index > 0) }
        post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, members: member_arr, observers: observer_arr)[:params])
        expect(response).to have_http_status(:created)
        expect(parsed_response["group"]["observers"]).to eq(observer_arr)
        expect(parsed_response["group"]["members"]).to eq(member_arr)
        expect(parsed_response["group"]["agent_ids"]).to eq(member_arr)
        match_json(group_pattern(Group.last))
      ensure
        @account.remove_feature(:agent_assignability)
      end

      it 'create secret group' do
        @account.add_feature(:secret_groups)
        @account.clear_account_features_cache
        agent_usr_arr = @account.technicians.map(&:id)
        post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, restricted: true, members: agent_usr_arr, leaders: ([agent_usr_arr[0]]))[:params])
        expect(response).to have_http_status(:created)
        match_json(group_pattern(Group.last))
      ensure
        @account.remove_feature(:secret_groups)
      end

      it 'member addition approval on create' do
        @account.features.secret_groups.create
        @account.clear_account_features_cache
        member_agent = add_test_agent(@account)
        group_name = Faker::Name.name
        post(:create, params: construct_params({}, restricted: true, approval_required: true, name: group_name, description: Faker::Lorem.paragraph, members: ([@agent.id, member_agent.id]), leaders: ([@agent.id]))[:params])
        created_group = @account.groups.find_by(name: group_name)
        group_agents = created_group.agents.map(&:id)
        approval_mapping = created_group.approval_module_mappings.find_by(actionable_data: member_agent.id)
        approval_entries = approval_mapping.approvals
        expect(group_agents).to include(@agent.id)
        expect(group_agents).not_to include(member_agent.id)
        expect(approval_entries.count).to eq(created_group.leaders.count)
        expect(approval_mapping).not_to be_nil
        @account.remove_feature(:secret_groups)
      end

      it 'create group with invalid agent list' do
        post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 5), description: Faker::Lorem.paragraph, agent_ids: ([Faker::Lorem.paragraph]))[:params])
        expect(response).to have_http_status(:bad_request)
        match_json([bad_request_error_pattern_with_nested_field("agent_ids", [0], :datatype_mismatch, expected_data_type: :"Positive Integer")])
      end

      it 'create group with deleted or invalid agent id' do
        agent_id = Faker::Number.number(digits: 3).to_i
        post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 5), description: Faker::Lorem.paragraph, agent_ids: ([agent_id]))[:params])
        expect(response).to have_http_status(:bad_request)
        match_json([bad_request_error_pattern("agent_ids", :invalid_list, list: agent_id.to_s)])
      end

      it 'create with invalid boolean value' do
        post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 5), description: Faker::Lorem.paragraph, auto_ticket_assign: Faker::Number.number(digits: 3).to_i)[:params])
        expect(response).to have_http_status(:bad_request)
        match_json([bad_request_error_pattern("auto_ticket_assign", :datatype_mismatch, expected_data_type: "Boolean", prepend_msg: :input_received, given_data_type: (Integer))])
      end

      it 'create group with ocs schedule id' do
        post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 7), ocs_schedule_id: Faker::Number.number(digits: 3).to_i)[:params])
        expect(response).to have_http_status(:bad_request)
        match_json([bad_request_error_pattern("ocs_schedule_id", :invalid_field)])
      end

      context 'invalid agent ids is passed' do
        it 'returns bad request' do
          post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, agent_ids: ([""]))[:params])
          expect(response).to have_http_status(:bad_request)
          match_json([bad_request_error_pattern_with_nested_field("agent_ids", [0], :datatype_mismatch, expected_data_type: :"Positive Integer")])
        end
      end

      it 'invalid member observer combo create' do
        @account.add_feature(:agent_assignability)
        agent_usr_arr = @account.technicians.map(&:id)
        post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, members: agent_usr_arr, observers: agent_usr_arr)[:params])
        expect(response).to have_http_status(:bad_request)
        match_json([bad_request_error_pattern("members", :invalid_member_observer, list: agent_usr_arr.join(", "))])
      ensure
        @account.remove_feature(:agent_assignability)
      end

      it 'create secret group' do
        @account.add_feature(:secret_groups)
        @account.clear_account_features_cache
        agent_usr_arr = @account.technicians.map(&:id)
        post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, restricted: true, members: agent_usr_arr, leaders: ([agent_usr_arr[0]]))[:params])
        expect(response).to have_http_status(:created)
        match_json(group_pattern(Group.last))
      ensure
        @account.remove_feature(:secret_groups)
      end

      it 'create secret group with approval' do
        @account.add_feature(:secret_groups)
        @account.clear_account_features_cache
        agent_usr_arr = @account.technicians.map(&:id)
        post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, restricted: true, members: agent_usr_arr, leaders: ([agent_usr_arr[0]]), approval_required: true)[:params])
        expect(response).to have_http_status(:created)
        match_json(group_pattern(Group.last))
      ensure
        @account.remove_feature(:secret_groups)
      end

      context 'when workspace id passed' do
        it 'returns agent group' do
          name = Faker::Lorem.characters(number: 10)
          post(:create, params: construct_params({}, name: name, description: Faker::Lorem.paragraph, workspace_id: workspace_id)[:params])
          expect(response).to have_http_status(:created)
          group = Group.find_by(name: name)
          expect(group.workspace_id).to eq(workspace_id)
        end
      end

      context 'when workspace id not passed' do
        it 'set global ws and returns agent group' do
          name = Faker::Lorem.characters(number: 10)
          post(:create, params: construct_params({}, name: name, description: Faker::Lorem.paragraph)[:params])
          expect(response).to have_http_status(:created)
          group = Group.find_by(name: name)
          expect(group.workspace_id).to eq(workspace_id)
        end
      end

      context 'when workspace id given and member added' do
        it 'when member added' do
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          name = Faker::Lorem.characters(number: 10)
          ag_usr1 = add_test_esm_agent(@account, workspace_info: ([{ workspace_id: workspace_id, observer_of: ([]), member_of: ([]), roles: ([{ role_id: Role.find_by(name: "IT Agent").id, scope: 0, group_id: ([]) }]) }]))
          post(:create, params: construct_params({}, name: name, description: Faker::Lorem.paragraph, members: ([ag_usr1.id]))[:params])
          expect(response).to have_http_status(:created)
          group = Group.find_by(name: name)
          expect(group.workspace_id).to(eq(workspace_id))
          expect(parsed_response["group"]["members"]).to include(ag_usr1.id)
        end
      end

      context 'when invalid workspace_id is passed' do
        it 'returns bad request' do
          random_workspace_id = Faker::Number.number(digits: 3).to_i
          post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, workspace_id: random_workspace_id )[:params])
          expect(response).to have_http_status(:bad_request)
          match_json([bad_request_error_pattern("workspace_id", :invalid_group_workspace_id, id: random_workspace_id)])
        end
      end

      context 'when primary workspace_id is passed' do
        it 'returns bad request' do
          post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)[:params])
          expect(response).to have_http_status(:bad_request)
          match_json([bad_request_error_pattern("workspace_id", :invalid_group_workspace_id, id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)])
        end
      end

      context 'when valid business_id is passed' do
        it 'return agent group' do
          name = Faker::Lorem.characters(number: 10)
          businesss_calendar = create_business_calendar(account: @account, workspace_id: workspace_id)
          post(:create, params: construct_params({}, name: name, description: Faker::Lorem.paragraph, workspace_id: workspace_id, business_hours_id: businesss_calendar.id)[:params])
          expect(response).to have_http_status(:created)
          group = Group.find_by(name: name)
          expect(group.workspace_id).to eq(workspace_id)
          expect(group.business_calendar.id).to(eq(businesss_calendar.id))
        end
      end

      context 'when invalid business_id is passed' do
        it 'returns bad request' do
          name = Faker::Lorem.characters(number: 10)
          businesss_calendar_id = Faker::Number.number(digits: 3).to_i
          post(:create, params: construct_params({}, name: name, description: Faker::Lorem.paragraph, workspace_id: workspace_id, business_hours_id: businesss_calendar_id)[:params])
          expect(response).to have_http_status(:bad_request)
          match_json([bad_request_error_pattern("business_hours_id", :invalid_business_hours_id, bh_id: businesss_calendar_id, ws_id: workspace_id)])
        end
      end
    end

    describe '#show' do
      it 'show group' do
        group = create_group(@account, workspace_id: workspace_id)
        get(:show, params: construct_params(id: group.id)[:params])
        expect(response).to have_http_status(:ok)
        match_json(group_pattern(Group.find(group.id)))
      end

      it 'handle show request for missing group' do
        nonexistent_group_id = Group.maximum(:id).to_i + 1
        get(:show, params: construct_params(id: nonexistent_group_id)[:params])
        expect(response).to have_http_status(:not_found)
      end

      it 'handle show request for invalid group id' do
        get(:show, params: construct_params(id: Faker::Name.name)[:params])
        expect(response).to have_http_status(:not_found)
      end

      it 'show group with round robin disabled' do
        allow_any_instance_of(Account).to receive(:features?).and_return(false)
        group = create_group(@account)
        get(:show, params: construct_params(id: group.id)[:params])
        expect(response).to have_http_status(:ok)
        match_json(group_pattern_without_assingn_type(Group.find(group.id)))
      end

      it 'show group with members and observers' do
        @account.add_feature(:agent_assignability)
        agent_usr_arr = @account.technicians.map(&:id)
        observer_arr = agent_usr_arr.partition.with_index { |_, index| (index > 0) }
        group = create_group_with_agents(@account, workspace_id: workspace_id, agent_list: agent_usr_arr, observer_list: observer_arr)
        get(:show, params: construct_params(id: group.id)[:params])
        expect(response).to have_http_status(:ok)
        match_json(group_pattern(Group.find(group.id)))
      ensure
        @account.remove_feature(:agent_assignability)
      end

      it 'return agent group without workspace_id' do
        group = create_group(@account, workspace_id: workspace_id)
        get(:show, params: construct_params(id: group.id)[:params])
        expect(response).to have_http_status(:ok)
        match_json(group_pattern(Group.find(group.id)))
      end
    end

    describe '#update' do
      let(:group) { create_group(@account, workspace_id: workspace_id, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph) }

      it 'update group with valid params' do
        put(:update, params: construct_params({ id: group.id }, unassigned_for: "30m", auto_ticket_assign: true)[:params])
        expect(response).to have_http_status(:ok)
        match_json(group_pattern({ unassigned_for: "30m", auto_ticket_assign: 1 }, group.reload))
      end

      it 'update group with blank name' do
        put(:update, params: construct_params({ id: group.id }, name: "")[:params])
        expect(response).to have_http_status(:bad_request)
        match_json([bad_request_error_pattern("name", :blank)])
      end

      it 'return error with invalid workspace_id' do
        put(:update, params: construct_params({ id: group.id }, workspace_id: Workspace.primary_workspace.display_id)[:params])
        expect(response).to have_http_status(:bad_request)
        match_json([bad_request_error_pattern("workspace_id", :invalid_group_workspace_id_param, group_id: group.id, ws_id: Workspace.primary_workspace.display_id)])
      end

      it 'return error with ocs schedule id' do
        put(:update, params: construct_params({ id: group.id }, ocs_schedule_id: Faker::Number.number(digits: 3).to_i)[:params])
        expect(response).to have_http_status(:bad_request)
        match_json([bad_request_error_pattern("ocs_schedule_id", :invalid_field)])
      end

      it 'return error with invalid field values' do
        put(:update, params: construct_params({ id: group.id }, escalate_to: Faker::Lorem.characters(number: 5), unassigned_for: Faker::Lorem.characters(number: 5), name: Faker::Lorem.characters(number: 300), description: Faker::Lorem.paragraph, auto_ticket_assign: Faker::Lorem.characters(number: 5), business_hours_id: Faker::Lorem.characters(number: 5))[:params])
        expect(response).to have_http_status(:bad_request)
        match_json([bad_request_error_pattern("escalate_to", :datatype_mismatch, expected_data_type: "Positive Integer", prepend_msg: :input_received, given_data_type: (String)), bad_request_error_pattern("business_hours_id", :datatype_mismatch, expected_data_type: "Positive Integer", prepend_msg: :input_received, given_data_type: (String)), bad_request_error_pattern("unassigned_for", :not_included, list: "15m,30m,1h,2h,4h,8h,12h,1d,2d,3d"), bad_request_error_pattern("name", :"Has 300 characters, it can have maximum of 255 characters"), bad_request_error_pattern("auto_ticket_assign", :datatype_mismatch, expected_data_type: "Boolean", prepend_msg: :input_received, given_data_type: (String))])
      end

      it 'return error with deleted or invalid agent id' do
        agent_id = Faker::Number.number(digits: 3).to_i
        post(:update, params: construct_params({ id: group.id }, escalate_to: Faker::Number.number(digits: 3).to_i, agent_ids: ([agent_id]))[:params])
        expect(response).to have_http_status(:bad_request)
        match_json([bad_request_error_pattern("agent_ids", :invalid_list, list: agent_id.to_s), bad_request_error_pattern("escalate_to", :absent_in_db, resource: :agent, attribute: :escalate_to)])
      end

      it 'update group with valid business hours id' do
        business_hours_id = create_business_calendar(account: @account, workspace_id: workspace_id)
        post(:update, params: construct_params({ id: group.id }, business_hours_id: business_hours_id.id)[:params])
        expect(response).to have_http_status(:ok)
      end

      it 'return error with invalid workspace_id' do
        business_hours_id = create_business_calendar(account: @account, workspace_id: Workspace.primary_workspace.display_id)
        post(:update, params: construct_params({ id: group.id }, business_hours_id: business_hours_id.id)[:params])
        expect(response).to have_http_status(:bad_request)
        match_json([bad_request_error_pattern("business_hours_id", :invalid_business_hours_id, bh_id: business_hours_id.id, ws_id: workspace_id)])
      end

      it 'update group valid with trailing spaces' do
        put(:update, params: construct_params({ id: group.id }, name: (Faker::Lorem.characters(number: 20) + white_space))[:params])
        expect(response).to have_http_status(:ok)
        match_json(group_pattern({}, group.reload))
      end

      it 'update group with invalid id' do
        nonexistent_group_id = Group.maximum(:id).to_i + 1
        put(:update, params: construct_params({ id: nonexistent_group_id }, description: Faker::Lorem.paragraph)[:params])
        expect(response).to have_http_status(:not_found)
      end

      it 'update agents of group' do
        agent1 = add_test_agent(@account, { workspace_info: [{ workspace_id: workspace_id }]})
        put(:update, params: construct_params({ id: group.id }, agent_ids: ([agent1.id]))[:params])
        expect(response).to have_http_status(:ok)
        match_json(group_pattern({ agent_ids: ([agent1.id]) }, group.reload))
      end

      it 'delete existing agents while update' do
        agent1 = add_test_agent(@account, { workspace_info: [{ workspace_id: workspace_id }]})
        group = create_group_with_agents(@account, workspace_id: workspace_id, agent_ids: ([agent1.id]), name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
        put(:update, params: construct_params({ id: group.id })[:params])
        expect(response).to have_http_status(:bad_request)
      end

      it 'update auto ticket assign with round robin disabled' do
        @account.remove_feature(:round_robin)
        group = create_group_with_agents(@account, workspace_id: workspace_id, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
        put(:update, params: construct_params({ id: group.id }, auto_ticket_assign: true)[:params])
        expect(response).to have_http_status(:bad_request)
        match_json([bad_request_error_pattern("auto_ticket_assign", :invalid_field)])
      ensure
        @account.add_feature(:round_robin)
      end

      context 'when agent_ids is empty' do
        it 'destroy all agents in a group' do
          @account.add_feature(:round_robin)
          @account.clear_account_features_cache
          agent1 = add_test_agent(@account, { workspace_info: [{ workspace_id: workspace_id }]})
          group = create_group_with_agents(@account, workspace_id: workspace_id, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_ids: ([agent1.id]))
          put(:update, params: construct_params({ id: group.id }, agent_ids: ([]))[:params])
          expect(response).to have_http_status(:ok)
          match_json(group_pattern({ agent_ids: ([]), members: ([]) }, group.reload))
        ensure
          @account.remove_feature(:round_robin)
        end
      end

      it 'delete existing members while update' do
        agent_usr_arr = @account.technicians.map(&:id)
        final_agent_usr = agent_usr_arr.first
        group = create_group_with_agents(@account, workspace_id: workspace_id, agent_list: agent_usr_arr, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
        put(:update, params: construct_params({ id: group.id }, members: ([final_agent_usr]))[:params])
        expect(response).to have_http_status(:ok)
        match_json(group_pattern({ members: ([final_agent_usr]) }, group.reload))
      end

      it 'destroy all members in a group' do
        agent_usr_arr = @account.technicians.map(&:id)
        group = create_group_with_agents(@account, workspace_id: workspace_id, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: agent_usr_arr)
        put(:update, params: construct_params({ id: group.id }, members: ([]))[:params])
        expect(response).to have_http_status(:ok)
        match_json(group_pattern({ members: ([]), agent_ids: ([]) }, group.reload))
      end

      it 'delete existing observers while update' do
        @account.add_feature(:agent_assignability)
        agent_usr_arr = @account.technicians.map(&:id)
        final_agent_usr = agent_usr_arr.first
        group = create_group_with_agents(@account, workspace_id: workspace_id, agent_list: agent_usr_arr, observer_list: agent_usr_arr, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
        put(:update, params: construct_params({ id: group.id }, observers: ([final_agent_usr]))[:params])
        expect(response).to have_http_status(:ok)
        match_json(group_pattern({ observers: ([final_agent_usr]) }, group.reload))
      ensure
        @account.remove_feature(:agent_assignability)
      end

      it 'conversion of members and observers' do
        @account.add_feature(:agent_assignability)
        agent_usr_arr = @account.technicians.map(&:id)
        member_arr, observer_arr = agent_usr_arr.partition.with_index { |_, index| (index > 0) }
        group = create_group_with_agents(@account, workspace_id: workspace_id, agent_list: agent_usr_arr, observer_list: observer_arr, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
        put(:update, params: construct_params({ id: group.id }, observers: member_arr, members: observer_arr)[:params])
        expect(response).to have_http_status(:ok)
        match_json(group_pattern({ observers: member_arr, members: observer_arr }, group.reload))
      ensure
        @account.remove_feature(:agent_assignability)
      end

      it 'invalid member observer combo update' do
        @account.add_feature(:agent_assignability)
        agent_usr_arr = @account.technicians.map(&:id)
        observer_arr = agent_usr_arr.partition.with_index { |_, index| (index > 0) }
        group = create_group_with_agents(@account, workspace_id: workspace_id, agent_list: agent_usr_arr, observer_list: observer_arr, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph)
        put(:update, params: construct_params({ id: group.id }, observers: agent_usr_arr, members: agent_usr_arr)[:params])
        expect(response).to have_http_status(:bad_request)
        match_json([bad_request_error_pattern("members", :invalid_member_observer, list: agent_usr_arr.join(", "))])
      ensure
        @account.remove_feature(:agent_assignability)
      end
    end

    describe '#destroy' do
      let(:agent1) { add_test_agent(@account, { workspace_info: [{ workspace_id: workspace_id, observer_of: [], member_of: [], roles: [{ role_id: @account.roles.account_admin_role.id }]}]}) }
      let(:agent2) { add_test_agent(@account, { workspace_info: [{ workspace_id: workspace_id, observer_of: [], member_of: [], roles: [{ role_id: @account.roles.account_admin_role.id }]}]}) }
      let(:agent3) { add_test_agent(@account, { workspace_info: [{ workspace_id: workspace_id, observer_of: [], member_of: [], roles: [{ role_id: @account.roles.account_admin_role.id }]}]}) }

      it 'delete group' do
        group = create_group(@account, workspace_id: workspace_id)
        delete(:destroy, params: construct_params(id: group.id)[:params])
        expect(response).to have_http_status(:no_content)
        expect(Group.find_by(id: group.id)).to be_nil
      end

      it 'delete group with invalid id' do
        nonexistent_group_id = Group.maximum(:id).to_i + 1
        delete(:destroy, params: construct_params(id: nonexistent_group_id)[:params])
        expect(response).to have_http_status(:not_found)
      end

      it 'delete approval required group' do
        @account.features.secret_groups.create
        @account.clear_account_features_cache
        agents = [agent1.id, agent2.id, agent3.id]
        test_group = create_group_with_agents(@account, workspace_id: workspace_id, restricted: true, approval_required: true, agent_list: agents, leader_list: ([agent1.id]), observer_list: ([agent1.id]))
        delete(:destroy, params: construct_params(id: test_group.id)[:params])
        test_group.reload
        approval_mapping = test_group.approval_module_mappings.find_by(actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_group], approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested])
        expect(approval_mapping.approval_status).to eq(ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested])
      end

      it 'withdraw request of delete approval' do
        @account.features.secret_groups.create
        @account.clear_account_features_cache
        agents = [agent1.id, agent2.id, agent3.id]
        test_group = create_group_with_agents(@account, workspace_id: workspace_id, restricted: true, approval_required: true, agent_list: agents, leader_list: ([agent1.id]), observer_list: ([agent1.id]))
        delete(:destroy, params: construct_params(id: test_group.id)[:params])
        test_group.reload
        approval_mapping = test_group.approval_module_mappings.find_by(actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_group], approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested])
        put(:restricted_group_approval_cancel, params: construct_params({ id: test_group.id }, approval_mapping_id: approval_mapping.id)[:params])
        approval_mapping.reload
        expect(approval_mapping.approval_status).to eq(ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:cancelled])
      end
    end

    describe '#all_groups' do
      before do
        create_group(@account, workspace_id: workspace_id)
      end

      it 'all groups with schedule id' do
        @account.features.oncall_scheduling.create
        @account.reload
        get(:all_groups, params: controller_params[:params])
        expect(response).to have_http_status(:ok)
        expect(parsed_response["groups"][0].has_key?("ocs_schedule_id")).to eq(true)
        expect(@account.groups.size).to(eq(parsed_response["groups"].size))
        @account.features.oncall_scheduling.destroy!
      end

      it 'all groups with pagination' do
        create_group(@account, workspace_id: workspace_id)
        create_group(@account, workspace_id: workspace_id)
        params = controller_params[:params]
        params.merge!({per_page: 3, page: 1})
        get(:all_groups, params: params)
        expect(response).to have_http_status(:ok)
        expect(parsed_response['groups'].size).to(eq(3))
      end
    end

    describe '#agents_with_details' do
      it 'agents with details' do
        group = create_group_with_agents(@account, { workspace_id: workspace_id })
        get(:agents_with_details, params: construct_params(id: group.id)[:params])
        expect(group.agents.size).to(eq(parsed_response["agents"].size))
        expect(response).to have_http_status(:ok)
      end
    end

    describe '#agents' do
      it 'agents' do
        group = create_group_with_agents(@account, { workspace_id: workspace_id })
        get(:agents, params: construct_params(id: group.id)[:params])
        expect(group.agents.size).to(eq(parsed_response.size))
        expect(response).to have_http_status(:ok)
      end
    end

    describe '#partner_migration' do
      it 'create group with created_at' do
        request.headers[::ApplicationConcern::MIGRATION_HEADER] = PARTNER_MIGRATION_CONFIG[:hdm_token]
        created_at = 2.days.ago.to_datetime
        post(:create, params: construct_params({}, created_at: created_at, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph)[:params])
        assert_response(201)
        group = Group.last
        match_json(group_pattern(group))
      end
      it 'should not create group with created_at' do
        created_at = 2.days.ago.to_datetime
        post(:create, params: construct_params({}, created_at: created_at, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph)[:params])
        assert_response(400)
        match_json([bad_request_error_pattern('created_at', :invalid_field)])
      end
    end

    describe '#autocomplete' do
      it 'autocomplete' do
        groups = @account.groups.where("name like '%c%'")
        get(:autocomplete, params: construct_params(q: "c")[:params])
        expect(groups.size).to(eq(parsed_response["groups"].size))
        expect(response).to have_http_status(:ok)
      end

      it 'render response' do
        groups = @account.groups.where("name like '%c%'")
        get(:autocomplete, params: construct_params(q: "c")[:params])
        expect(groups.size).to(eq(parsed_response["groups"].size))
        expect(response).to have_http_status(:ok)
        expect(parsed_response["groups"]).to match_array(groups.map { |group| { "id" => group.id, "value" => group.name } })
      end

      it 'autocomplete esm enabled validation failed' do
        ws_id = Faker::Number.number(digits: 3).to_i
        get(:autocomplete, params: construct_params(q: "c", workspace_id: ws_id )[:params])
        expect("Validation failed").to(eq(parsed_response["description"]))
        expect(response).to have_http_status(:bad_request)
      end

      context 'agent groups for current user validate workspaces' do
        it 'should not show  groups if current user doesnot belong to workspace' do
          current_workspace = create_workspace(template_type: Workspace::TEMPLATE_TYPE[:hr])
          get :autocomplete, params: construct_params(q: 'c', workspace_id: current_workspace&.display_id, name: 'HR')[:params]
          expect(response).to have_http_status(:ok)
        end

        it 'should show groups if current user validate workspace id' do
          get :autocomplete, params: construct_params(q: 'c', workspace_id: workspace_id, name: 'HR')[:params]
          expect(response).to have_http_status(:ok)
        end
      end
    end

    describe '#workspace_groups' do
      it 'valid workspace groups' do
        get(:workspace_groups, params: construct_params(workspace_id: workspace_id)[:params])
        expect(response).to have_http_status(:ok)
      end
    end
  end

  def map_email_config
    email = @account.email_configs.first
    email.workspace_id = @account.workspaces.primary_workspace.display_id
    email.save!
  end

  def unmap_email_config
    email = @account.primary_email_config
    email.workspace_id = nil
    email.save!
  end
end
