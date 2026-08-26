require_relative("../../spec_helper")
module Asset
  RSpec.describe RelationshipMapsController, type: :controller, v2_controller: true do
    routes { Asset::Engine.routes }
    include(Asset::RelationshipsTestHelper)
    include(JsonPattern)
    include(AsyncApiJobsHelper)
    include(Ticket::TicketsTestHelper)
    include Cmdb::CmdbTestHelper
    include Itil::ItilModuleHelper
    include Cmdb::ProductHelper

    before_all do
      common_setup
    end

    before do
      setup
      @account.make_current
    end
    # rubocop:disable Cop/CopDisableFinder, Metrics/AbcSize
    def common_setup
      @asset_ids, @user_ids, @department_ids = [], [], []
      @ci_types_map = @account.ci_types.each_with_object({}) { |rec, hs| hs[rec.id] = rec }
      @ci_types_by_label = @account.ci_types.where(:label => (["Services", "VMware Server", "Windows Server", "Unix Server", "Computer"])).each_with_object({}) do |rec, hs|
        hs[rec.label] = rec
      end
      Asset::RelationshipsTestHelper::SERVICE_ASSETS_PER_ACCOUNT.times do
        (@asset_ids << @account.config_items.create(:name => Faker::Name.name, :ci_type_id => @ci_types_by_label["Services"].id, :roots_ref_id => @ci_types_by_label["Services"].ref_id).id)
      end
      Asset::RelationshipsTestHelper::VMWARE_ASSETS_PER_ACCOUNT.times do
        (@asset_ids << @account.config_items.create(:name => Faker::Name.name, :ci_type_id => @ci_types_by_label["VMware Server"].id, :roots_ref_id => @ci_types_by_label["VMware Server"].ref_id).id)
      end
      Asset::RelationshipsTestHelper::WIN_ASSETS_PER_ACCOUNT.times do
        (@asset_ids << @account.config_items.create(:name => Faker::Name.name, :ci_type_id => @ci_types_by_label["Windows Server"].id, :roots_ref_id => @ci_types_by_label["Windows Server"].ref_id).id)
      end
      Asset::RelationshipsTestHelper::UNIX_ASSETS_PER_ACCOUNT.times do
        (@asset_ids << @account.config_items.create(:name => Faker::Name.name, :ci_type_id => @ci_types_by_label["Unix Server"].id, :roots_ref_id => @ci_types_by_label["Unix Server"].ref_id).id)
      end
      Asset::RelationshipsTestHelper::COMP_ASSETS_PER_ACCOUNT.times do
        (@asset_ids << @account.config_items.create(:name => Faker::Name.name, :ci_type_id => @ci_types_by_label["Computer"].id, :roots_ref_id => @ci_types_by_label["Computer"].ref_id).id)
      end
      Asset::RelationshipsTestHelper::USERS_PER_ACCOUNT.times do
        (@user_ids << @account.users.create(:name => Faker::Name.name, :email => Faker::Internet.email).id)
      end
      Asset::RelationshipsTestHelper::DEPARTMENTS_PER_ACCOUNT.times do
        (@department_ids << @account.departments.create(:name => Faker::Name.name, :description => Faker::Lorem.characters(number: 50)).id)
      end
      @relationship_types = @account.relationship_types.map(&:id)
      @application = create_cmdb_application
    end
    # rubocop:enable Cop/CopDisableFinder, Metrics/AbcSize
    it("node relationships for level value greater than 5") do
      stub_private_api
      ci = @account.config_items.first
      get(:node_relationships, controller_params(:module_name => "assets", :id => ci.display_id, :level => 6))
      assert_response(400)
      match_json([bad_request_error_pattern("level", :"This field can only contain values between 1 and 5 inclusive", :code => :invalid_value)])
    end
    it("node relationships for string level value") do
      stub_private_api
      ci = @account.config_items.first
      get(:node_relationships, controller_params(:module_name => "assets", :id => ci.display_id, :level => "two"))
      assert_response(400)
      match_json([bad_request_error_pattern("level", :"This field can only contain values between 1 and 5 inclusive", :code => :invalid_value)])
    end
    it("node relationships for nil level value") do
      stub_private_api
      ci = @account.config_items.first
      get(:node_relationships, controller_params(:module_name => "assets", :id => ci.display_id, :level => nil))
      assert_response(200)
    end
    it("node relationships without level param") do
      stub_private_api
      ci = @account.config_items.first
      get(:node_relationships, controller_params(:module_name => "assets", :id => ci.display_id))
      assert_response(200)
    end
    it("node relationships for an invalid asset") do
      stub_private_api
      get(:node_relationships, controller_params(:module_name => "assets", :id => (Cmdb::CmdbConstants::MAX_INT_VAL), :level => 5))
      assert_response(404)
    end
    it("module node relationships for an invalid requester") do
      stub_private_api
      get(:node_relationships, controller_params(:module_name => "requesters", :id => (Cmdb::CmdbConstants::MAX_INT_VAL), :level => 5))
      assert_response(404)
    end
    it("node relationships for an invalid agent") do
      stub_private_api
      get(:node_relationships, controller_params(:module_name => "agents", :id => (Cmdb::CmdbConstants::MAX_INT_VAL), :level => 5))
      assert_response(404)
    end
    it("node relationships for an invalid department") do
      stub_private_api
      get(:node_relationships, controller_params(:module_name => "departments", :id => (Cmdb::CmdbConstants::MAX_INT_VAL), :level => 5))
      assert_response(404)
    end
    it("node relationships") do
      stub_private_api
      ci = @account.config_items.first
      get(:node_relationships, controller_params(:module_name => "assets", :id => ci.display_id, :level => 2))
      assert_response(200)
    end
    it('node relationships for assets upto level 3') do
      begin
        stub_private_api
        level = 3
        rel_tree = construct_relationship_tree('config_items', level, 2)
        get(:node_relationships, controller_params(module_name: 'assets', id: rel_tree[:root_node].display_id, level: level))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_nodes_response = relationship_nodes_pattern(rel_tree[:uniq_nodes])
        expect(actual_response['meta']['node_count']).to(eq(rel_tree[:node_count]))
        expect(actual_response['relationships']['nodes']).to match_array(expected_nodes_response)
      ensure
        @account.ci_relationships.destroy_all
      end
    end
    it('node relationships for assets upto level 4') do
      begin
        stub_private_api
        level = 4
        rel_tree = construct_relationship_tree('config_items', level, 3)
        get(:node_relationships, controller_params(module_name: 'assets', id: rel_tree[:root_node].display_id, level: level))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_nodes_response = relationship_nodes_pattern(rel_tree[:uniq_nodes])
        expect(actual_response['meta']['node_count']).to(eq(rel_tree[:node_count]))
        expect(actual_response['relationships']['nodes'].sort_by { |rec| rec['name'] }).to(eq(expected_nodes_response.sort_by { |rec| rec['name'] }))
      ensure
        @account.ci_relationships.destroy_all
      end
    end
    it('node relationships for software assets upto level4') do
      begin
        stub_private_api
        level = 4
        rel_tree = construct_relationship_tree('cmdb_applications', level, 3)
        get(:node_relationships, controller_params(module_name: 'applications', id: rel_tree[:root_node].id, level: level))
        assert_response(200)
        actual_response = parse_response(response.body)['relationships']['nodes'].sort_by { |rec| rec['id'] }
        expected_nodes_response = relationship_nodes_pattern(rel_tree[:uniq_nodes])
        expect(actual_response).to match_array(expected_nodes_response)
      ensure
        @account.ci_relationships.destroy_all
      end
    end
    it("node relationships for requesters upto level 4") do
      begin
        @account.features.service_awareness.create
        stub_private_api
        level = 4
        rel_tree = construct_relationship_tree("requesters", level, 3)
        get(:node_relationships, controller_params(:module_name => "requesters", :id => rel_tree[:root_node].id, :level => level))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_nodes_response = relationship_nodes_pattern(rel_tree[:uniq_nodes])
        expect(actual_response["meta"]["node_count"]).to(eq(rel_tree[:node_count]))
        expect(actual_response['relationships']['nodes']).to match_array(expected_nodes_response)
      ensure
        @account.ci_relationships.destroy_all
      end
    end
    it("node relationships for departments upto level 4") do
      begin
        stub_private_api
        level = 4
        rel_tree = construct_relationship_tree('departments', level, 3)
        get(:node_relationships, controller_params(module_name: 'departments', id: rel_tree[:root_node].id, level: level))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_nodes_response = relationship_nodes_pattern(rel_tree[:uniq_nodes])
        expect(actual_response['meta']['node_count']).to(eq(rel_tree[:node_count]))
        expect(actual_response['relationships']['nodes']).to match_array(expected_nodes_response)
      ensure
        @account.ci_relationships.destroy_all
      end
    end
    it('node relationships for assets with circular relationships') do
      begin
        stub_private_api
        level = 1
        asset_one = @account.config_items.first
        asset_two = @account.config_items.second
        rel_type_one = @account.relationship_types.first
        rel_type_two = @account.relationship_types.second
        @account.ci_relationships.create(:primary_id => asset_one.id, :primary_type => asset_one.class.to_s, :relationship_id => rel_type_one.id, :secondary_id => asset_two.id, :secondary_type => asset_two.class.to_s)
        @account.ci_relationships.create(:primary_id => asset_two.id, :primary_type => asset_two.class.to_s, :relationship_id => rel_type_two.id, :secondary_id => asset_one.id, :secondary_type => asset_one.class.to_s)
        get(:node_relationships, controller_params(module_name: 'assets', id: asset_one.display_id, level: level))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_nodes_response = relationship_nodes_pattern([asset_one, asset_two])
        expect(2).to(eq(actual_response['meta']['node_count']))
        expect(2).to(eq(actual_response['meta']['edge_count']))
        expect(actual_response['relationships']['nodes']).to(eq(expected_nodes_response))
      ensure
        @account.ci_relationships.destroy_all
      end
    end
    it('node relationships for assets with open incidents') do
      begin
        stub_private_api
        tickets = []
        level = 2
        rel_tree = construct_relationship_tree('config_items', level, 3)
        rel_tree[:uniq_nodes].each do |asset|
          2.times do
            ticket_params = { email: Faker::Internet.email, cc_emails: ([Faker::Internet.email, Faker::Internet.email]), description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 2, status: 3, type: 'Incident', responder_id: @agent.id, source: 1, tags: ([Faker::Name.name, Faker::Name.name]), due_by: 14.days.since.iso8601, fr_due_by: 1.day.since.iso8601 }
            ticket = create_ticket(ticket_params)
            ticket.cmdb_requests.create(:item_id => asset.id)
            (tickets << ticket)
          end
        end
        get(:node_relationships, controller_params(module_name: 'assets', id: rel_tree[:root_node].display_id, level: level))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_nodes_response = relationship_nodes_pattern(rel_tree[:uniq_nodes])
        expect(actual_response['meta']['node_count']).to(eq(rel_tree[:node_count]))
        expect(actual_response['relationships']['nodes']).to(eq(expected_nodes_response))
      ensure
        @account.ci_relationships.destroy_all
      end
    end
    it("node relationships for duplicated edge in response") do
      begin
        (stub_private_api
        level = 2
        assets = @account.config_items.order(:id).first(3)
        target_asset = assets[0]
        downstream_asset = assets[1]
        upstream_asset = assets[2]
        rel_types = @account.relationship_types.first(3)
        @account.ci_relationships.create(:primary_id => target_asset.id, :primary_type => target_asset.class.to_s, :relationship_id => rel_types[0].id, :secondary_id => downstream_asset.id, :secondary_type => downstream_asset.class.to_s)
        @account.ci_relationships.create(:primary_id => upstream_asset.id, :primary_type => upstream_asset.class.to_s, :relationship_id => rel_types[1].id, :secondary_id => target_asset.id, :secondary_type => target_asset.class.to_s)
        @account.ci_relationships.create(:primary_id => downstream_asset.id, :primary_type => downstream_asset.class.to_s, :relationship_id => rel_types[2].id, :secondary_id => upstream_asset.id, :secondary_type => upstream_asset.class.to_s)
        get(:node_relationships, controller_params(:module_name => "assets", :id => target_asset.display_id, :level => level))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_nodes_response = relationship_nodes_pattern(assets)
        expect(3).to(eq(actual_response["meta"]["node_count"]))
        expect(4).to(eq(actual_response["meta"]["edge_count"]))
        expect(actual_response["relationships"]["nodes"]).to(eq(expected_nodes_response)))
      ensure
        @account.ci_relationships.destroy_all
      end
    end
    it("node relationships for inactive nodes") do
      begin
        (stub_private_api
        level = 2
        user = deactivated_user
        agent = add_test_agent(@account, :deleted => true).agent
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services]).id
        asset = create_config_item(:name => asset_name, :user_id => user.id, :ci_type_id => asset_type_id, :deleted => true)
        rel_types = @account.relationship_types.first(2)
        @account.ci_relationships.create(:primary_id => asset.id, :primary_type => asset.class.to_s, :relationship_id => rel_types[0].id, :secondary_id => agent.id, :secondary_type => agent.class.to_s)
        @account.ci_relationships.create(:primary_id => user.id, :primary_type => user.class.to_s, :relationship_id => rel_types[1].id, :secondary_id => asset.id, :secondary_type => asset.class.to_s)
        get(:node_relationships, controller_params(:module_name => "assets", :id => asset.display_id, :level => level))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_nodes_response = relationship_nodes_pattern([asset, agent, user])
        expect(3).to(eq(actual_response["meta"]["node_count"]))
        expect(2).to(eq(actual_response["meta"]["edge_count"]))
        expect(actual_response["relationships"]["nodes"]).to(eq(expected_nodes_response)))
      ensure
        (@account.ci_relationships.destroy_all
        user.destroy
        agent.destroy
        asset.destroy)
      end
    end
    it("node relationships for a forgotten requester and agent") do
      begin
        (stub_private_api
        level = 2
        user = add_new_user(@account)
        agent = add_test_agent.agent
        forget_user(user)
        forget_user(agent.user)
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services]).id
        asset = create_config_item(:name => asset_name, :user_id => user.id, :ci_type_id => asset_type_id)
        rel_types = @account.relationship_types.first(2)
        @account.ci_relationships.create(:primary_id => asset.id, :primary_type => asset.class.to_s, :relationship_id => rel_types[0].id, :secondary_id => agent.id, :secondary_type => agent.class.to_s)
        @account.ci_relationships.create(:primary_id => user.id, :primary_type => user.class.to_s, :relationship_id => rel_types[1].id, :secondary_id => asset.id, :secondary_type => asset.class.to_s)
        get(:node_relationships, controller_params(:module_name => "assets", :id => asset.display_id, :level => level))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_nodes_response = relationship_nodes_pattern([asset, agent, user])
        expect(3).to(eq(actual_response["meta"]["node_count"]))
        expect(2).to(eq(actual_response["meta"]["edge_count"]))
        expect(actual_response["relationships"]["nodes"]).to(eq(expected_nodes_response)))
      ensure
        (@account.ci_relationships.destroy_all
        user.destroy
        agent.destroy
        asset.destroy)
      end
    end
    it("node relationships without cmdb") do
      begin
        (stub_private_api
        @account.features.cmdb.destroy
        @account.reload
        ci = @account.config_items.first
        get(:node_relationships, controller_params(:module_name => "assets", :id => ci.display_id, :level => 2))
        assert_response(403)
        match_json(request_error_pattern(:require_feature, :feature => "Cmdb")))
      ensure
        @account.features.cmdb.create
      end
    end
    it("node relationships without view ci privilege") do
      stub_private_api
      allow_any_instance_of(User).to(receive(:privilege?).with(:view_ci, nil, options: { workspace_id: nil, account_level_access: false }).and_return(false))
      ci = @account.config_items.first
      get(:node_relationships, controller_params(:module_name => "assets", :id => ci.display_id, :level => 2))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))

    end
    it("bulk create without relationships in request") do
      stub_private_api
      @asset = @account.config_items.where(:id => @asset_ids[0]).first
      post(:bulk_create, construct_params(:module_name => "assets", :id => @asset.display_id))
      assert_response(400)
      match_json([bad_request_error_pattern("relationships", :missing_field)])
    end
    it('bulk create with sw relationships in request') do
      stub_private_api
      @asset = @account.config_items.where(id: @asset_ids[0]).first
      request_id = SecureRandom.uuid
      sw = @account.cmdb_applications.first.id
      allow_any_instance_of(ActionController::TestRequest).to(receive(:uuid).and_return(request_id))
      allow(CloudAdapter::Storage).to receive(:store)
      post(:bulk_create, construct_params(module_name: 'applications', id: sw, relationships: ([{ node_id: @asset_ids[0] }])))
      assert_response(202)
    end
    it('bulk create with sw with invalid workspace relationships in request') do
      stub_private_api
      @asset = @account.config_items.where(id: @asset_ids[0]).first
      request_id = SecureRandom.uuid
      sw = @account.cmdb_applications.first.id
      allow_any_instance_of(ActionController::TestRequest).to(receive(:uuid).and_return(request_id))
      allow(CloudAdapter::Storage).to receive(:store)
      allow_any_instance_of(Cmdb::Application).to receive(:workspace_id).and_return(10)
      post(:bulk_create, construct_params(module_name: 'applications', id: sw, relationships: ([{ node_id: @asset_ids[0] }])))
      assert_response(403)
    end
    it("bulk create with successful request") do
      stub_private_api
      @asset = @account.config_items.where(:id => @asset_ids[0]).first
      request_id = SecureRandom.uuid
      allow_any_instance_of(ActionController::TestRequest).to(receive(:uuid).and_return(request_id))
      allow(CloudAdapter::Storage).to receive(:store)
      post(:bulk_create, construct_params(:module_name => "assets", :id => @asset.display_id, :relationships => ([{ :node_id => @asset_ids[0] }])))
      actual_response = parse_response(response.body)
      job_details = job_details_from_redis(Account.current.id, request_id)
      expect(AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES["QUEUED"].to_s).to(eq(job_details["status_id"]))
      assert_response(202)
      expect(actual_response["job_id"]).to(eq(request_id))
      expect(actual_response["href"]).to(match("/api/_/jobs/#{request_id}"))
    end
    it("create with missing param") do
      stub_private_api
      create_param = private_create_params(1, "asset", 2, "asset", 5, "up")
      create_param.delete(:node_id)
      post(:create, construct_params(create_param))
      match_json([bad_request_error_pattern("node_id", :missing_field, :code => :missind_field)])
    end
    it("create with improper param types") do
      stub_private_api
      create_param = private_create_params(1, "asset", "2", "change", "5", "middle")
      post(:create, construct_params(create_param))
      assert_response(400)
      match_json([bad_request_error_pattern('node_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: (String), code: :datatype_mismatch), bad_request_error_pattern('node_type', :"It should be one of these values: 'asset,department,agent,requester,software'", code: :invalid_value), bad_request_error_pattern_with_nested_field('stream', 'relationship_type', :"It should be one of these values: 'up,down'", code: :invalid_value), bad_request_error_pattern_with_nested_field('id', 'relationship_type', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: (String), code: :datatype_mismatch)])
    end
    it("create with invalid relationship type") do
      stub_private_api
      parent_id = get_config_item_by_id(@asset_ids[0]).display_id
      child_id = get_config_item_by_id(@asset_ids[1]).display_id
      invalid_rel_type_id = (@relationship_types.max + 1)
      create_param = private_create_params(parent_id, "asset", child_id, "asset", invalid_rel_type_id, "down")
      post(:create, construct_params(create_param))
      assert_response(400)
      match_json([bad_request_error_pattern_with_nested_field("id", "relationship_type", invalid_rel_type_id, :code => :invalid_value, :prepend_msg => "There is no relationship type which corresponds to this ID: ")])
    end
    it("create with invalid asset") do
      stub_private_api
      valid_asset_id = get_config_item_by_id(@asset_ids[0]).display_id
      invalid_asset_id = (@account.config_items.map(&:display_id).max + 1)
      create_param = private_create_params(valid_asset_id, "asset", invalid_asset_id, "asset", @relationship_types[0], "up")
      post(:create, construct_params(create_param))
      assert_response(400)
      match_json([bad_request_error_pattern("node_id", invalid_asset_id, :code => :invalid_value, :prepend_msg => "We are unable to find the asset with Display ID: ", :append_msg => "; This means, either the asset doesn't exist or you don't have access to it")])
    end
    it("create with invalid agent") do
      stub_private_api
      valid_asset_id = get_config_item_by_id(@asset_ids[0]).display_id
      invalid_agent_id = (@account.agents.map(&:id).max + 1)
      create_param = private_create_params(valid_asset_id, "asset", invalid_agent_id, "agent", @relationship_types[0], "up")
      post(:create, construct_params(create_param))
      assert_response(400)
      match_json([bad_request_error_pattern("node_id", invalid_agent_id, :code => :invalid_value, :prepend_msg => "There is no agent who corresponds to this ID: ")])
    end
    it("create with invalid requester") do
      stub_private_api
      invalid_requester_id = (@account.requesters.map(&:id).max + 1)
      valid_department_id = @department_ids[0]
      create_param = private_create_params(valid_department_id, "department", invalid_requester_id, "requester", @relationship_types[0], "up")
      post(:create, construct_params(create_param))
      assert_response(400)
      match_json([bad_request_error_pattern("node_id", invalid_requester_id, :code => :invalid_value, :prepend_msg => "There is no requester which corresponds to this ID: ")])
    end
    it("create with invalid department") do
      stub_private_api
      valid_requester_id = @user_ids[0]
      invalid_department_id = (@account.departments.map(&:id).max + 1)
      create_param = private_create_params(valid_requester_id, "requester", invalid_department_id, "department", @relationship_types[0], "up")
      post(:create, construct_params(create_param))
      assert_response(400)
      match_json([bad_request_error_pattern("node_id", invalid_department_id, :code => :invalid_value, :prepend_msg => "There is no department which corresponds to this ID: ")])
    end
    it("create with invalid software") do
      stub_private_api
      valid_requester_id = @user_ids[0]
      invalid_app_id = (@account.cmdb_applications.map(&:id).max + 1000)
      create_param = private_create_params(valid_requester_id, "requester", invalid_app_id, "software", @relationship_types[0], "up")
      post(:create, construct_params(create_param))
      assert_response(400)
      match_json([bad_request_error_pattern("node_id", invalid_app_id, :code => :invalid_value, :prepend_msg => "There is no software which corresponds to this ID: ")])
    end
    it("create with self relationship") do
      stub_private_api
      parent_id = get_config_item_by_id(@asset_ids[0]).display_id
      create_param = private_create_params(parent_id, "asset", parent_id, "asset", @relationship_types[0], "down")
      post(:create, construct_params(create_param))
      assert_response(400)
      match_json([bad_request_error_pattern("node_id", nil, :code => :invalid_value, :prepend_msg => "Cannot associate self relationship")])
    end
    it("create with already exists relationship") do
      stub_private_api
      @account.ci_relationships.destroy_all
      parent = get_config_item_by_id(@asset_ids[2])
      child = get_config_item_by_id(@asset_ids[3])
      rel_type = @account.relationship_types.first
      create_relationship(parent, child, rel_type)
      create_param = private_create_params(parent.display_id, "asset", child.display_id, "asset", @relationship_types[0], "down")
      post(:create, construct_params(create_param))
      assert_response(400)
      match_json([bad_request_error_pattern("node_id", nil, :code => :invalid_value, :prepend_msg => "Association already exists")])
    end
    it("create with down stream") do
      stub_private_api
      parent_id = get_config_item_by_id(@asset_ids[4]).display_id
      child_id = @user_ids[0]
      create_param = private_create_params(parent_id, "asset", child_id, "requester", @relationship_types[0], "down")
      post(:create, construct_params(create_param))
      assert_response(201)
      relationship = @account.ci_relationships.find_by(:primary_id => @asset_ids[4], :primary_type => "Cmdb::ConfigItem", :secondary_id => child_id, :secondary_type => "User", :relationship_id => @relationship_types[0])
      expect(relationship).to_not(be_nil)
      expected_response = create_success_pattern(relationship.id)
      actual_response = parse_response(response.body)
      expect(actual_response).to(eq(expected_response))
    end
    it("create with up stream") do
      stub_private_api
      new_user_agent = add_test_agent(@account)
      parent_id = @department_ids[1]
      child_id = new_user_agent.agent.id
      create_param = private_create_params(parent_id, "department", child_id, "agent", @relationship_types[0], "up")
      post(:create, construct_params(create_param))
      assert_response(201)
      relationship = @account.ci_relationships.find_by(:primary_id => child_id, :primary_type => "Agent", :secondary_id => parent_id, :secondary_type => "Itil::Department", :relationship_id => @relationship_types[0])
      expect(relationship).to_not(be_nil)
      expected_response = create_success_pattern(relationship.id)
      actual_response = parse_response(response.body)
      expect(actual_response).to(eq(expected_response))
    end
    it("node detail without view ci privilege") do
      begin
        (stub_private_api
        allow_any_instance_of(User).to(receive(:privilege?).with(:view_ci, nil, options: { workspace_id: nil, account_level_access: false }).and_return(false))
        get(:node_detail, controller_params(:module_name => "requesters", :id => @user_ids[0]))
        assert_response(403)
        match_json(request_error_pattern(:access_denied)))
      ensure

      end
    end
    it("node detail for an invalid node id") do
      stub_private_api
      invalid_requester_id = (@account.requesters.map(&:id).max + 1)
      get(:node_detail, controller_params(:module_name => "requesters", :id => invalid_requester_id))
      assert_response(404)
    end
    it("node detail with active agent") do
      begin
        (stub_private_api
        group_ids = []
        3.times { (group_ids << create_group(@account).id) }
        user = add_test_agent(@account, :group_id => group_ids)
        get(:node_detail, controller_params(:module_name => "agents", :id => user.agent.id))
        assert_response(200)
        expected_response = agent_detail_pattern(user.agent)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response)))
      ensure
        (user.destroy
        @account.groups.where(:id => group_ids).destroy_all)
      end
    end
    it("node detail with deactivated agent") do
      begin
        (stub_private_api
        user = add_test_agent(@account)
        user.deactivate_agent!
        get(:node_detail, controller_params(:module_name => "agents", :id => user.agent.id))
        assert_response(200)
        expected_response = agent_detail_pattern(user.agent)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response)))
      ensure
        user.destroy
      end
    end
    it("node detail with active requester") do
      begin
        (stub_private_api
        requester = User.find_by(:id => @user_ids[0])
        @department_ids.each do |dept_id|
          requester.department_users.create(:department_id => dept_id)
        end
        get(:node_detail, controller_params(:module_name => "requesters", :id => @user_ids[0]))
        assert_response(200)
        expected_response = requester_detail_pattern(requester)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response)))
      ensure
        requester.department_users.where(:department_id => (@department_ids)).destroy_all
      end
    end
    it("node detail with deactivated requester") do
      begin
        (stub_private_api
        user = @account.users.create(:name => Faker::Name.name, :email => Faker::Internet.email)
        user.deactivate_contact!
        get(:node_detail, controller_params(:module_name => "requesters", :id => user.id))
        assert_response(200)
        expected_response = requester_detail_pattern(user)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response)))
      ensure
        user.destroy
      end
    end
    it("node detail with forgotten requester") do
      begin
        (stub_private_api
        user = @account.users.create(:name => Faker::Name.name, :email => Faker::Internet.email)
        user.forget
        get(:node_detail, controller_params(:module_name => "requesters", :id => user.id))
        assert_response(200)
        expected_response = requester_detail_pattern(user)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response)))
      ensure
        user.destroy
      end
    end
    it("node detail with department") do
      begin
        (stub_private_api
        department = Itil::Department.find_by(:id => @department_ids[0])
        department.head_id = @user_ids[0]
        department.prime_user_id = @user_ids[1]
        department.save
        @user_ids.each { |id| department.department_users.create(:user_id => id) }
        get(:node_detail, controller_params(:module_name => "departments", :id => @department_ids[0]))
        assert_response(200)
        expected_response = department_detail_pattern(department)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response)))
      ensure
        department.department_users.where(:user_id => (@user_ids)).destroy_all
      end
    end
    it("node detail with asset") do
      begin
        (stub_private_api
        asset = Cmdb::ConfigItem.find_by(:id => @asset_ids[0])
        user = add_test_agent(@account)
        asset.user_id = @user_ids[0]
        asset.agent_id = user.id
        asset.save
        get(:node_detail, controller_params(:module_name => "assets", :id => asset.display_id))
        assert_response(200)
        expected_response = asset_detail_pattern(asset)
        actual_response = parse_response(response.body)
        expect(actual_response).to(eq(expected_response)))
      ensure
        user.destroy
      end
    end
    it("fetch nodes without option") do
      stub_private_api
      get(:fetch_nodes, controller_params(:module_name => "assets", :id => @account.config_items.first.id))
      assert_response(400)
      match_json([bad_request_error_pattern("option", :"This field cannot be empty", :code => :invalid_value)])
    end
    it("fetch nodes with invalid id") do
      stub_private_api
      asset_id = (@account.config_items.map(&:id).max + 1)
      get(:fetch_nodes, controller_params(:module_name => "assets", :id => asset_id, :option => "assets"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = fetch_nodes_pattern(:module_name => "assets", :id => asset_id, :option => "assets")
      expect(actual_response).to(eq(expected_response))
    end
    it("fetch nodes without ci type id") do
      stub_private_api
      asset_id = @account.config_items.first.id
      get(:fetch_nodes, controller_params(:module_name => "assets", :id => asset_id, :option => "assets"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = fetch_nodes_pattern(:module_name => "assets", :id => asset_id, :option => "assets")
      expect(actual_response).to(eq(expected_response))
    end
    it("fetch nodes with invalid ci type id") do
      stub_private_api
      get(:fetch_nodes, controller_params(:module_name => "requesters", :id => @account.users.first.id, :option => "assets", :ci_type_id => (@account.ci_types.map(&:id).max + 1)))
      assert_response(404)
    end
    it("fetch nodes with ci type id") do
      stub_private_api
      asset = @account.config_items.first
      asset_type = asset.ci_type
      get(:fetch_nodes, controller_params(:module_name => "departments", :id => @account.departments.first.id, :option => "assets", :ci_type_id => asset_type.id, :page => 1, :per_page => 30))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = fetch_nodes_pattern(:module_name => "departments", :id => @account.departments.first.id, :option => "assets", :ci_type_id => asset_type.id, :page => 1, :per_page => 30)
      expect(actual_response).to(eq(expected_response))
    end
    it("fetch nodes for requesters") do
      stub_private_api
      asset = @account.config_items.first
      get(:fetch_nodes, controller_params(:module_name => "assets", :id => asset.id, :option => "requesters", :page => 1, :per_page => 30))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = fetch_nodes_pattern(:module_name => "assets", :id => asset.id, :option => "requesters", :page => 1, :per_page => 30)
      expect(actual_response).to(eq(expected_response))
    end
    it("fetch nodes for agents") do
      stub_private_api
      agent = @account.agents.first
      get(:fetch_nodes, controller_params(:module_name => "agents", :id => agent.id, :option => "agents", :page => 1, :per_page => 30))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = fetch_nodes_pattern(:module_name => "agents", :id => agent.id, :option => "agents", :page => 1, :per_page => 30)
      expect(actual_response).to(eq(expected_response))
    end
    it("fetch nodes for departments") do
      stub_private_api
      department = @account.departments.first
      get(:fetch_nodes, controller_params(:module_name => "departments", :id => department.id, :option => "departments", :page => 2, :per_page => 5))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = fetch_nodes_pattern(:module_name => "departments", :id => department.id, :option => "departments", :page => 2, :per_page => 5)
      expect(actual_response).to(eq(expected_response))
    end
    it("fetch nodes for software") do
      stub_private_api
      get(:fetch_nodes, controller_params(:module_name => "applications", :id => @application.id, :option => "applications", :page => 1, :per_page => 5))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = fetch_nodes_pattern(:module_name => "applications", :id => @application.id, :option => "applications", :page => 1, :per_page => 5)
      expect(actual_response).to(eq(expected_response))
    end
    it("fetch nodes for software in discovered status") do
      stub_private_api
      @account.cmdb_applications.where(:status_id => ([nil, Cmdb::Application::STATUS_CODES.key(:discovered)])).destroy_all
      apps_in_discovered_status = discovered_software_array
      get(:fetch_nodes, controller_params(:module_name => "applications", :id => @application.id, :option => "applications", :status => "discovered", :page => 1, :per_page => 5))
      assert_response(200)
      expected_response = fetch_nodes_pattern(:module_name => "applications", :id => @application.id, :option => "applications", :status => "discovered", :page => 1, :per_page => 5)
      expect(parse_response(response.body)).to(eq(expected_response))
      apps_in_discovered_status.each { |app| app.destroy }
    end
    it("fetch nodes without view ci privilege") do
      stub_private_api
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      department = @account.departments.first
      get(:fetch_nodes, controller_params(:module_name => "departments", :id => department.id, :option => "departments"))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end

    def wrap_cname(params)
      { relationship_map: params }
    end

    def build_assets(max_limit)
      create_config_item_list(max_limit, {ci_type_id: @account.ci_types.hardware })
    end

    def build_services(max_limit)
      create_config_item_list(max_limit, {ci_type_id: @account.ci_types.services })
    end

    def build_ticket_list(limit, params)
      tickets = []
      limit.times do
        ticket =  build_ticket(params).attributes
        tickets << ticket
      end
      tickets
    end

    let(:relationship) { create_cmdb_relationship }

    let(:asset_with_relationships) do
      assets = build_assets(3)
      services = build_services(3)
      assets[0].reverse_ci_relationships.create!(primary: services[0], relationship_id: relationship.id)
      assets[1].reverse_ci_relationships.create!(primary: services[1], relationship_id: relationship.id)
      services[0].reverse_ci_relationships.create!(primary: assets[0], relationship_id: relationship.id)
      services[1].reverse_ci_relationships.create!(primary: assets[2], relationship_id: relationship.id)
      services[2].reverse_ci_relationships.create!(primary: assets[1], relationship_id: relationship.id)
      assets[2].reverse_ci_relationships.create!(primary: services[0], relationship_id: relationship.id)
      assets[0]
    end

    context 'with service awareness feature enabled' do
      before_all do
        @account.features.service_awareness.create
      end

      it 'should pass down health field in response for the service type nodes' do
        get :node_relationships, controller_params({module_name: 'assets', id: asset_with_relationships.display_id, level: 5}, true)
        expect(response).to have_http_status(:ok)
        relations = JSON.parse(response.body)
        relations.dig('relationships', 'nodes').each do |node|
          # Health field must only be set for services
          expected_value = (@account.ci_types.services.ref_id).eql?(node['asset_type_ref_id'])
          expect(node.key?('health')).to be(expected_value)
        end
      end
    end

    context 'with service awareness feature disabled' do
      it 'should not pass down health field in response for the service type nodes' do
        @account.features.service_awareness.destroy
        get :node_relationships, controller_params({module_name: 'assets', id: asset_with_relationships.display_id, level: 5}, true)
        expect(response).to have_http_status(:ok)
        relations = JSON.parse(response.body)
        relations.dig('relationships', 'nodes').each do |node|
          expect(node.key?('health')).to be(false)
        end
      end
    end

    context 'with service module relationships' do

      it 'should respond with 200 with different type relationships' do
        begin
          start_id = @account.config_items.last&.id || 0
          start_display_id = @account.config_items.last&.display_id || 0
          config_item = build_config_item({ci_type_id: @account.ci_types.services.id, roots_ref_id: Cmdb::CmdbConstants::CI_TYPES[:services], requester_id: @agent.id,  id: start_id + 1, display_id: start_display_id + 1, deleted: true}).attributes
          Cmdb::ConfigItem.import([config_item])
          item = @account.config_items.where("id > #{start_id}").first
          create_relationship(item, @account.agents.first, @account.relationship_types.first)
          get :node_relationships, controller_params({module_name: 'services', id: item.display_id, level: 5}, true)
          expect(response).to have_http_status(:ok)
        end
      end

      it 'should respond with 200 with different type relationships applications' do
        begin
          stub_private_api
          level = 4
          rel_tree = construct_relationship_tree('cmdb_applications', level, 3)
          get(:node_relationships, controller_params(module_name: 'applications', id: rel_tree[:root_node].id, level: level))
          assert_response(200)
        end
      end

      it 'should respond with 403 with different type relationships applications' do
        begin
          stub_private_api
          level = 4
          rel_tree = construct_relationship_tree('cmdb_applications', level, 3)
          allow_any_instance_of(Cmdb::Application).to receive(:workspace_id).and_return(10)
          get(:node_relationships, controller_params(module_name: 'applications', id: rel_tree[:root_node].id, level: level))
          assert_response(403)
        end
      end

      it 'should respond with 200 with different type relationships services' do
        begin
          stub_private_api
          level = 4
          rel_tree = construct_relationship_tree('config_items', level, 3)
          get(:node_relationships, controller_params(module_name: 'services', id: rel_tree[:root_node].display_id, level: level))
          assert_response(200)
        end
      end

      it 'should respond with 403 with different type relationships applications' do
        begin
          stub_private_api
          level = 4
          rel_tree = construct_relationship_tree('config_items', level, 3)
          allow_any_instance_of(Cmdb::ConfigItem).to receive(:workspace_id).and_return(10)
          get(:node_relationships, controller_params(module_name: 'services', id: rel_tree[:root_node].display_id, level: level))
          assert_response(403)
        end
      end

      it 'should return proper ticket count for service nodes' do
        begin
          start_id = @account.config_items.last&.id || 0
          start_display_id = @account.config_items.last&.display_id || 0
          config_item = build_config_item({ci_type_id: @account.ci_types.services.id, roots_ref_id: Cmdb::CmdbConstants::CI_TYPES[:services], requester_id: @agent.id,  id: start_id + 1, display_id: start_display_id + 1}).attributes
          Cmdb::ConfigItem.import([config_item])
          item = @account.config_items.where("id > #{start_id}").first
          start_ticket_id = @account.tickets.last&.id || 0
          tickets = []
          tickets = tickets | build_ticket_list(2, {status: 3, priority: 3, created_at: Time.zone.today, updated_at: Time.zone.today})
          Helpdesk::Ticket.import(tickets)
          tickets_ids = @account.tickets.where("id > #{start_ticket_id}").ids
          requests = []
          start_request_id = Cmdb::Request.last&.id || 0
          requests << item.cmdb_impacted_service_requests.build(id: start_request_id + 1,  requestable_id: tickets_ids[0], requestable_type: 'Helpdesk::Ticket').attributes
          requests << item.cmdb_requests.build(id: start_request_id + 2,  requestable_id: tickets_ids[1], requestable_type: 'Helpdesk::Ticket').attributes
          Cmdb::Request.import(requests)
          get :node_relationships, controller_params({module_name: 'services', id: item.display_id, level: 5}, true)
          expect(response).to have_http_status(:ok)
          response_body = JSON.parse(response.body)
          response_body.dig('relationships', 'nodes').each do |node|
            expect(node['open_incidents_count']).to be(1)
          end
        end
      end
    end
  end
end
