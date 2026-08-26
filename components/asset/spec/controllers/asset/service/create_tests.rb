require_relative("../../../spec_helper")

shared_examples 'create_tests' do

  it("create without type fields") do
    asset_name = Faker::Lorem.words(number: 1).join
    asset_type_id = Cmdb::CiType.services.id
    post(:create, construct_params(:name => asset_name))
    assert_response(201)
    asset = Cmdb::ConfigItem.find_by(:name => asset_name)
    expect(asset).to_not(be_nil)
    expect(asset_type_id).to(eq(asset.ci_type_id))
    actual_response = parse_response(response.body)
    expected_response = service_show_pattern(asset, true)
    expect(actual_response).to(eq(expected_response))
    asset.destroy
  end

  it("create with custom field") do
    begin
      (asset_name = Faker::Lorem.words(number: 1).join
      asset_type_id = Cmdb::CiType.services.id
      custom_field = create_ci_type_field(:ci_type_id => asset_type_id)
      type_fields_hash = { custom_field.name => Faker::Lorem.words(number: 1).join }
      post(:create, construct_params(:name => asset_name, :type_fields => type_fields_hash))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = service_show_pattern(asset, true)
      expect(actual_response).to(eq(expected_response))
      asset.destroy)
    ensure
      custom_field.destroy
    end
  end

  it("create with nested fields") do
    begin
      (asset_name = Faker::Lorem.words(number: 1).join
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:support_service]).id
      custom_field = create_nested_custom_field(:ci_type_id => asset_type_id)
      type_fields_hash = nested_field_hash(custom_field)[:field_values]
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = service_show_pattern(asset, true)
      expect(actual_response).to(eq(expected_response))
      asset.destroy)
    ensure
      custom_field.destroy
    end
  end

  it("create with invalid type field dropdown value") do
    begin
      (asset_name = Faker::Lorem.words(number: 1).join
      asset_type_id = Cmdb::CiType.services.id
      custom_field = create_ci_type_field(:ci_type_id => asset_type_id, :field_type => "custom_dropdown", :col_type => "dropdown")
      type_fields_hash = { custom_field.name => Faker::Lorem.words(number: 1).join }
      post(:create, construct_params(:name => asset_name, :type_fields => type_fields_hash))
      assert_response(400)
      match_json([bad_request_error_pattern(custom_field.name, :"Value not present in dropdown")]))
    ensure
      custom_field.destroy
    end
  end

  it("create with valid type field dropdown value") do
    begin
      (asset_name = Faker::Lorem.words(number: 1).join
      asset_type_id = Cmdb::CiType.services.id
      custom_field = create_ci_type_field(:ci_type_id => asset_type_id, :field_type => "custom_dropdown", :col_type => "dropdown")
      type_fields_hash = { custom_field.name => custom_field.picklist_values.first.value }
      post(:create, construct_params(:name => asset_name, :type_fields => type_fields_hash))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = service_show_pattern(asset, ["type_fields"])
      expect(actual_response).to(eq(expected_response))
      asset.destroy)
    ensure
      custom_field.destroy
    end
  end

  it("create for child service asset type") do
    asset_name = Faker::Lorem.words(number: 1).join
    asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:it_service]).id
    post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id))
    assert_response(201)
    asset = Cmdb::ConfigItem.find_by(:name => asset_name)
    expect(asset).to_not(be_nil)
    actual_response = parse_response(response.body)
    expected_response = service_show_pattern(asset, true)
    expect(actual_response).to(eq(expected_response))
    asset.destroy
  end

  it("create with user email") do
    asset_name = Faker::Lorem.words(number: 1).join
    user = @account.users.first
    post(:create, construct_params(:name => asset_name, :user_email => user.email))
    assert_response(201)
    asset = Cmdb::ConfigItem.find_by(:name => asset_name)
    expect(asset).to_not(be_nil)
    actual_response = parse_response(response.body)
    expected_response = service_show_pattern(asset, true)
    expect(actual_response).to(eq(expected_response))
    expect(user.id).to(eq(actual_response["service"]["user_id"]))
    asset.destroy
  end

  it("create with invalid asset type id") do
    asset_name = Faker::Lorem.words(number: 1).join
    rand_id = Time.now.to_i
    post(:create, construct_params(:name => asset_name, :asset_type_id => rand_id))
    assert_response(400)
    match_json([bad_request_error_pattern("asset_type_id", rand_id, :code => :invalid_value, :prepend_msg => "There is no valid asset type which corresponds to this ID: ")])
  end

  it("create with non service asset type id") do
    asset_name = Faker::Lorem.words(number: 1).join
    asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
    post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id))
    assert_response(400)
    match_json([bad_request_error_pattern("asset_type_id", nil, :code => :invalid_value, :prepend_msg => "Asset type must be service")])
  end

  it("create with disabled service asset type") do
    begin
      (asset_name = Faker::Lorem.words(number: 1).join
      services_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:services])
      asset_type_id = services_type.id
      services_type.update(:disabled => true)
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id))
      assert_response(400)
      match_json([bad_request_error_pattern("asset_type_id", nil, :code => :invalid_value, :prepend_msg => "Service asset type is disabled")]))
    ensure
      (services_type.update(:disabled => false)
      Cmdb::CiType.clear_from_cache)
    end
  end

  it("create with health as operational and shm post ga flag enabled") do
    begin
      (
      asset_name = Faker::Lorem.words(number: 1).join
      post(:create, construct_params(:name => asset_name, :type_fields => ({ :"health_#{Cmdb::CiType.services.id}" => Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_VALUE[:operational].titleize })))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      expect(asset.health).to(eq(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:operational])))
    ensure
    end
  end

  it("create with health as operational and shm post ga flag disabled") do
    asset_name = Faker::Lorem.words(number: 1).join
    post(:create, construct_params(:name => asset_name, :type_fields => ({ :"health_#{Cmdb::CiType.services.id}" => Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_VALUE[:operational].titleize })))
    assert_response(201)
    asset = Cmdb::ConfigItem.find_by(:name => asset_name)
    expect(asset).to_not(be_nil)
    expect(asset.health).to(eq(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:operational]))
  end

  it("create with health as needs attention and shm post ga flag enabled") do
    begin
      (
      asset_name = Faker::Lorem.words(number: 1).join
      post(:create, construct_params(:name => asset_name, :type_fields => ({ :"health_#{Cmdb::CiType.services.id}" => Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_VALUE[:needs_attention].titleize })))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      expect(asset.health).to(eq(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention])))
    ensure
    end
  end

  it("create with health as needs attention and shm post ga flag disabled") do
    asset_name = Faker::Lorem.words(number: 1).join
    post(:create, construct_params(:name => asset_name, :type_fields => ({ :"health_#{Cmdb::CiType.services.id}" => Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_VALUE[:needs_attention].titleize })))
    assert_response(201)
    asset = Cmdb::ConfigItem.find_by(:name => asset_name)
    expect(asset).to_not(be_nil)
    expect(asset.health).to(eq(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention]))
  end

  it("create with invalid health") do
    post(:create, construct_params(:name => Faker::Lorem.words(number: 1).join, :type_fields => ({ :"health_#{Cmdb::CiType.services.id}" => 0 })))
    assert_response(400)
    match_json([bad_request_error_pattern("health_#{Cmdb::CiType.services.id}", :not_included, :list => Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_KEY.values.map(&:titleize).join(","))])
  end

  it("create with invalid field") do
    asset_name = Faker::Lorem.words(number: 1).join
    post(:create, construct_params(:name => asset_name, :invalid_param => "invalid"))
    assert_response(400)
    match_json([bad_request_error_pattern("invalid_param", :invalid_field)])
  end

  it("create without name") do
    post(:create, construct_params({}))
    assert_response(400)
    match_json([bad_request_error_pattern("name", :missing_field)])
  end

  it("create without mandatory type fields") do
    begin
      (asset_name = Faker::Lorem.words(number: 1).join
      asset_type_id = Cmdb::CiType.services.id
      custom_field = create_ci_type_field(:ci_type_id => asset_type_id, :required => true)
      post(:create, construct_params(:name => asset_name))
      assert_response(400)
      match_json([bad_request_error_pattern(custom_field.name, :missing_field)]))
    ensure
      custom_field.destroy
    end
  end

  it("create without mandatory default fields") do
    begin
      (asset_name = Faker::Lorem.words(number: 1).join
      mandatory_field = set_field_as_mandatory(:name => "group")
      post(:create, construct_params(:name => asset_name))
      assert_response(400)
      match_json([bad_request_error_pattern("group_id", :missing_field)]))
    ensure
      mandatory_field.destroy
    end
  end

  it("create with invalid agent id") do
    asset_name = Faker::Lorem.words(number: 1).join
    rand_id = Time.now.to_i
    post(:create, construct_params(:name => asset_name, :agent_id => rand_id))
    assert_response(400)
    match_json([bad_request_error_pattern("agent_id", "#{rand_id}", :code => :invalid_value, :prepend_msg => "There is no agent who corresponds to this ID: ")])
  end

  it("create with invalid user id") do
    asset_name = Faker::Lorem.words(number: 1).join
    rand_id = Time.now.to_i
    post(:create, construct_params(:name => asset_name, :user_id => rand_id))
    assert_response(400)
    match_json([bad_request_error_pattern("user_id", "#{rand_id}", :code => :invalid_value, :prepend_msg => "There is no user who corresponds to this ID: ")])
  end

  it("create with invalid group id") do
    skip("Fix duplicate key in error_messages.yml")
    asset_name = Faker::Lorem.words(number: 1).join
    rand_id = Time.now.to_i
    post(:create, construct_params(:name => asset_name, :group_id => rand_id))
    assert_response(400)
    match_json([bad_request_error_pattern("group_id", "#{rand_id}", :code => :invalid_value, :prepend_msg => "There is no group which corresponds to this ID: ")])
  end

  it("create with invalid department") do
    asset_name = Faker::Lorem.words(number: 1).join
    rand_id = Time.now.to_i
    post(:create, construct_params(:name => asset_name, :department_id => rand_id))
    assert_response(400)
    match_json([bad_request_error_pattern("department_id", "#{rand_id}", :code => :invalid_value, :prepend_msg => "There is no department which corresponds to this ID: ")])
  end

  it("create with invalid location") do
    asset_name = Faker::Lorem.words(number: 1).join
    rand_id = Time.now.to_i
    post(:create, construct_params(:name => asset_name, :location_id => rand_id))
    assert_response(400)
    match_json([bad_request_error_pattern("location_id", "#{rand_id}", :code => :invalid_value, :prepend_msg => "There is no location which corresponds to this ID: ")])
  end

  it("create with invalid user department") do
    asset_name = Faker::Lorem.words(number: 1).join
    department_id = create_department.id
    user_id = User.first.id
    login_as(User.first)
    @request.headers['Authorization'] = "Token #{auth_header}"
    @request.headers['run-as-user'] = User.first.email
    post(:create, construct_params(:name => asset_name, :department_id => department_id, :user_id => user_id))
    match_json([bad_request_error_pattern("base", "Department and Used By combination is not valid.")])
  end

  it("create with same values for unique field") do
    begin
      (asset_name = Faker::Lorem.words(number: 1).join
      asset_type_id = Cmdb::CiType.services.id
      asset = create_config_item(:name => asset_name, :ci_type_id => asset_type_id)
      mandatory_unique_field = set_field_as_mandatory(:name => "name", :is_unique => true)
      post(:create, construct_params(:name => asset_name))
      assert_response(400)
      match_json([bad_request_error_pattern("base", "Display Name must be unique")])
      asset.destroy)
    ensure
      mandatory_unique_field.destroy
    end
  end

  it("create with disabled child asset type") do
    begin
      (asset_name = Faker::Lorem.words(number: 1).join
      asset_type = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:business_service])
      asset_type.update(:disabled => true)
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type.id))
      assert_response(400)
      match_json([bad_request_error_pattern("asset_type_id", asset_type.id, :code => :invalid_value, :prepend_msg => "There is no valid asset type which corresponds to this ID: ")]))
    ensure
      (asset_type.update(:disabled => false)
      Cmdb::CiType.clear_from_cache)
    end
  end

  it("create with non integer asset id") do
    asset_name = Faker::Lorem.words(number: 1).join
    asset_type_id = Cmdb::CiType.services.id
    post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id.to_s))
    assert_response(400)
    match_json([bad_request_error_pattern('asset_type_id', nil, code: :datatype_mismatch, append_msg: 'The value provided is of type String.It should be of type Positive Integer')])
  end

  it("create with attachments") do
    asset_name = "#{Faker::Lorem.words(number: 1).join}"
    allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
    @request.env["CONTENT_TYPE"] = "multipart/form-data"
    att1 = generate_attachment
    post(:create, construct_params(name: asset_name, attachments: ([att1.id])))
    assert_response(201)
    asset = Cmdb::ConfigItem.find_by(:name => asset_name)
    expect(asset).to_not(be_nil)
    expect(Cmdb::CiType.services.id).to(eq(asset.ci_type_id))
    expect(1).to(eq(asset.attachments.count))
    asset.destroy
  end

  it("create with attachments with invalid data type") do
    asset_name = "#{Faker::Lorem.words(number: 1).join}"
    post(:create, construct_params(:name => asset_name, :attachments => "1"))
    assert_response(400)
    match_json([bad_request_error_pattern('attachments', 'invalid_attachments', code: :invalid_value)])
  end

  it("create without type fields using form data") do
    @request.env["CONTENT_TYPE"] = "multipart/form-data"
    asset_name = "#{Faker::Lorem.words(number: 1).join}"
    asset_type_id = Cmdb::CiType.services.id
    post(:create, construct_params(:name => asset_name))
    assert_response(201)
    asset = Cmdb::ConfigItem.find_by(:name => asset_name)
    expect(asset).to_not(be_nil)
    expect(asset_type_id).to(eq(asset.ci_type_id))
    actual_response = parse_response(response.body)
    expected_response = service_show_pattern(asset, true)
    expect(actual_response).to(eq(expected_response))
    asset.destroy
  end

  it("create with custom field using form data") do
    begin
      (@request.env["CONTENT_TYPE"] = "multipart/form-data"
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      custom_field = create_ci_type_field(:ci_type_id => asset_type_id)
      type_fields_hash = { custom_field.name => ("#{Faker::Lorem.words(number: 1).join}") }
      post(:create, construct_params(:name => asset_name, :type_fields => type_fields_hash))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = service_show_pattern(asset, true)
      expect(actual_response).to(eq(expected_response)))
    ensure
      custom_field.destroy
    end
  end

  it("create with nested fields using form data") do
    begin
      (@request.env["CONTENT_TYPE"] = "multipart/form-data"
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:support_service]).id
      custom_field = create_nested_custom_field(:ci_type_id => asset_type_id)
      type_fields_hash = nested_field_hash(custom_field)[:field_values]
      post(:create, construct_params(:name => asset_name, :asset_type_id => asset_type_id, :type_fields => type_fields_hash))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      actual_response = parse_response(response.body)
      expected_response = service_show_pattern(asset, true)
      expect(actual_response).to(eq(expected_response)))
    ensure
      custom_field.destroy
    end
  end

  it("create with valid attachment") do
    begin
      (stub_private_api
      att1 = generate_attachment
      post(:create, construct_params(:name => Faker::Lorem.words(number: 1).join, :attachments => ([att1.id])))
      assert_response(201)
      att1.reload
      actual_response = parse_response(response.body)
      asset = Cmdb::ConfigItem.find_by(:display_id => actual_response["service"]["display_id"])
      expect(asset).to_not(be_nil)
      expect(att1.attachable_id).to(eq(asset.id))
      expect("Cmdb::ConfigItem").to(eq(att1.attachable_type)))
    ensure
      (att1.destroy
      asset.destroy
      stub_public_api)
    end
  end

  it("create with cloud attachments") do
    begin
      (stub_private_api
      cloud_hash = { :name => "test1.jpg", :attachment_url => "https://drive.google.com/file/d/test1.jpg", :provider => "google_drive" }
      post(:create, construct_params(:name => ("#{Faker::Lorem.words(number: 1).join}"), :cloud_attachments => ([cloud_hash])))
      assert_response(201)
      actual_response = parse_response(response.body)
      expect(Cmdb::ConfigItem.find_by(:display_id => actual_response["service"]["display_id"])).to_not(be_nil)
      expect(cloud_hash[:name]).to(eq(actual_response["service"]["cloud_files"][0]["name"])))
    ensure
      stub_public_api
    end
  end

  it("create for potential services skipping mandatory fields except name and ci type id") do
    begin
      (asset_type_id = @account.ci_types.services.id
      custom_field = create_nested_custom_field(:ci_type_id => asset_type_id, :required => true)
      default_mandatory_field = set_field_as_mandatory(:name => "group")
      service_name = Faker::Lorem.word
      post(:create, construct_params(:name => service_name, :ci_type_id => asset_type_id, :from_potential_services => true))
      assert_response(201)
      service = Cmdb::ConfigItem.find_by(:name => service_name)
      expect(service).to_not(be_nil))
    ensure
      (custom_field.destroy
      default_mandatory_field.destroy
      service.destroy)
    end
  end

  it("create for potential services without ci type id") do
    begin
      (service_name = Faker::Lorem.word
      post(:create, construct_params(:name => service_name, :from_potential_services => true))
      assert_response(201)
      service = Cmdb::ConfigItem.find_by(:name => service_name)
      expect(@account.ci_types.services.id).to(eq(service.ci_type_id)))
    ensure
      service.destroy
    end
  end

  it("create for potential services without name") do
    post(:create, construct_params(:ci_type_id => @account.ci_types.services.id, :from_potential_services => true))
    assert_response(400)
    actual_response = parse_response(response.body)
    expect("missing_field").to(eq(actual_response["errors"]&.first["code"]))
  end

  it("create for potential services with name having xss attack") do
    post(:create, construct_params(:name => "<button><svg/onload=v=prompt;v(/xss_haha/.source);v(0)></button>", :ci_type_id => @account.ci_types.services.id, :from_potential_services => true))
    assert_response(400)
    actual_response = parse_response(response.body)
    expect("invalid_value").to(eq(actual_response["errors"]&.first["code"]))
  end

  it("create for potential services without skipping any mandatory default field") do
    begin
      (asset_type_id = @account.ci_types.services.id
      mandatory_field = set_field_as_mandatory(:name => "group")
      asset_name = Faker::Lorem.word
      post(:create, construct_params(:name => asset_name, :ci_type_id => asset_type_id))
      assert_response(400)
      actual_response = parse_response(response.body)
      expect("missing_field").to(eq(actual_response["errors"]&.first["code"])))
    ensure
      mandatory_field.destroy
    end
  end

  it("create for potential services without skipping any mandatory custom field") do
    begin
      (asset_type_id = @account.ci_types.services.id
      custom_field = create_nested_custom_field(:ci_type_id => asset_type_id, :required => true)
      asset_name = Faker::Lorem.word
      post(:create, construct_params(:name => asset_name, :ci_type_id => asset_type_id))
      assert_response(400)
      actual_response = parse_response(response.body)
      expect("missing_field").to(eq(actual_response["errors"]&.first["code"])))
    ensure
      custom_field.destroy
    end
  end

  it("create for potential service with same values for unique field") do
    begin
      (service_name = Faker::Lorem.word
      asset_type_id = @account.ci_types.services.id
      service = create_config_item(:name => service_name, :ci_type_id => asset_type_id)
      mandatory_unique_field = set_field_as_mandatory(:name => "name", :is_unique => true)
      post(:create, construct_params(:name => service_name, :ci_type_id => asset_type_id, :from_potential_services => true))
      assert_response(400)
      actual_response = parse_response(response.body)
      expect("Display Name must be unique").to(eq(actual_response["errors"]&.first["message"])))
    ensure
      (mandatory_unique_field.destroy
      service.destroy)
    end
  end

  it("create without workspace id in multi workspace mode") do
    begin
      asset_name = Faker::Lorem.word
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: Faker::Lorem.word, privilege_list: %w[manage_ci delete_ci])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      test_agent = add_test_esm_agent(@account, ws_info)
      log_in(test_agent)
      allow_any_instance_of(described_class).to receive(:api_current_user).and_return(test_agent)
      post(:create, construct_params(:name => asset_name))
      assert_response(201)
    ensure
    end
  end

  it("create in single workspace mode should create in primary workspace") do
    begin
      asset_name = Faker::Lorem.word
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: Faker::Lorem.word, privilege_list: %w[manage_ci delete_ci])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      test_agent = add_test_esm_agent(@account, ws_info)
      log_in(test_agent)
      allow_any_instance_of(described_class).to receive(:api_current_user).and_return(test_agent)
      allow(Workspace).to(receive(:single_workspace_mode).and_return(true))
      post(:create, construct_params(:name => asset_name))
      assert_response(:created)
      asset = Cmdb::ConfigItem.find_by(:name => asset_name)
      expect(asset).to_not(be_nil)
      expect(Workspace.primary_workspace.display_id).to(eq(asset.workspace_id))
    ensure
    end
  end

  it("create in archived workspace id") do
    begin
      asset_name = Faker::Lorem.word
      deleted_workspace = create_workspace(:state => Workspace::WORKSPACE_STATE[:archived], :primary => false)
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: Faker::Lorem.word, privilege_list: %w[manage_ci delete_ci])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] },
          { workspace_id: deleted_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      post(:create, construct_params(:name => asset_name, :workspace_id => deleted_workspace.display_id))
      assert_response(:forbidden)
    ensure
    end
  end

  it("create with workspace id") do
    begin
      asset_name = Faker::Lorem.word
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: Faker::Lorem.word, privilege_list: %w[manage_ci delete_ci])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
      post(:create, construct_params(name: asset_name, workspace_id: primary_workspace.display_id))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(name: asset_name)
      expect(asset).to_not(be_nil)
      expect(primary_workspace.display_id).to(eq(asset.workspace_id))
      match_json(service_show_pattern(asset, true))
    ensure
    end
  end

  it("create in invalid workspace") do
    begin
      asset_name = Faker::Lorem.word
      _test_workspace = create_workspace(:primary => false)
      _primary_workspace_group = create_group(@account, :workspace_id => Workspace.primary_workspace.display_id)
      post(:create, construct_params(:name => asset_name, :workspace_id => 999999))
      assert_response(403)
    ensure
    end
  end

  it("create with invalid workspace group") do
    begin
      asset_name = Faker::Lorem.word
      test_workspace = create_workspace(primary: false)
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: Faker::Lorem.word, privilege_list: %w[manage_ci delete_ci])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] },
          { workspace_id: test_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
      primary_workspace_group = create_group(@account, workspace_id: Workspace.primary_workspace.display_id)
      post(:create, construct_params(name: asset_name, workspace_id: test_workspace.display_id, group_id: primary_workspace_group.id))
      assert_response(:bad_request)
      match_json([bad_request_error_pattern('group_id', :group_workspace_mismatch, group: primary_workspace_group.id, workspace: test_workspace.display_id, code: :invalid_value)])
    ensure
    end
  end

  it("create with invalid workspace agent") do
    begin
      asset_name = Faker::Lorem.word
      test_workspace = create_workspace(primary: false)
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: Faker::Lorem.word, privilege_list: %w[manage_ci delete_ci])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] },
          { workspace_id: test_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
      post(:create, construct_params(name: asset_name, workspace_id: test_workspace.display_id, agent_id: agent.id))
      assert_response(201)
    ensure
    end
  end

  it("create with valid workspace agent") do
    begin
      asset_name = Faker::Lorem.word
      test_workspace = create_workspace(primary: false)
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: Faker::Lorem.word, privilege_list: %w[manage_ci delete_ci])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] },
          { workspace_id: test_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      test_agent = add_test_esm_agent(@account, ws_info)
      log_in(test_agent)
      allow_any_instance_of(described_class).to receive(:api_current_user).and_return(test_agent)
      post(:create, construct_params(name: asset_name, workspace_id: test_workspace.display_id, agent_id: test_agent.id))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(name: asset_name)
      expect(asset).to_not(be_nil)
      expect(test_workspace.display_id).to(eq(asset.workspace_id))
      expect(test_agent.id).to(eq(asset.agent_id))
    ensure
    end
  end
end
