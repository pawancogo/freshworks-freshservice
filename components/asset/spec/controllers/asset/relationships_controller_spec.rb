# frozen_string_literal: true
require_relative('../../spec_helper')
module Asset
  RSpec.describe RelationshipsController, type: :controller, v2_controller: true do
    routes { Asset::Engine.routes }
    include(Asset::RelationshipsTestHelper)
    include(JsonPattern)
    include(AsyncApiJobsHelper)
    include(WorkspaceTestHelper)

    before(:each) do
      setup
    end

    before_all do
      common_setup
    end

    def common_setup
      @asset_ids, @application_ids, @user_ids, @department_ids = [], [], [], []
      @ci_types_map = @account.ci_types.index_by { |rec| rec.id }
      @ci_types_by_label = @account.ci_types.where(label: (['Services', 'VMware Server', 'Windows Server', 'Unix Server', 'Computer'])).index_by do |rec|
        rec.label
      end
      @asset_ids, @application_ids = create_required_assets_and_applications(@account, @ci_types_by_label)
      @user_ids, @department_ids = create_required_users_and_departments(@account)
      @relationship_types = @account.relationship_types.map(&:id)
      @agent1 = add_agent_to_account(@account, active: true)
      @agent2 = add_agent_to_account(@account, active: true)
    end

    # rubocop:enable Cop/CopDisableFinder, Metrics/AbcSize
    it('index for listing relationships public') do
      begin
        stub_public_api
        construct_relationship_tree('requesters', 4, 3)
        relationship_array = @account.ci_relationships.includes(:primary, :secondary).order('id desc').limit(30)
        get(:index, controller_params({}))
        assert_response(200)
        match_json(relationship_index_pattern(relationship_array))
      ensure
        @account.ci_relationships.destroy_all
      end
    end
    it('index for listing relationships with agent flag disabled') do
      stub_public_api
      @account.clear_relationship_api_replace_user_id_with_agent_id!
      primary = get_config_item_object
      secondary = get_agent_object
      rel_type = get_relationship_type_object
      create_relationship(primary, secondary, rel_type)
      get(:index, controller_params({}))
      assert_response(200)
      actual_response = JSON.parse(response.body)['relationships']
      expect(secondary.user_id).to(eq(actual_response.first['secondary_id']))
    end
    it('index for listing relationships with agent flag enabled') do
      begin
        stub_public_api
        @account.enable_relationship_api_replace_user_id_with_agent_id!
        primary = get_config_item_object
        secondary = get_agent_object
        rel_type = get_relationship_type_object
        create_relationship(primary, secondary, rel_type)
        get(:index, controller_params({}))
        assert_response(200)
        actual_response = JSON.parse(response.body)['relationships']
        expect(secondary.id).to(eq(actual_response.first['secondary_id']))
      ensure
        @account.clear_relationship_api_replace_user_id_with_agent_id!
      end
    end
    it('index with link header public') do
      begin
        stub_public_api
        construct_relationship_tree('departments', 3, 5)
        per_page = (@account.ci_relationships.count - 1)
        get(:index, controller_params(per_page: per_page))
        assert_response(200)
        expect((JSON.parse(response.body)['relationships'].count == per_page)).to(be_truthy)
        expect(response.headers['Link']).to(eq("<http://#{@request.host}/api/v2/relationships?per_page=#{per_page}&page=2>; rel=\"next\""))
        get(:index, controller_params(per_page: per_page, page: 2))
        assert_response(200)
        expect((JSON.parse(response.body)['relationships'].count == 1)).to(be_truthy)
        expect(response.headers['Link']).to(be_nil)
      ensure
        @account.ci_relationships.destroy_all
      end
    end
    it('index with no results public') do
      stub_public_api
      get(:index, controller_params({}))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = relationship_index_pattern
      expect(actual_response).to(eq(expected_response))
    end
    it('index without cmdb public') do
      begin
        stub_public_api
        @account.features.cmdb.destroy
        @account.reload
        get(:index, controller_params)
        assert_response(403)
        match_json(request_error_pattern(:require_feature, feature: 'Cmdb'))
      ensure
        @account.features.cmdb.create
      end
    end
    it('index without view ci privilege public') do
      stub_public_api
      allow_any_instance_of(User).to(receive(:privilege?).with(:view_ci, nil, {options: {account_level_access: false, workspace_id: nil}}).and_return(false))
      allow_any_instance_of(User).to(receive(:privilege?).with(:view_projects, nil, {options: {check_for_any_workspace: true}}).and_return(false))
      allow(@controller).to(receive(:requester_with_pm_access?).and_return(false))
      get(:index, controller_params)
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it('public node relationships without view ci privilege') do
      stub_public_api
      allow_any_instance_of(User).to(receive(:privilege?).with(:view_ci, nil, {options: {account_level_access: false, workspace_id: nil}}).and_return(false))
      allow_any_instance_of(User).to(receive(:privilege?).with(:view_projects, nil, {options: {check_for_any_workspace: true}}).and_return(false))
      allow(@controller).to(receive(:requester_with_pm_access?).and_return(false))
      sample_asset = @account.config_items.first
      get(:node_relationships, controller_params(module_name: 'assets', id: sample_asset.display_id))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it('public node relationships without cmdb feature') do
      begin
        stub_public_api
        @account.features.cmdb.destroy
        sample_asset = @account.config_items.first
        get(:node_relationships, controller_params(module_name: 'assets', id: sample_asset.display_id))
        assert_response(403)
        match_json(request_error_pattern(:require_feature, feature: 'Cmdb'))
      ensure
        @account.features.cmdb.create
      end
    end
    it('public node relationships for non asset types') do
      stub_public_api
      expect do
        get(:node_relationships, controller_params(module_name: 'requesters', id: rand((1..10))))
      end.to(raise_error(ActionController::UrlGenerationError))
    end
    it('public node relationships with invalid id') do
      stub_public_api
      invalid_asset_display_id = (@account.config_items.last.display_id + 1)
      get(:node_relationships, controller_params(module_name: 'assets', id: invalid_asset_display_id))
      assert_response(404)
    end
    it('public node relationships with valid id') do
      begin
        stub_public_api
        parent = @account.config_items.where(ci_type_id: @ci_types_by_label['Windows Server'].id).first
        children = @account.config_items.where(ci_type_id: @ci_types_by_label['VMware Server'].id)
        sample_relationship_type = @account.relationship_types.first
        rels = []
        Asset::RelationshipsTestHelper::VMWARE_ASSETS_PER_ACCOUNT.times do |i|
          (rels << create_relationship(parent, children[i], sample_relationship_type))
        end
        relationship_array = @account.ci_relationships.where('(primary_type = ? and primary_id = ?) or (secondary_type = ? and secondary_id = ?)', 'Cmdb::ConfigItem', parent.id, 'Cmdb::ConfigItem', parent.id).includes(:primary, :secondary).order('id desc')
        get(:node_relationships, controller_params(module_name: 'assets', id: parent.display_id))
        assert_response(200)
        match_json(relationship_index_pattern(relationship_array))
      ensure
        @account.ci_relationships.where(id: rels.map(&:id)).destroy_all
      end
    end
    it('public node relationships with pagination') do
      begin
        stub_public_api
        parent = @account.config_items.where(ci_type_id: @ci_types_by_label['Windows Server'].id).first
        children = @account.config_items.where(ci_type_id: @ci_types_by_label['VMware Server'].id)
        sample_relationship_type = @account.relationship_types.first
        rels = []
        Asset::RelationshipsTestHelper::VMWARE_ASSETS_PER_ACCOUNT.times do |i|
          (rels << create_relationship(parent, children[i], sample_relationship_type))
        end
        per_page = 10
        get(:node_relationships, controller_params(module_name: 'assets', id: parent.display_id, per_page: per_page))
        assert_response(200)
        expect(response.headers['Link']).to(eq("<http://#{@request.host}/api/v2/assets/#{parent.display_id}/relationships?per_page=#{per_page}&page=2>; rel=\"next\""))
        get(:node_relationships, controller_params(module_name: 'assets', id: parent.display_id, per_page: per_page, page: 2))
        assert_response(200)
        expect(response.headers['Link']).to(be_nil)
      ensure
        @account.ci_relationships.where(id: rels.map(&:id)).destroy_all
      end
    end
    it('public node relationships with module name applications') do
      begin
        stub_public_api
        parent = create_cmdb_application
        child = @account.config_items.where(ci_type_id: @ci_types_by_label['Windows Server'].id).first
        sample_relationship_types = @account.relationship_types.limit(4)
        rels = bulk_create_relationships(sample_relationship_types, parent, child)
        relationship_array = fetch_relationships_with_parent_child('Cmdb::Application', 'Cmdb::ConfigItem', parent, child)
        get(:node_relationships, controller_params(module_name: 'applications', id: parent.id))
        assert_response(200)
        match_json(relationship_index_pattern(relationship_array))
      ensure
        @account.ci_relationships.where(id: rels.map(&:id)).destroy_all
      end
    end
    it('show for relationship') do
      begin
        stub_public_api
        primary = @account.config_items.first
        secondary = @account.config_items.last
        rel_type = @account.relationship_types.first
        create_relationship(primary, secondary, rel_type)
        relationship = @account.ci_relationships.last
        get(:show, controller_params(id: relationship.id))
        assert_response(200)
        match_json('relationship' => relationship_pattern(relationship))
      ensure
        @account.ci_relationships.destroy_all
      end
    end
    it('show for relationship agentflag disabled') do
      stub_public_api
      @account.clear_relationship_api_replace_user_id_with_agent_id!
      primary = get_config_item_object
      secondary = get_agent_object
      rel_type = get_relationship_type_object
      relationship = create_relationship(primary, secondary, rel_type)
      get(:show, controller_params(id: relationship.id))
      assert_response(200)
      expect(JSON.parse(response.body)['relationship']['secondary_id']).to(eq(secondary.user_id))
    end
    it('show for relationship agentflag enabled') do
      begin
        stub_public_api
        @account.enable_relationship_api_replace_user_id_with_agent_id!
        primary = get_config_item_object
        secondary = get_agent_object
        rel_type = get_relationship_type_object
        relationship = create_relationship(primary, secondary, rel_type)
        get(:show, controller_params(id: relationship.id))
        assert_response(200)
        expect(JSON.parse(response.body)['relationship']['secondary_id']).to(eq(secondary.id))
      ensure
        @account.clear_relationship_api_replace_user_id_with_agent_id!
      end
    end
    it('show without cmdb') do
      begin
        stub_public_api
        @account.features.cmdb.destroy
        @account.reload
        primary = @account.config_items.first
        secondary = @account.config_items.last
        rel_type = @account.relationship_types.first
        create_relationship(primary, secondary, rel_type)
        relationship = @account.ci_relationships.last
        get(:show, controller_params(id: relationship.id))
        assert_response(403)
        match_json(request_error_pattern(:require_feature, feature: 'Cmdb'))
      ensure
        @account.features.cmdb.create
        @account.ci_relationships.destroy_all
      end
    end
    it('show without view ci privilege') do
      begin
        stub_public_api
        allow_any_instance_of(User).to(receive(:privilege?).with(:view_ci, nil, {options: {account_level_access: false, workspace_id: nil}}).and_return(false))
        allow_any_instance_of(User).to(receive(:privilege?).with(:view_projects, nil, {options: {check_for_any_workspace: true}}).and_return(false))
        allow(@controller).to(receive(:requester_with_pm_access?).and_return(false))
        primary = @account.config_items.first
        secondary = @account.config_items.last
        rel_type = @account.relationship_types.first
        create_relationship(primary, secondary, rel_type)
        relationship = @account.ci_relationships.last
        get(:show, controller_params(id: relationship.id))
        assert_response(403)
        match_json(request_error_pattern(:access_denied))
      ensure
        @account.ci_relationships.destroy_all
      end
    end
    it('show for relationship private') do
      begin
        stub_private_api
        primary = @account.config_items.first
        secondary = @account.config_items.last
        rel_type = @account.relationship_types.first
        create_relationship(primary, secondary, rel_type)
        relationship = @account.ci_relationships.last
        get(:show, controller_params(id: relationship.id))
        assert_response(200)
        match_json('relationship' => relationship_pattern(relationship))
      ensure
        @account.ci_relationships.destroy_all
      end
    end
    it('bulk destroy without manage ci') do
      allow_any_instance_of(User).to(receive(:privilege?).with(:manage_ci, nil, {options: {account_level_access: false, workspace_id: nil}}).and_return(false))
      allow_any_instance_of(User).to(receive(:privilege?).with(:view_projects, nil, {options: {check_for_any_workspace: true}}).and_return(false))
      delete(:bulk_destroy, controller_params(ids: '1,2,3'))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))

    end
    it('bulk destroy with invalid params') do
      delete(:bulk_destroy, controller_params(id: '1,2,3'))
      assert_response(400)
      match_json([bad_request_error_pattern('ids', :missing_field)])
    end
    it('bulk destroy with greater than max limit') do
      delete(:bulk_destroy, controller_params(ids: (1..101).map { |i| i }.join(',')))
      assert_response(400)
      expect(request_error_pattern(:max_relationships, 400).to_json).to(eq(response.body))
    end
    it('job queued and credits for bulk destroy') do
      @account.ci_relationships.unscoped.where(account_id: @account.id).destroy_all
      Sidekiq::Worker.clear_all
      parent = @account.config_items.where(ci_type_id: @ci_types_by_label['Windows Server'].id)
      child = @account.config_items.where(ci_type_id: @ci_types_by_label['VMware Server'].id)
      rels = []
      Asset::RelationshipsTestHelper::SERVICE_ASSETS_PER_ACCOUNT.times do |i|
        (rels << create_relationship(parent[i], child[i], @account.relationship_types.first))
      end
      delete(:bulk_destroy, controller_params(ids: rels.map(&:id).join(',')))
      expected_credit = ((rels.size.to_f / 5).ceil - 1)
      expect(Sidekiq::Queues.jobs_by_queue['cleanup'].size).to(eq(1))
      expect(RequestStore.store[:extra_credits]).to(eq(expected_credit))
      expect(Cmdb::CiRelationship.all).to(be_empty)
      assert_response(204)
    end
    it('destroy with non permissible asset') do
      @account.ci_relationships.unscoped.where(account_id: @account.id).destroy_all
      primary_asset = get_config_item_by_id(@asset_ids[0])
      secondary_asset = get_config_item_by_id(@asset_ids[1])
      relationship_id = create_relationship(primary_asset, secondary_asset, @account.relationship_types.first).id
      allow(Cmdb::ConfigItem).to(receive(:permissible).and_return(@account.config_items.where(display_id: ([]))))
      Sidekiq::Testing.inline! do
        delete(:bulk_destroy, controller_params(ids: relationship_id))
      end
      assert_response(403)

    end
    it('bulk destroy with valid ids') do
      @account.ci_relationships.unscoped.where(account_id: @account.id).destroy_all
      parent = @account.config_items.where(ci_type_id: @ci_types_by_label['Windows Server'].id)
      child = @account.config_items.where(ci_type_id: @ci_types_by_label['VMware Server'].id)
      rels = []
      Asset::RelationshipsTestHelper::SERVICE_ASSETS_PER_ACCOUNT.times do |i|
        (rels << create_relationship(parent[i], child[i], @account.relationship_types.first))
      end
      Sidekiq::Testing.inline! do
        delete(:bulk_destroy, controller_params(ids: rels.map(&:id).join(',')))
      end
      expect(Cmdb::CiRelationship.unscoped.where(account_id: @account.id)).to(be_empty)
      assert_response(204)
    end
    it('bulk destroy with invalid ids') do
      @account.ci_relationships.unscoped.where(account_id: @account.id).destroy_all
      parent = @account.config_items.where(ci_type_id: @ci_types_by_label['Windows Server'].id)
      child = @account.config_items.where(ci_type_id: @ci_types_by_label['VMware Server'].id)
      rels = []
      Asset::RelationshipsTestHelper::SERVICE_ASSETS_PER_ACCOUNT.times do |i|
        (rels << create_relationship(parent[i], child[i], @account.relationship_types.first))
      end
      last_id = rels.map(&:id).sort.pop
      invalid_ids = ((last_id + 1)..(last_id + 15)).map { |i| i }
      Sidekiq::Testing.inline! do
        delete(:bulk_destroy, controller_params(ids: invalid_ids.join(',')))
      end
      expect(Cmdb::CiRelationship.all).not_to be_empty
      assert_response(404)
    end
    it('bulk destroy with multi status') do
      @account.ci_relationships.unscoped.where(account_id: @account.id).destroy_all
      parent = @account.config_items.where(ci_type_id: @ci_types_by_label['Windows Server'].id)
      child = @account.config_items.where(ci_type_id: @ci_types_by_label['VMware Server'].id)
      rels = []
      Asset::RelationshipsTestHelper::SERVICE_ASSETS_PER_ACCOUNT.times do |i|
        (rels << create_relationship(parent[i], child[i], @account.relationship_types.first))
      end
      valid_ids = rels.map(&:id).sort
      last_id = valid_ids.pop
      invalid_ids = ((last_id + 1)..(last_id + 3)).map { |i| i }
      ids = (rels.map(&:id) + invalid_ids)
      Sidekiq::Testing.inline! do
        delete(:bulk_destroy, controller_params(ids: ids.join(',')))
      end
      expected_response = bulk_delete_success_pattern(valid_ids).concat(construct_bulk_delete_invalid_errors(invalid_ids))
      actual_response = parse_response(response.body)
      expect(Cmdb::CiRelationship.unscoped.where(account_id: @account.id)).to(be_empty)
      assert_response(207)
      expected_response.each do |exp_response|
        assert_includes(actual_response, exp_response)
      end
    end
    it('bulk create without required field') do
      post(:bulk_create, construct_params({}))
      assert_response(400)
      match_json([bad_request_error_pattern('relationships', :missing_field, code: :missing_field)])
    end
    it('bulk create with invalid field type') do
      improper_param = { relationships: ({ primary_id: 34, primary_type: 45 }) }
      post(:bulk_create, construct_params(improper_param))
      assert_response(400)
      match_json([bad_request_error_pattern('relationships', :invalid_array_contents, expected_data_type: :objects)])
    end
    it('bulk create with greater than max limit') do
      max_relationships_param = { relationships: ([]) }
      single_create_param = public_create_api_payload(@asset_ids[0], 'asset', @asset_ids[0], 'asset', @relationship_types[0])
      101.times do
        (max_relationships_param[:relationships] << single_create_param)
      end
      post(:bulk_create, construct_params(max_relationships_param))
      assert_response(400)
      match_json(request_error_pattern(:bulk_api_limit_exceed, resource: :relationships, current: max_relationships_param[:relationships].size, max: (Asset::RelationshipConstants::MAX_BULK_ITEMS)))
    end
    it('bulk create with success') do
      request_id = SecureRandom.uuid
      allow_any_instance_of(ActionController::TestRequest).to(receive(:uuid).and_return(request_id))
      allow(CloudAdapter::Storage).to receive(:store)
      single_create_param = public_create_api_payload(@asset_ids[0], 'asset', @asset_ids[0], 'asset', @relationship_types[0])
      post(:bulk_create, construct_params(relationships: ([single_create_param])))
      job_details = job_details_from_redis(Account.current.id, request_id)
      expect(AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES['QUEUED'].to_s).to(eq(job_details['status_id']))
      assert_response(202)
      actual_response = parse_response(response.body)
      expect(actual_response['job_id']).to(eq(request_id))
      expect(actual_response['href']).to(match("/api/v2/jobs/#{request_id}"))
    end
    it('bulk create with software asset') do
      request_id = SecureRandom.uuid
      allow_any_instance_of(ActionController::TestRequest).to(receive(:uuid).and_return(request_id))
      allow(CloudAdapter::Storage).to receive(:store)
      single_create_param = public_create_api_payload(@application_ids[0], 'software', @application_ids[1], 'software', @relationship_types[0])
      post(:bulk_create, construct_params(relationships: ([single_create_param])))
      assert_response(202)
      actual_response = parse_response(response.body)
      expect(actual_response['job_id']).to(eq(request_id))
      expect(actual_response['href']).to(match("/api/v2/jobs/#{request_id}"))
    end
    it('job queued and credits for bulk create') do
      relationships_param = { relationships: ([]) }
      single_create_param = public_create_api_payload(@asset_ids[0], 'asset', @asset_ids[0], 'asset', @relationship_types[0])
      20.times { (relationships_param[:relationships] << single_create_param) }
      request_id = SecureRandom.uuid
      allow_any_instance_of(ActionController::TestRequest).to(receive(:uuid).and_return(request_id))
      allow(CloudAdapter::Storage).to receive(:store)
      Sidekiq::Queues['lightweight_high'].clear
      post(:bulk_create, construct_params(relationships_param))
      expected_credit = ((relationships_param[:relationships].size.to_f / 5).ceil - 1)
      assert_response(202)
      expect(Sidekiq::Queues['lightweight_high'].size).to(eq(1))
      expect(RequestStore.store[:extra_credits]).to(eq(expected_credit))
    end
    it('create with invalid params') do
      stub_private_api
      create_param = public_create_api_payload(@asset_ids[0], 'asset', @asset_ids[0], 'asset', @relationship_types[0])
      create_param.merge!(invalid_param: 'not permitted param value')
      post(:create, construct_params(create_param))
      assert_response(400)
      match_json([bad_request_error_pattern('invalid_param', :invalid_field, code: :invalid_value)])
    end
    it('create with no required params') do
      stub_private_api
      post(:create, construct_params({}))
      assert_response(400)
      match_json([bad_request_error_pattern('primary_id', :missing_field), bad_request_error_pattern('secondary_id', :missing_field), bad_request_error_pattern('primary_type', :missing_field), bad_request_error_pattern('secondary_type', :missing_field), bad_request_error_pattern('relationship_type_id', :missing_field)])
    end
    it('create with improper param types') do
      stub_private_api
      create_param = public_create_api_payload('12', 'change', '13', 'release', '1')
      post(:create, construct_params(create_param))
      assert_response(400)
      match_json([bad_request_error_pattern('primary_id', :datatype_mismatch, code: :datatype_mismatch, prepend_msg: :input_received, given_data_type: :String, expected_data_type: 'Positive Integer'), bad_request_error_pattern('secondary_id', :datatype_mismatch, code: :datatype_mismatch, prepend_msg: :input_received, given_data_type: :String, expected_data_type: 'Positive Integer'), bad_request_error_pattern('primary_type', :not_included, list: 'asset,department,agent,requester,software'), bad_request_error_pattern('secondary_type', :not_included, list: 'asset,department,agent,requester,software'), bad_request_error_pattern('relationship_type_id', :datatype_mismatch, code: :datatype_mismatch, prepend_msg: :input_received, given_data_type: :String, expected_data_type: 'Positive Integer')])
    end
    it('create with self relationship') do
      stub_private_api
      asset_id = get_config_item_by_id(@asset_ids[0]).display_id
      create_param = public_create_api_payload(asset_id, 'asset', asset_id, 'asset', @relationship_types[0])
      post(:create, construct_params(create_param))
      assert_response(400)
      match_json([bad_request_error_pattern('primary_id', :self_relationship)])
    end
    it('create with non permissible assets') do
      stub_private_api
      primary_id = get_config_item_by_id(@asset_ids[0]).display_id
      secondary_id = get_config_item_by_id(@asset_ids[1]).display_id
      allow(Cmdb::ConfigItem).to(receive(:permissible).and_return(@account.config_items.where(display_id: ([]))))
      create_param = public_create_api_payload(primary_id, 'asset', secondary_id, 'asset', @relationship_types[0])
      post(:create, construct_params(create_param))
      assert_response(400)
      match_json([bad_request_error_pattern('primary_id', :inaccessible_or_invalid_config_item, config_item: primary_id), bad_request_error_pattern('secondary_id', :inaccessible_or_invalid_config_item, config_item: secondary_id)])
    end
    it('create with one permissible asset') do
      stub_private_api
      primary_id = get_config_item_by_id(@asset_ids[0]).display_id
      secondary_id = get_config_item_by_id(@asset_ids[1]).display_id
      allow(Cmdb::ConfigItem).to(receive(:permissible).and_return(@account.config_items.where(display_id: ([primary_id]))))
      create_param = public_create_api_payload(primary_id, 'asset', secondary_id, 'asset', @relationship_types[0])
      post(:create, construct_params(create_param))
      assert_response(400)
      match_json([bad_request_error_pattern('secondary_id', :inaccessible_or_invalid_config_item, config_item: secondary_id)])
    end
    it('create with invalid requester and agent field values') do
      stub_private_api
      @account.enable_relationship_api_replace_user_id_with_agent_id!
      invalid_requester_id = (@account.requesters.maximum(:id) + 100)
      invalid_agent_id = (@account.agents.maximum(:id) + 100)
      create_param = public_create_api_payload(invalid_requester_id, 'requester', invalid_agent_id, 'agent', @relationship_types[0])
      post(:create, construct_params(create_param))
      assert_response(400)
      match_json([bad_request_error_pattern('primary_id', :invalid_requester, requester: invalid_requester_id), bad_request_error_pattern('secondary_id', :invalid_agent, agent: invalid_agent_id)])
    ensure
      @account.clear_relationship_api_replace_user_id_with_agent_id!
    end
    it('create with invalid asset and department field values') do
      stub_private_api
      invalid_asset_id = (@account.config_items.maximum(:display_id) + 100)
      invalid_department_id = (@account.departments.maximum(:id) + 100)
      create_param = public_create_api_payload(invalid_asset_id, 'asset', invalid_department_id, 'department', @relationship_types[0])
      post(:create, construct_params(create_param))
      assert_response(400)
      match_json([bad_request_error_pattern('primary_id', :inaccessible_or_invalid_config_item, config_item: invalid_asset_id), bad_request_error_pattern('secondary_id', :invalid_department, department: invalid_department_id)])
    end
    it('create with invalid relationship type') do
      stub_private_api
      invalid_relationship_type_id = (@account.relationship_types.maximum(:id) + 100)
      primary_id = get_config_item_by_id(@asset_ids[0]).display_id
      secondary_id = get_config_item_by_id(@asset_ids[1]).display_id
      create_param = public_create_api_payload(primary_id, 'asset', secondary_id, 'asset', invalid_relationship_type_id)
      post(:create, construct_params(create_param))
      assert_response(400)
      match_json([bad_request_error_pattern('relationship_type_id', :invalid_relationship_type, relationship_type: invalid_relationship_type_id)])
    end
    it('create') do
      stub_private_api
      primary_id = get_config_item_by_id(@asset_ids[0]).display_id
      secondary_id = get_config_item_by_id(@asset_ids[1]).display_id
      create_param = public_create_api_payload(primary_id, 'asset', secondary_id, 'asset', @relationship_types[0])
      post(:create, construct_params(create_param))
      assert_response(201)
      relationship = @account.ci_relationships.find_by(primary_id: @asset_ids[0], primary_type: 'Cmdb::ConfigItem', secondary_id: @asset_ids[1], secondary_type: 'Cmdb::ConfigItem', relationship_id: @relationship_types[0])
      expect(relationship).to_not(be_nil)
      match_json('relationship' => relationship_pattern(relationship))
    end
    it('create with software asset') do
      stub_private_api
      primary_id = @application_ids[1]
      secondary_id = @application_ids[0]
      create_param = public_create_api_payload(primary_id, 'software', secondary_id, 'software', @relationship_types[0])
      post(:create, construct_params(create_param))
      assert_response(201)
      relationship = @account.ci_relationships.find_by(primary_id: @application_ids[1], primary_type: 'Cmdb::Application', secondary_id: @application_ids[0], secondary_type: 'Cmdb::Application', relationship_id: @relationship_types[0])
      expect(relationship).to_not(be_nil)
      match_json('relationship' => relationship_pattern(relationship))
    end
    it('create with already exists relationship') do
      stub_private_api
      primary = @account.departments.first
      secondary = @account.requesters.first
      rel_type = @account.relationship_types.first
      create_relationship(primary, secondary, rel_type)
      create_param = public_create_api_payload(primary.id, 'department', secondary.id, 'requester', rel_type.id)
      post(:create, construct_params(create_param))
      assert_response(400)
      match_json([bad_request_error_pattern('primary_id', nil, code: :invalid_value, prepend_msg: 'Association already exists')])
    end
    it('create when agent flag disabled') do
      stub_private_api
      @account.clear_relationship_api_replace_user_id_with_agent_id!
      agent_user_id = @agent1.user_id
      secondary_id = get_config_item_by_id(@asset_ids[1]).display_id
      rel_id = @account.relationship_types.first.id
      create_param = public_create_api_payload(agent_user_id, 'agent', secondary_id, 'asset', rel_id)
      post(:create, construct_params(create_param))
      assert_response(201)
      relationship = @account.ci_relationships.find_by(primary_id: @agent1.id, primary_type: 'Agent', secondary_id: @asset_ids[1], secondary_type: 'Cmdb::ConfigItem', relationship_id: rel_id)
      expect(relationship).to_not(be_nil)
    end
    it('create when agent flag enabled') do
      begin
        stub_private_api
        @account.enable_relationship_api_replace_user_id_with_agent_id!
        agent_id = @agent1.id
        secondary_id = get_config_item_by_id(@asset_ids[1]).display_id
        post(:create, construct_params(public_create_api_payload(agent_id, 'agent', secondary_id, 'asset', @relationship_types[0])))
        assert_response(201)
        relationship = @account.ci_relationships.find_by(primary_id: agent_id, primary_type: 'Agent', secondary_id: @asset_ids[1], secondary_type: 'Cmdb::ConfigItem', relationship_id: @relationship_types[0])
        expect(relationship).to_not(be_nil)
      ensure
        @account.clear_relationship_api_replace_user_id_with_agent_id!
      end
    end
    it('create with invalid user id when agent flag enabled') do
      begin
        stub_private_api
        @account.enable_relationship_api_replace_user_id_with_agent_id!
        invalid_user_id = @agent1.user_id
        secondary_id = get_config_item_by_id(@asset_ids[1]).display_id
        rel_type = @account.relationship_types.first
        create_param = public_create_api_payload(invalid_user_id, 'agent', secondary_id, 'asset', rel_type.id)
        post(:create, construct_params(create_param))
        assert_response(400)
        match_json([bad_request_error_pattern('primary_id', :invalid_agent, agent: invalid_user_id)])
      ensure
        @account.clear_relationship_api_replace_user_id_with_agent_id!
      end
    end
    it('destroy with valid relationship id') do
      stub_private_api
      primary = @account.departments.first
      secondary = @account.requesters.first
      rel_type = @account.relationship_types.first
      rel = create_relationship(primary, secondary, rel_type)
      delete(:destroy, controller_params(id: rel.id))
      assert_response(204)
    end
    it('destroy relationship') do
      stub_private_api
      primary = @account.departments.first
      secondary = @account.requesters.first
      rel_type = @account.relationship_types.first
      rel = create_relationship(primary, secondary, rel_type)
      delete(:destroy, controller_params(id: rel.id))
      assert_response(204)
    end
    it('destroy with invalid relationship id') do
      delete(:destroy, controller_params(id: -1))
      assert_response(404)
    end

    context 'Destroy case for Workspace privilege' do
      before_all do
        @test_workspace = create_workspace(primary: false)
        @accessible_asset = @account.config_items.last
        @accessible_application = @account.cmdb_applications.last
        @non_accessible_asset = create_config_item(workspace_id: @test_workspace.display_id)
        @non_accessible_application = create_cmdb_application(workspace_id: @test_workspace.display_id)
      end

      it('destroy relationship with manage_ci privilege for both items') do
        stub_private_api
        primary = @accessible_asset
        secondary = @accessible_application
        rel = create_relationship(primary, secondary, @account.relationship_types.first)
        delete(:destroy, controller_params(id: rel.id))
        assert_response(204)
      end

      it('destroy relationship with out manage_ci privilege for both items') do
        stub_private_api
        primary = @non_accessible_asset
        secondary = @non_accessible_application
        rel = create_relationship(primary, secondary, @account.relationship_types.first)
        delete(:destroy, controller_params(id: rel.id))
        assert_response(403)
        match_json(request_error_pattern(:access_denied))
      end

      it('destroy relationship with out manage_ci privilege for primary item') do
        stub_private_api
        primary = @non_accessible_application
        secondary = @accessible_application
        rel = create_relationship(primary, secondary, @account.relationship_types.first)
        delete(:destroy, controller_params(id: rel.id))
        assert_response(403)
        match_json(request_error_pattern(:access_denied))
      end

      it('destroy relationship with out manage_ci privilege for secondary item') do
        stub_private_api
        primary = @accessible_asset
        secondary = @non_accessible_application
        rel = create_relationship(primary, secondary, @account.relationship_types.first)
        delete(:destroy, controller_params(id: rel.id))
        assert_response(403)
        match_json(request_error_pattern(:access_denied))
      end

    end

  end
end
