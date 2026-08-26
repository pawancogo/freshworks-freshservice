require_relative("../../spec_helper")
module Asset
  RSpec.describe AssetTypeFieldsController, type: :controller, v2_controller: true do
    routes { Asset::Engine.routes }
    include(Asset::AssetTypeFieldsTestHelper)
    include(Cmdb::CmdbTestHelper)
    include(JsonPattern)
    include FreshreleaseHelper

    let(:auth_header) do
      generate_fr_jwt
    end

    before do
      setup
    end

    def set_headers
      Current.private_api = true
      @request.headers['Authorization'] = "Token #{auth_header}"
      @request.headers['run-as-user'] = @agent.email
      @request.env['HTTP_ACCEPT'] = 'application/json'
    end

    def reset_headers
      Current.private_api = false
      @request.headers['Authorization'] = nil
      @request.headers['run-as-user'] = nil
    end

    def wrap_cname(params = {})
      { :default_fields => params }
    end
    it("edit fetch default fields") do
      expected_response_keys = Cmdb::CmdbConstants::CI_DEFAULT_FIELDS.keys
      get(:edit_default_fields, controller_params({}))
      assert_response(200)
      response_json_keys = JSON.parse(response.body)["default_fields"].map { |hsh| hsh["name"] }
      expect(response_json_keys).to(eq(expected_response_keys))
    end

    it('edit_default_fields grouped by category') do
      stub_private_api
      get(:edit_default_fields, controller_params({ group_by: 'category' }))
      assert_response(200)
    end

    it('edit_default_fields to throw invalid field error when wrong query param is sent') do
      stub_private_api
      get(:edit_default_fields, controller_params({ grouped_by: 'category' }))
      assert_response(400)
      expected_error_msg = 'Unexpected/invalid field in request'
      response_error_msg = JSON.parse(response.body)['errors'][0]['message']
      expect(response_error_msg).to(eq(expected_error_msg))
    end

    it('edit_default_fields to throw error when wrong query param value is sent') do
      stub_private_api
      get(:edit_default_fields, controller_params({ group_by: 'categosry' }))
      assert_response(400)
      expected_error_msg = "It should be one of these values: 'category'"
      response_error_msg = JSON.parse(response.body)['errors'][0]['message']
      expect(response_error_msg).to(eq(expected_error_msg))
    end

    it('edit_default_fields to return fields when a custom agent having view_ci privilege') do
      view_ci_role = create_role(name: Faker::Name.name, privilege_list: ['view_ci'])
      view_ci_agent = add_test_agent(@account, role: view_ci_role.id)
      create_session(view_ci_agent)
      get(:edit_default_fields, controller_params({}))
      assert_response(200)
    end

    it('edit_default_fields should deny access when agent does not have view_ci privilege') do
      non_view_ci_role = create_role(name: Faker::Name.name, privilege_list: ['manage_tickets'])
      non_view_ci_agent = add_test_agent(@account, role: non_view_ci_role.id)
      create_session(non_view_ci_agent)
      stub_private_api
      get(:edit_default_fields, controller_params({}))
      assert_response(403)
    end

    it("edit fetch default fields for configured asset tag") do
      prefix = "TAG-"
      field_hash = Cmdb::CmdbConstants::CI_DEFAULT_FIELDS.deep_dup["asset_tag"].except(:category)
      field_hash["name"] = "asset_tag"
      field = @account.ci_type_fields.build(field_hash)
      field[:field_options][:prefix] = prefix
      field.save
      expected_response_keys = Cmdb::CmdbConstants::CI_DEFAULT_FIELDS.keys
      get(:edit_default_fields, controller_params({}))
      assert_response(200)
      response_array = JSON.parse(response.body)["default_fields"]
      response_json_keys = response_array.map { |hsh| hsh["name"] }
      expect(response_json_keys).to(eq(expected_response_keys))
      asset_tag_response = response_array.select { |hsh| (hsh["name"] == "asset_tag") }.first
      expect(asset_tag_response).to_not(be_nil)
      expect(asset_tag_response["field_options"]["prefix"]).to(eq(prefix))
    end

    context 'impact endpoint' do
      it 'should render impact field properties' do
        stub_private_api
        get(:impact, controller_params({}))
        assert_response(200)
        match_json(impacts_endpoint_response)
      end
    end

    it("update") do
      params_hash = [{ :name => "department", :required => true }, { :name => "name", :is_unique => true }, { :name => "asset_tag", :required => true }]
      expected_response = true
      put(:update_default_fields, construct_params({}, params_hash))
      assert_response(200)
      result = JSON.parse(response.body)["default_fields"]
      expect(result[0]["required"]).to(eq(expected_response))
      expect(result[1]["is_unique"]).to(eq(expected_response))
      expect(result[2]["required"]).to(eq(expected_response))
    end
    it("update with asset tag fields") do
      Cmdb::CiTypeField.create(:name => "asset_tag", :label => "Asset Tag", :field_type => "default_asset_tag", :required => false, :col_type => "text", :field_options => HashWithIndifferentAccess.new(:auto_generate => true, :prefix => "ASSET-"))
      tag_prefix = "TAG-"
      auto_generate = false
      params_hash = [{ :name => "asset_tag", :prefix => tag_prefix, :auto_generate => auto_generate }]
      put(:update_default_fields, construct_params({}, params_hash))
      assert_response(200)
      result = JSON.parse(response.body)["default_fields"]
      expect(result[0]["field_options"]["prefix"]).to(eq(tag_prefix))
      expect(result[0]["field_options"]["auto_generate"]).to(eq(auto_generate))
    end
    it("update with asset tag options for other fields") do
      tag_prefix = "TAG-"
      auto_generate = false
      params_hash = [{ :name => "name", :prefix => tag_prefix, :auto_generate => auto_generate }]
      put(:update_default_fields, construct_params({}, params_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("prefix", "", :prepend_msg => "This property is not allowed for name field"), bad_request_error_pattern("auto_generate", "", :prepend_msg => "This property is not allowed for name field")])
    end
    it("update with asset tag prefix as integer") do
      tag_prefix = 2
      params_hash = [{ :name => "asset_tag", :prefix => tag_prefix }]
      put(:update_default_fields, construct_params({}, params_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("prefix", :datatype_mismatch, :expected_data_type => "String")])
    end
    it("update with asset tag prefix longer than permitted") do
      tag_prefix = ("a" * 250)
      params_hash = [{ :name => "asset_tag", :prefix => tag_prefix }]
      put(:update_default_fields, construct_params({}, params_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("prefix", "", :prepend_msg => "Has 250 characters, it can have maximum of 200 characters")])
    end
    it("update to throw invalid field error") do
      params_hash = default_fields = [{ :name => "asset_tag", :is_unique => false, :col_type => "text" }]
      expected_error_msg = "Unexpected/invalid field in request"
      put(:update_default_fields, construct_params({}, params_hash))
      assert_response(400)
      response_error_msg = JSON.parse(response.body)["errors"][0]["message"]
      expect(response_error_msg).to(eq(expected_error_msg))
    end
    it("update to throw default field change error") do
      params_hash = [{ :name => "name", :required => false }]
      expected_error_msg = "Can't change required property for name field. It is mandatory by default"
      put(:update_default_fields, construct_params({}, params_hash))
      assert_response(400)
      response_error_msg = JSON.parse(response.body)["errors"][0]["message"]
      expect(response_error_msg).to(eq(expected_error_msg))
    end
    it("update unique for disallowed fields") do
      params_hash = [{ :name => "used_by", :is_unique => true }]
      expected_error_msg = "Can't change unique property for used_by field"
      put(:update_default_fields, construct_params({}, params_hash))
      assert_response(400)
      response_error_msg = JSON.parse(response.body)["errors"][0]["message"]
      expect(response_error_msg).to(eq(expected_error_msg))
    end
    it("update for invalid fields") do
      params_hash = [{ :name => "invalid", :required => true }]
      expected_error_msg = "invalid is not valid default field"
      put(:update_default_fields, construct_params({}, params_hash))
      assert_response(400)
      response_error_msg = JSON.parse(response.body)["errors"][0]["message"]
      expect(response_error_msg).to(eq(expected_error_msg))
    end
    it("update for invalid values") do
      params_hash = [{ :name => "asset_tag", :is_unique => "\u0BA8\u0BA9\u0BCD\u0BB1\u0BBF" }]
      expected_error_msg = "Invalid value. is_unique must be true/false"
      put(:update_default_fields, construct_params({}, params_hash))
      response_error_msg = JSON.parse(response.body)["errors"][0]["message"]
      assert_response(400)
      expect(response_error_msg).to(eq(expected_error_msg))
    end
    it("update tag auto generate with invalid values") do
      params_hash = [{ :name => "asset_tag", :auto_generate => "\u0BA8\u0BA9\u0BCD\u0BB1\u0BBF" }]
      expected_error_msg = "Invalid value. auto_generate must be true/false"
      put(:update_default_fields, construct_params({}, params_hash))
      response_error_msg = JSON.parse(response.body)["errors"][0]["message"]
      assert_response(400)
      expect(response_error_msg).to(eq(expected_error_msg))
    end
    it("show asset type fields hardware type") do
      test_ci_type = create_ci_type(:parent_ci_type => 3, :ancestry => "3")
      get(:fields, controller_params(:id => test_ci_type.id))
      match_json(asset_and_default_type_fields_pattern(test_ci_type))
      test_ci_type.destroy
    end
    it('show asset type fields for hardware type along with domain choices') do
      allow(Current).to(receive(:private_api?).and_return(true))
      domain = @account.domains.create(name: 'test.com')
      get(:fields, controller_params(id: Cmdb::CiType.hardware.id))
      assert_response(200)
      resp = JSON.parse(response.body)
      expect(resp['asset_type_fields'].third['fields'].find { |f| f['name'].eql?("domain_#{Cmdb::CiType.hardware.id}") }['choices'][0]['value']).to eq('test.com')
      expect(resp['asset_type_fields'][3]['fields'].find { |f| f['name'].eql?('depreciation_id') }['choices'].count).to eq(3)
      domain.destroy
    end
    it("show asset type fields hardware type private api call") do
      set_headers
      allow(Current).to(receive(:private_api?).and_return(true))
      allow(self).to(receive(:msp_enabled?).and_return(true))
      test_ci_type = create_ci_type(:parent_ci_type => 3, :ancestry => "3")
      get(:fields, controller_params(:id => test_ci_type.id))
      assert_response(200)
      test_ci_type.destroy
    end
    it("show asset type fields non hardware type") do
      test_ci_type = create_ci_type(:parent_ci_type => 1, :ancestry => "1")
      get(:fields, controller_params(:id => test_ci_type.id))
      match_json(asset_and_default_type_fields_pattern(test_ci_type))
      test_ci_type.destroy
    end
    it("show asset type fields business services") do
      test_ci_type = create_ci_type(:parent_ci_type => 21, :ancestry => "1")
      get(:fields, controller_params(:id => test_ci_type.id))
      match_json(asset_and_default_type_fields_pattern(test_ci_type))
      test_ci_type.destroy
    end
    it("show asset type fields with inavlid id") do
      rand_id = Time.now.to_i
      get(:fields, controller_params(:id => rand_id))
      assert_response(404)
    end
    it("fields with view ci priv ember source") do
      begin
        (view_ci_role = create_role(:name => Faker::Name.name, :privilege_list => (["view_ci"]))
        view_ci_agent = add_test_agent(@account, :role => view_ci_role.id)
        create_session(view_ci_agent)
        stub_private_api
        set_authorization_nil
        test_ci_type = create_ci_type(:parent_ci_type => 21, :ancestry => "1")
        get(:fields, controller_params(:id => test_ci_type.id))
        assert_response(200)
        expect(true).to(eq((JSON.parse(response.body)["asset_type_fields"].count > 0))))
      ensure
        stub_public_api
      end
    end
    it("fields with view ci priv public api") do
      view_ci_role = create_role(:name => Faker::Name.name, :privilege_list => (["view_ci"]))
      view_ci_agent = add_test_agent(@account, :role => view_ci_role.id)
      create_session(view_ci_agent)
      test_ci_type = create_ci_type(:parent_ci_type => 21, :ancestry => "1")
      get(:fields, controller_params(:id => test_ci_type.id))
      assert_response(200)
      expect(true).to(eq((JSON.parse(response.body)['asset_type_fields'].count > 0)))
    end
    it("services type fields to have health choices with serv awns and post ga flag enabled") do
      begin
        set_headers
        stub_private_api
        @account.features.service_awareness.create
        get(:fields, controller_params(:id => Cmdb::CiType.services.id))
        resp = JSON.parse(response.body)
        expect(resp['asset_type_fields'][-1]['fields']&.detect(name: "health_#{Cmdb::CiType.services.id}")&.first['choices']).to(eq(@account.ci_type_fields.where('field_type = \'default_health\'').first.field_choices_hash))
      ensure
        (@account.features.service_awareness.destroy)
      end
    end

    describe 'fields with custom lookup type' do
      let(:test_ci_type) { create_ci_type(parent_ci_type: 21, ancestry: '1') }

      after do
        test_ci_type.destroy
      end

      context 'for public API' do
        it 'renders lookup field with field_type as custom_lookup and not includes lookup_config' do
          test_ci_type_field = create_ci_type_field(
            ci_type_id: test_ci_type.id,
            label: Faker::Lorem.words(number: 2).join(' '),
            field_type: 'custom_lookup',
            column_name: 'lf_bigint_ci_01',
            field_options: { data_source: '2' }
          )

          get(:fields, controller_params(id: test_ci_type.id))
          resp = JSON.parse(response.body)

          field = resp['asset_type_fields'][-1]['fields'].find { |f| f['name'] == test_ci_type_field.name }
          expect(field['field_type']).to eq('lookup')
          expect(field.key?('lookup_config')).to be_falsey
        end
      end

      context 'for private API' do
        before { stub_private_api }

        it 'renders lookup field with lookup_config and condition fields' do
          test_ci_type_field = create_ci_type_field(
            ci_type_id: test_ci_type.id,
            label: Faker::Lorem.words(number: 2).join(' '),
            field_type: 'custom_lookup',
            column_name: 'lf_bigint_ci_01',
            field_options: {
              data_source: '2',
              conditions: [{ name: 'department_id', operator: 'is', value: '5', display_name: 'HR' }]
            }
          )

          get(:fields, controller_params(id: test_ci_type.id))
          resp = JSON.parse(response.body)

          field = resp['asset_type_fields'][-1]['fields'].find { |f| f['name'] == test_ci_type_field.name }
          expect(field['field_type']).to eq('lookup')
          expect(field['lookup_config']).not_to be_nil
          expect(field['lookup_config']['condition_fields'].size).to eq(1)
        end
      end
    end

    it("index with only default and association fields") do
      set_headers
      stub_private_api
      get(:index, controller_params(:field_type => "default_fields"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["default_fields"][0]["name"]).to(eq("name"))
      expect(actual_response['default_fields'][0]['label']).to(eq('Display Name')) # TO-DO: [FS-164836] - change to 'Name'
      expect(actual_response["default_fields"][1]["name"]).to(eq("ci_type_name"))
      expect(actual_response["default_fields"][1]["label"]).to(eq("Asset Type"))
    end
    it("index with only default association fields on multiworkspace") do
      begin
        set_headers
        stub_private_api
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
        allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
        get(:index, controller_params(:field_type => "default_fields"))
        assert_response(200)
        actual_response = parse_response(response.body)
        actual_default_fields_labels = actual_response["default_fields"].map { |field| field["label"] }
        actual_default_fields_names = actual_response["default_fields"].map { |field| field["name"] }
        assert_includes(actual_default_fields_labels, I18n.t("cmdb.items.new.workspace"))
        assert_includes(actual_default_fields_names, Cmdb::AssetAssociationConstants::WORKSPACE_FIELD_NAME)
      ensure

      end
    end
    it("index with only type fields") do
      set_headers
      stub_private_api
      get(:index, controller_params(:field_type => "type_fields", :per_page => 10, :page => 1))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["type_fields"][0]["type_field_id"]).to(eq(1))
      expect(actual_response["type_fields"][0]["label"]).to(eq("Product"))
      expect(actual_response["type_fields"][0]["ancestry"][0]).to(eq("Hardware"))
    end
    it('index with only type fields without module_name params') do
      User.first.to_liquid.assigned_assets
      set_headers
      stub_private_api
      get(:index, controller_params(field_type: 'type_fields', per_page: 10, page: 1))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response['type_fields'].first.key?('name')).to(eq(false))
    end
    it('index with only type fields and module name params') do
      User.first.to_liquid.assigned_assets
      set_headers
      stub_private_api
      get(:index, controller_params(field_type: 'type_fields', include_field_name: 'true', per_page: 10, page: 1))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response['type_fields'].first.key?('name')).to(eq(true))
    end
    it("index invalid field type") do
      set_headers
      stub_private_api
      get(:index, controller_params)
      assert_response(400)
    end

    it('should render author_type, author_id, last_updated_source and last_updated_source_id') do
      set_headers
      expected_fields = [{ name: 'author_type', label: 'Created by - Source'}, {name: 'created_user_name', label: 'Created by - User'}, {name: 'created_at', label: 'Created Date'}, {name: 'last_updated_source', label: 'Last updated by - Source'}, {name: 'last_updated_user_name', label: 'Last updated by - User' }]
      stub_private_api
      get(:index, controller_params(field_type: 'default_fields'))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_fields.each do |field|
        result = actual_response['default_fields'].find { |default_field| default_field['name'] == field[:name] }
        expect(result).to eq(field.with_indifferent_access)
      end
    end

    it('should render impact field') do
      set_headers
      stub_private_api
      get(:index, controller_params(field_type: 'default_fields'))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response['default_fields'].find { |default_field| default_field['name'] == 'impact' }).not_to be_nil
    end

    context 'private api - asset type fields' do

      it('index with choices for cloud asset type') do
        set_headers
        stub_private_api
        cloud_asset_type = @account.ci_types.cloud

        get :fields, controller_params(id: cloud_asset_type.id)

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        cloud_fields = parsed_response['asset_type_fields'].last['fields']
        region_field_name = type_field_name('default_region')
        provider_field_name = type_field_name('default_provider_type')
        availability_zone_field_name = type_field_name('default_cd_availability_zone')
        [region_field_name, provider_field_name, availability_zone_field_name].each do |field_name|
          expect(cloud_fields.find { |field| field['name'] == field_name }['choices']).not_to be_nil
        end
      ensure
        stub_public_api
      end

      it('index cloud asset type fields include cloud discovery flag') do
        set_headers
        stub_private_api
        cloud_asset_type = @account.ci_types.cloud

        get :fields, controller_params({id: cloud_asset_type.id, except_cloud_discovery_fields: true})

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        cloud_fields = parsed_response['asset_type_fields'].last['fields']
        region_field_name = type_field_name('default_region')
        provider_field_name = type_field_name('default_provider_type')
        availability_zone_field_name = type_field_name('default_cd_availability_zone')
        [region_field_name, provider_field_name, availability_zone_field_name].each do |field_name|
          expect(cloud_fields.find { |field| field['name'] == field_name }['is_cloud_discovery_field']).to(eq(true))
        end
      ensure
        stub_public_api
      end

      it('index for department choices with cloud asset type and department search feature disabled') do
        set_headers
        stub_private_api
        cloud_asset_type = @account.ci_types.cloud
        create_department unless @account.departments.exists?
        allow_any_instance_of(Account).to receive(:department_search_enabled?).and_return(false)

        get :fields, controller_params(id: cloud_asset_type.id)

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        cloud_default_fields = parsed_response['asset_type_fields'][1]['fields']
        expect(cloud_default_fields.find { |field| field['name'] == 'department_id' }['choices']).not_to be_nil
      ensure
        stub_public_api
      end

      it('index for department choices with cloud asset type and department search feature enabled') do
        set_headers
        stub_private_api
        cloud_asset_type = @account.ci_types.cloud
        create_department unless @account.departments.exists?
        allow_any_instance_of(Account).to receive(:department_search_enabled?).and_return(true)

        get :fields, controller_params(id: cloud_asset_type.id)

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        cloud_default_fields = parsed_response['asset_type_fields'][1]['fields']
        expect(cloud_default_fields.find { |field| field['name'] == 'department_id' }['choices']).to be_nil
      ensure
        stub_public_api
      end

      it('index for department choices with non cloud asset type') do
        set_headers
        stub_private_api
        hardware_asset_type = @account.ci_types.hardware
        create_department unless @account.departments.exists?

        get :fields, controller_params(id: hardware_asset_type.id)

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        hardware_default_fields = parsed_response['asset_type_fields'][1]['fields']
        expect(hardware_default_fields.find { |field| field['name'] == 'department_id' }['choices']).to be_nil
      ensure
        stub_public_api
      end

      it('index hardware fields after the position change') do
        set_headers
        stub_private_api
        hardware_asset_type = @account.ci_types.hardware
        Cmdb::CiTypeField.update_position(hardware_asset_type.id, 3)
        get :fields, controller_params(id: hardware_asset_type.id)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        stub_public_api
      end

      it('field type choices to include top 50 instance type choices only if itam_dynamic_dropdown migration is enabled') do
        set_headers
        stub_private_api
        @account.enable_advanced_cloud_hierarchy_migration!
        Erm::Migrate::ItamDynamicDropdown.migrate
        @account.enable_itam_dynamic_dropdown!
        aws_vm_asset_type = @account.ci_types.where('ref_id = ?', Cmdb::CmdbConstants::CI_TYPES[:compute_aws_vm]).first
        get :fields, controller_params(id: aws_vm_asset_type.id)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expected_instance_type_choices = parsed_response['asset_type_fields'][4]['fields'][16]['choices'].size
        expect(expected_instance_type_choices).to be_eql(Cmdb::StaticDropDownField::INSTANCE_TYPE_TOP_50.size)
      ensure
        stub_public_api
      end

      it('field type choices to include 1256 instance type choices from constant if itam_dynamic_dropdown migration is disabled') do
        set_headers
        stub_private_api
        allow(Account).to receive(:current).and_return(@account)
        allow(Account.current).to receive(:itam_dynamic_dropdown?).and_return(false)
        aws_vm_asset_type = @account.ci_types.where('ref_id = ?', Cmdb::CmdbConstants::CI_TYPES[:compute_aws_vm]).first
        get :fields, controller_params(id: aws_vm_asset_type.id)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expected_instance_type_choices = parsed_response['asset_type_fields'][4]['fields'][16]['choices'].uniq.size
        expect(expected_instance_type_choices).to be_eql(Cmdb::StaticDropDownField::INSTANCE_TYPE_LIST.uniq.size)
      ensure
        stub_public_api
      end
    end

    after do
      Cmdb::CiTypeField.where(:ci_type_id => ([nil, 0])).destroy_all
    end

    after(:each) do
      reset_headers
    end
  end
end
