require_relative("../../spec_helper")
require_relative 'shared_examples_asset_types_controller_spec.rb'
module Asset
  RSpec.describe AssetTypesController, type: :controller, v2_controller: true do
    routes { Asset::Engine.routes }
    include(Asset::AssetTypesTestHelper)
    include(Cmdb::CmdbTestHelper)
    include(Cmdb::ProductHelper)
    include(JsonPattern)
    before  { setup }
    include_examples 'index action specs'
    it("index with link header") do
      per_page = 5
      get(:index, controller_params(:per_page => per_page))
      assert_response(200)
      expect((JSON.parse(response.body)["asset_types"].count == per_page)).to(be_truthy)
      expect(response.headers["Link"]).to(eq("<http://#{@request.host}/api/v2/asset_types?per_page=#{per_page}&page=2>; rel=\"next\""))
    end

    context 'sorting' do
      it 'should sort types in ascending order ordered by updated_at' do
        stub_private_api
        @account.ci_types.last.update!(updated_at: 1.day.ago)
        expected_ci_type = @account.ci_types.order(updated_at: :asc).first
        get(:index, controller_params(order_by: 'updated_at', order_type: 'asc'))
        assert_response(200)
        expect(expected_ci_type.label).to(eq(JSON.parse(response.body)['asset_types'][0]['name']))
      end

      it 'should sort types in descending order ordered by created_at' do
        stub_private_api
        @account.ci_types.last.update!(created_at: Time.current + 1.day)
        expected_ci_type = @account.ci_types.order(created_at: :desc).first
        get(:index, controller_params(order_by: 'created_at', order_type: 'desc'))
        assert_response(200)
        expect(expected_ci_type.label).to(eq(JSON.parse(response.body)['asset_types'][0]['name']))
      end
    end

    it("list all") do
      stub_private_api
      @request.headers['authorization'] = 'Bearer fwoauth_tokenval'
      BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
      ci_types_count = @account.ci_types.visible.count
      get(:index, controller_params(:filter => "list_all"))
      assert_response(200)
      expect(ci_types_count).to(eq(JSON.parse(response.body)["asset_types"].count))
    ensure
      stub_public_api
    end
    it("subtypes") do
      get(:subtypes, controller_params(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services]))
      assert_response(200)
      asset_types = Cmdb::CiType.where("ref_id >= ? AND ref_id <= ?", Cmdb::CmdbConstants::CI_TYPES[:services], Cmdb::CiType.max_ref_id(Cmdb::CmdbConstants::CI_TYPES[:services])).order("ref_id")
      match_json(asset_type_index_pattern(asset_types))
    end
    it("subtypes for child asset type") do
      get(:subtypes, controller_params(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:computer]))
      assert_response(200)
      asset_types = Cmdb::CiType.where("ref_id >= ? AND ref_id <= ?", Cmdb::CmdbConstants::CI_TYPES[:computer], Cmdb::CiType.max_ref_id(Cmdb::CmdbConstants::CI_TYPES[:computer])).order("ref_id")
      match_json(asset_type_index_pattern(asset_types))
    end
    it('subtypes with source mkp should return with default_name') do
      get(:subtypes, controller_params( ref_id: Cmdb::CmdbConstants::CI_TYPES[:services], source: 'mkp'))
      assert_response(200)
      asset_types = Cmdb::CiType.where('ref_id >= ? AND ref_id <= ?', Cmdb::CmdbConstants::CI_TYPES[:services], Cmdb::CiType.max_ref_id(Cmdb::CmdbConstants::CI_TYPES[:services])).order('ref_id')
      match_json(asset_type_index_pattern(asset_types, mkp_source: true))
    end
    it('subtypes with other source should return error') do
      get(:subtypes, controller_params(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services], source: 'test'))
      assert_response(400)
      match_json([bad_request_error_pattern('source', :invalid_value)])
    end
    it("subtypes for asset type without any subtypes") do
      get(:subtypes, controller_params(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:consumable]))
      assert_response(200)
      expect(1).to(eq(JSON.parse(response.body)["asset_types"].count))
    end
    it("subtypes without ref id") do
      get(:subtypes, controller_params)
      assert_response(400)
      match_json([bad_request_error_pattern("ref_id", "This field cannot be empty", code: 'missing_field')])
    end
    it("subtypes with invalid ref id") do
      get(:subtypes, controller_params(:ref_id => 1234))
      assert_response(404)
    end
    it("subtypes with view ci priv ember source") do
      begin
        (view_ci_role = create_role(:name => Faker::Name.name, :privilege_list => (["view_ci"]))
        view_ci_agent = add_test_agent(@account, :role => view_ci_role.id)
        create_session(view_ci_agent)
        stub_private_api
        set_authorization_nil
        get(:subtypes, controller_params(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services]))
        assert_response(200)
        expect(true).to(eq((JSON.parse(response.body)["asset_types"].count > 0))))
      ensure
        stub_public_api
      end
    end
    it("subtypes with view ci priv public api") do
      view_ci_role = create_role(:name => Faker::Name.name, :privilege_list => (["view_ci"]))
      view_ci_agent = add_test_agent(@account, :role => view_ci_role.id)
      create_session(view_ci_agent)
      get(:subtypes, controller_params(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services]))
      assert_response(403)
    end
    it("show") do
      test_ci_type = create_ci_type(:parent_ci_type => 3)
      get(:show, controller_params(:id => test_ci_type.id))
      assert_response(200)
      test_ci_type.destroy
    end
    it("show asset type") do
      test_ci_type = create_ci_type(:parent_ci_type => 3)
      get(:show, controller_params(:id => test_ci_type.id))
      assert_response(200)
      match_json(asset_type_pattern(test_ci_type))
      test_ci_type.destroy
    end
    it("create") do
      ci_type_name = "#{Faker::Lorem.words(number: 1).join}"
      post(:create, construct_params(:name => ci_type_name, :parent_asset_type_id => 1, :description => "asset type create test"))
      assert_response(201)
      ci_type = Cmdb::CiType.find_by(:label => ci_type_name)
      expect(ci_type).to_not(be_nil)
      match_json(asset_type_pattern(ci_type))
      ci_type.destroy
    end
    it("create for custom root type") do
      ci_type_name = "#{Faker::Lorem.words(number: 1).join}"
      post(:create, construct_params(:name => ci_type_name))
      assert_response(201)
      ci_type = Cmdb::CiType.find_by(:label => ci_type_name)
      expect(ci_type).to_not(be_nil)
      match_json(asset_type_pattern(ci_type))
      ci_type.destroy
    end
    it("create with duplicate name") do
      ci_type_name = "test asset"
      post(:create, construct_params(:name => ci_type_name, :parent_asset_type_id => 1, :description => "asset type create test"))
      assert_response(201)
      post(:create, construct_params(:name => ci_type_name, :parent_asset_type_id => 1, :description => "asset type create test"))
      assert_response(400)
      match_json([bad_request_error_pattern("name", I18n.t('admin.workflow.name_taken'))])
      Cmdb::CiType.find_by(:label => ci_type_name).destroy
    end
    it("create for more than 5 custom root level asset types") do
      5.times { create_ci_type }
      post(:create, construct_params(:name => "custom root level 6"))
      assert_response(400)
      match_json([bad_request_error_pattern("base", "Cannot add more than 5 custom Asset types at root level.")])
    end
    it("create with invalid params") do
      post(:create, construct_params(:invalid_param => "invalid"))
      assert_response(400)
      match_json([bad_request_error_pattern("invalid_param", :invalid_field)])
    end
    it("create with missing name field") do
      post(:create, construct_params(:parent_asset_type_id => 1))
      assert_response(400)
      match_json([bad_request_error_pattern("name", :missing_field)])
    end
    it("create with empty name field") do
      post(:create, construct_params(:name => "", :parent_asset_type_id => 1))
      assert_response(400)
      match_json([bad_request_error_pattern("name", :blank)])
    end
    it("create with name more than 255 chars") do
      post(:create, construct_params(:name => ("a" * 260), :parent_asset_type_id => 1))
      assert_response(400)
      match_json([bad_request_error_pattern("name", :too_long_too_short, :current_count => 260, :element_type => "characters", :max_count => 255, :min_count => 1)])
    end
    it("create with invalid datatype for parent id") do
      post(:create, construct_params(:name => "test asset type", :parent_asset_type_id => "invalid_type"))
      assert_response(400)
      match_json([bad_request_error_pattern("parent_asset_type_id", :datatype_mismatch, :expected_data_type => "Integer", :prepend_msg => :input_received, :given_data_type => (String))])
    end
    it("create with non existing parent id") do
      parent_id = (Cmdb::CiType.last.id + 5)
      post(:create, construct_params(:name => "test asset type", :parent_asset_type_id => parent_id))
      assert_response(400)
      match_json([bad_request_error_pattern("parent_asset_type_id", "", :prepend_msg => "invalid parent asset type id", :code => :invalid_value)])
    end
    it("create with invalid datatype for description") do
      post(:create, construct_params(:name => "test asset type", :parent_asset_type_id => 1, :description => Time.now.to_i))
      assert_response(400)
      match_json([bad_request_error_pattern("description", :datatype_mismatch, :expected_data_type => "String", :prepend_msg => :input_received, :given_data_type => (Integer))])
    end
    it("create with parent id more than 5 levels") do
      level_1_ci_type = create_ci_type(:parent_ci_type => 1, :ancestry => "1", :ancestry_depth => 1)
      level_2_ci_type = create_ci_type(:parent_ci_type => level_1_ci_type.id, :ancestry => ("#{level_1_ci_type.ancestry}/#{level_1_ci_type.id.to_s}"), :ancestry_depth => 2)
      level_3_ci_type = create_ci_type(:parent_ci_type => level_2_ci_type.id, :ancestry => ("#{level_2_ci_type.ancestry}/#{level_2_ci_type.id.to_s}"), :ancestry_depth => 3)
      level_4_ci_type = create_ci_type(:parent_ci_type => level_3_ci_type.id, :ancestry => ("#{level_3_ci_type.ancestry}/#{level_3_ci_type.id.to_s}"), :ancestry_depth => 4)
      post(:create, construct_params(:name => "test asset type", :parent_asset_type_id => level_4_ci_type.id))
      assert_response(400)
      match_json([bad_request_error_pattern("base", "We allow only 5 levels.")])
    end
    it("update name") do
      asset_type = create_ci_type(:parent_ci_type => 3)
      type_name = "Updated Asset"
      description = "Updated Asset description"
      put(:update, construct_params(:id => asset_type.id, :name => type_name))
      assert_response(200)
      match_json(asset_type_update_pattern(asset_type))
      expect(type_name).to(eq(JSON.parse(response.body)["asset_type"]["name"]))
    end
    it("update description") do
      asset_type = get_sample
      description = "Updated Asset description"
      put(:update, construct_params(:id => asset_type.id, :description => description))
      assert_response(200)
      expect(description).to(eq(JSON.parse(response.body)["asset_type"]["description"]))
    end
    it("update asset type invisibility") do
      asset_type = get_sample
      put(:update, construct_params(:id => asset_type.id, :visible => false))
      assert_response(200)
      expect(false).to(eq(JSON.parse(response.body)["asset_type"]["visible"]))
      asset_type.enable_disable_recursively = true
      asset_type.disabled = false
      asset_type.save
    end
    it("update asset type visibility") do
      asset_type = get_sample
      asset_type.enable_disable_recursively = true
      asset_type.disabled = true
      asset_type.save
      put(:update, construct_params(:id => asset_type.id, :visible => true))
      assert_response(200)
      expect(true).to(eq(JSON.parse(response.body)["asset_type"]["visible"]))
    end
    it("update enable child with disabled parent") do
      parent_asset_type = @account.ci_types.cloud
      child_asset_type = create_ci_type(
        parent_ci_type: parent_asset_type.id,
        ancestry: parent_asset_type.id.to_s,
        ancestry_depth: (parent_asset_type.ancestry_depth + 1)
      )
      parent_asset_type.enable_disable_recursively = true
      parent_asset_type.disabled = true
      parent_asset_type.save
      put(:update, construct_params(:id => child_asset_type.id, :visible => true))
      assert_response(400)
      match_json([
        bad_request_error_pattern(:id, 'Custom asset types cannot be disabled/enabled', code: 'invalid_value'),
        bad_request_error_pattern(:id, 'Cannot enable since parent asset type is disabled', code: 'invalid_value')
      ])
      parent_asset_type.disabled = false
      parent_asset_type.save
      child_asset_type.destroy
    end
    it("update visibility for custom asset type") do
      custom_asset_type = create_ci_type
      put(:update, construct_params(:id => custom_asset_type.id, :visible => false))
      assert_response(400)
      match_json([bad_request_error_pattern(:id, "Custom asset types cannot be disabled/enabled", :code => "invalid_value")])
    end
    it("update invalid field") do
      asset_type = get_sample
      field_name = "invalid_field"
      put(:update, construct_params(:id => asset_type.id, field_name.to_sym => field_name))
      assert_response(400)
      match_json([bad_request_error_pattern(field_name, "Unexpected/invalid field in request", :code => "invalid_field")])
    end
    it("update invalid data type") do
      asset_type = get_sample
      put(:update, construct_params(:id => asset_type.id, :name => 1))
      assert_response(400)
      match_json([bad_request_error_pattern("name", "The value provided is of type Integer.It should be of type String", :code => "datatype_mismatch")])
    end
    it("destroy") do
      asset_type = create_ci_type(:parent_ci_type => 3)
      delete(:destroy, construct_params(:id => asset_type.id))
      assert_response(204)
      expect(@account.ci_types.find_by(:id => asset_type.id)).to(be_nil)
    end
    it("destroy default type") do
      asset_type = @account.ci_types.where(:is_default => 1).sample
      delete(:destroy, construct_params(:id => asset_type.id))
      assert_response(400)
      match_json([bad_request_error_pattern("base", "This operation is not allowed.", :code => "invalid_value")])
      asset_type.destroy
    end
    it("destroy type having asset") do
      asset_type = create_ci_type(:parent_ci_type => 3)
      asset = create_config_item(:ci_type_id => asset_type.id)
      delete(:destroy, construct_params(:id => asset_type.id))
      assert_response(400)
      match_json([bad_request_error_pattern("base", "Cannot delete Asset Type. Please delete all Assets/Products of this Asset Type ( and its child types, if any) and try again", :code => "invalid_value")])
      asset.destroy
    end
    it 'throw error when created_at passed' do
      asset_type_name = "test asset type - #{rand(100)}"
      args = construct_params(name: asset_type_name, created_at: 1.month.ago.to_datetime)
      post(:create, **args)
      assert_response(400)
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(:created_at, :invalid_field, {code: 'invalid_field'}).stringify_keys!])
      expect(@account.ci_types.find_by(name: asset_type_name)).to(be_nil)
    end
    it 'create type with created_at on partner migrations' do
      created_at = 1.month.ago.to_datetime
      args = construct_params(name: "test asset type - #{rand(100)}", created_at: created_at)
      request.headers[::ApplicationConcern::MIGRATION_HEADER] = PARTNER_MIGRATION_CONFIG[:hdm_token]
      post(:create, **args)
      assert_response(201)
      asset_type = JSON.parse(response.body)['asset_type']
      expect(asset_type.present?).to be true
      expect(asset_type['created_at'].to_datetime.to_i).to be_eql(created_at.to_i)
    end
    it 'throw error for invalid created_at on partner migrations' do
      asset_type_name = "test asset type - #{rand(100)}"
      request.headers[::ApplicationConcern::MIGRATION_HEADER] = PARTNER_MIGRATION_CONFIG[:hdm_token]
      args = construct_params(name: asset_type_name, created_at: 'abcd')
      post(:create, **args)
      assert_response(400)
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(:created_at, :bad_request, {code: 'invalid_value'}).stringify_keys!])
      expect(@account.ci_types.find_by(name: asset_type_name)).to(be_nil)
    end
    it 'throw error for future created_at on partner migrations' do
      asset_type_name = "test asset type - #{rand(100)}"
      request.headers[::ApplicationConcern::MIGRATION_HEADER] = PARTNER_MIGRATION_CONFIG[:hdm_token]
      args = construct_params(name: asset_type_name, created_at: 1.month.from_now.to_datetime)
      post(:create, **args)
      assert_response(400)
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(:created_at, :gt_now, {code: 'invalid_value'}).stringify_keys!])
      expect(@account.ci_types.find_by(name: asset_type_name)).to(be_nil)
    end
    it 'throw error for invalid created_at on partner migrations' do
      asset_type_name = "test asset type - #{rand(100)}"
      request.headers[::ApplicationConcern::MIGRATION_HEADER] = PARTNER_MIGRATION_CONFIG[:hdm_token]
      args = construct_params(name: asset_type_name, created_at: 1.month.ago.to_datetime)
      allow(DateTime).to receive(:strptime).and_return(false)
      post(:create, **args)
      assert_response(400)
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(:created_at, :bad_request, {code: 'invalid_value'}).stringify_keys!])
      expect(@account.ci_types.find_by(name: asset_type_name)).to(be_nil)
    end
    after do
      # Teardown must not use Product#destroy — before_destroy runs check_for_assoc_ci → root_ref_id →
      # Cmdb::CiType.find_from_cache, which only indexes Cmdb::CiType.visible. Products whose category_id
      # points at a disabled type (or stale cache vs Account.current) raise RecordNotFound. Also ensure
      # Account.current matches @account before touching CiType cache keys.
      @account.make_current
      Cmdb::CiType.clear_from_cache
      Itil::ProductVendor.where(account_id: @account.id).delete_all
      Itil::Product.where(account_id: @account.id).delete_all
      Cmdb::CiType.where(account_id: @account.id, :is_default => false).destroy_all
    end
  end
end
