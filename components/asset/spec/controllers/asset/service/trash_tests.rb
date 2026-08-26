require_relative("../../../spec_helper")

shared_examples 'trash_tests' do
  it("destroy for valid service") do
    service = create_config_item(:ci_type_id => @account.ci_types.services.id)
    delete(:destroy, controller_params(:id => service.display_id))
    assert_response(204)
    service.reload
    expect(service.deleted).to(eq(true))
  end

  it("destroy for invalid service") do
    delete(:destroy, controller_params(:id => -1))
    assert_response(404)
  end

  it("destroy for services with empty mandatory fields") do
    begin
      (service = create_config_item(:ci_type_id => @account.ci_types.services.id)
      mandatory_field = set_field_as_mandatory(:name => "location")
      delete(:destroy, controller_params(:id => service.display_id))
      assert_response(204)
      service.reload
      expect(service.deleted).to(eq(true)))
    ensure
      mandatory_field.destroy
    end
  end

  it("destroy without privilege") do
    begin
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: Faker::Lorem.word, privilege_list: %w[view_problems view_tickets view_releases])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      allow_any_instance_of(described_class).to(receive(:api_current_user).and_return(agent))
      (service = create_config_item(:ci_type_id => @account.ci_types.services.id)
      delete(:destroy, controller_params(:id => service.display_id))
      assert_response(403))
    end
  end

  it("destroy should enqueue delink worker") do
    Sidekiq::Testing.fake! do
      allow(Ams).to receive(:enabled_in_current_account?).and_return(true)
      existing_jobs = Ams::DelinkIntegrations.jobs.size
      asset = create_config_item(:ci_type_id => Cmdb::CiType.services.id)
      delete(:destroy, controller_params(:id => asset.display_id))
      expect(Ams::DelinkIntegrations.jobs.count).to(eq((existing_jobs + 1)))
    end
  end

  it("destroy with no prvlg should not enqueue delink wrkr") do
    begin
      Sidekiq::Testing.fake! do
        existing_jobs = Ams::DelinkIntegrations.jobs.size
        view_ci_role = create_role(:name => "test view ci role", :privilege_list => (["manage_tickets", "0", "view_ci", "", "edit_note_own", "0", "0", "0"]))
        view_ci_agent = add_test_agent(@account, :active => true, :user_roles_attributes => ([{ :role_id => view_ci_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["assigned_items"], :group_id => nil }]))
        asset = create_config_item(:ci_type_id => Cmdb::CiType.services.id)
        login_as(view_ci_agent)
        @request.headers['Authorization'] = "Token #{auth_header}"
        @request.headers['run-as-user'] = view_ci_agent.email
        delete(:destroy, controller_params(:id => asset.display_id))
        assert_response(403)
        match_json(request_error_pattern(:access_denied))
        expect(Ams::DelinkIntegrations.jobs.count).to(eq(existing_jobs))
      end
    end
  end

  it("destroy should not not enqueue delink worker with esm and ams disabled") do
    Sidekiq::Testing.fake! do
      asset = create_config_item(:ci_type_id => Cmdb::CiType.services.id)
      existing_jobs = Ams::DelinkIntegrations.jobs.size
      delete(:destroy, controller_params(:id => asset.display_id))
      expect(Ams::DelinkIntegrations.jobs.count).to(eq(existing_jobs))
    end
  end

  it("destroy should enqueue delink worker with esm and ams enabled") do
    begin
      (enable_esm
      enable_ams
      Sidekiq::Testing.fake! do
        asset = create_config_item(:ci_type_id => Cmdb::CiType.services.id, :workspace_id => (Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
        existing_jobs = Ams::DelinkIntegrations.jobs.size
        delete(:destroy, controller_params(:id => asset.display_id))
        expect(Ams::DelinkIntegrations.jobs.count).to(eq((existing_jobs + 1)))
      end)
    ensure
      (@account.features.alert_management&.destroy
      )
    end
  end

  it("restore for deleted service") do
    service = create_config_item(:ci_type_id => @account.ci_types.services.id, :deleted => true)
    put(:restore, controller_params(:id => service.display_id))
    assert_response(204)
    service.reload
    expect(service.deleted).to(eq(false))
  end

  it("restore for disabled service") do
    service = create_config_item(:ci_type_id => @account.ci_types.services.id, :disabled => true)
    put(:restore, controller_params(:id => service.display_id))
    assert_response(204)
    service.reload
    expect(service.disabled).to(eq(false))
  end

  it("restore for invalid service") do
    put(:restore, controller_params(:id => -1))
    assert_response(404)
  end

  it("restore for services with empty mandatory fields") do
    begin
      (service = create_config_item(:ci_type_id => @account.ci_types.services.id, :deleted => true)
      mandatory_field = set_field_as_mandatory(:name => "location")
      put(:restore, controller_params(:id => service.display_id))
      assert_response(204)
      service.reload
      expect(service.deleted).to(eq(false)))
    ensure
      mandatory_field.destroy
    end
  end

  it('restore without privilege') do
    begin
      user = create_dummy_customer
      user.make_current
      log_in(user)
      allow_any_instance_of(described_class).to receive(:api_current_user).and_return(user)
      service = create_config_item(ci_type_id: @account.ci_types.services.id)
      put(:restore, controller_params(id: service.display_id))
      assert_response(403)
    end
  end

  it("destroy forever for deleted service") do
    service = create_config_item(:ci_type_id => @account.ci_types.services.id, :deleted => true)
    delete(:delete_forever, controller_params(:id => service.display_id))
    assert_response(204)
    service.reload
    expect(service.trashed).to(eq(true))
  end

  it("destroy forever for active service") do
    service = create_config_item(:ci_type_id => @account.ci_types.services.id)
    delete(:delete_forever, controller_params(:id => service.display_id))
    assert_response(204)
    service.reload
    expect(service.trashed).to(eq(true))
  end

  it("destroy forever for active service with asset candidates") do
    service = create_config_item(:ci_type_id => @account.ci_types.services.id)
    _asset_candidate = FactoryBot.create(:asset_candidates, asset_id: service.id)
    delete(:delete_forever, controller_params(:id => service.display_id))
    assert_response(204)
    service.reload
    expect(service.trashed).to(eq(true))
    service.destroy
    expect(Cmdb::AssetCandidate.find_by(:asset_id => service.id)).to(be_nil)
  end

  it("destroy forever for invalid service") do
    delete(:delete_forever, controller_params(:id => -1))
    assert_response(404)
  end

  it("destroy forever without privilege") do
    begin
      user = create_dummy_customer
      user.make_current
      log_in(user)
      allow_any_instance_of(described_class).to receive(:api_current_user).and_return(user)
      service = create_config_item(ci_type_id: @account.ci_types.services.id, deleted: true, workspace_id: Workspace.primary_workspace.display_id)
      delete(:delete_forever, controller_params(:id => service.display_id))
      assert_response(403)
    ensure
      service.destroy
    end
  end

  it("destroy forever for services with empty mandatory fields") do
    begin
      (service = create_config_item(:ci_type_id => @account.ci_types.services.id, :deleted => true)
      mandatory_field = set_field_as_mandatory(:name => "location")
      delete(:delete_forever, controller_params(:id => service.display_id))
      assert_response(204)
      service.reload
      expect(service.trashed).to(eq(true)))
    ensure
      mandatory_field.destroy
    end
  end

  it("bulk restore") do
    service = create_config_item(:ci_type_id => @account.ci_types.services.id, :deleted => true)
    put(:bulk_restore, controller_params(:ids => service.display_id.to_s))
    assert_response(204)
    service.reload
    expect(service.deleted).to(eq(false))
  end

  it("bulk restore without ids") do
    put(:bulk_restore, controller_params)
    assert_response(400)
    match_json([bad_request_error_pattern("ids", "This field cannot be empty", :code => "missing_field")])
  end

  it("bulk restore with more than 30 ids") do
    ids = (1..50).to_a.join(",")
    put(:bulk_restore, controller_params(:ids => ids))
    assert_response(400)
    match_json([bad_request_error_pattern("ids", "Bulk Actions cannot be applied on more than 30 items")])
  end

  it("bulk restore with invalid param") do
    put(:bulk_restore, controller_params(:ids => "1", :invalid_param => "test"))
    assert_response(400)
    match_json([bad_request_error_pattern("invalid_param", :invalid_field)])
  end

  it("bulk restore with cname param") do
    service = create_config_item(:ci_type_id => @account.ci_types.services.id, :deleted => true)
    put(:bulk_restore, construct_params(:ids => service.display_id.to_s, :service => ({})))
    assert_response(204)
    service.reload
    expect(service.deleted).to(eq(false))
  end

  it("bulk restore with nested cname param") do
    put(:bulk_restore, controller_params(ids: '1', name: 'test'))
    assert_response(400)
    match_json([bad_request_error_pattern("name", :invalid_field)])
  end

  it("bulk restore with partial success") do
    service = create_config_item(:ci_type_id => @account.ci_types.services.id, :deleted => true)
    ids = [service.display_id, -1]
    put(:bulk_restore, controller_params(:ids => ids.join(",")))
    assert_response(207)
    actual_response = parse_response(response.body)
    expected_response = multi_status_response_pattern(ids.size, "access_denied" => ([-1]))
    expect(actual_response).to(eq(expected_response))
  end

  it("bulk delete forever") do
    service = create_config_item(:ci_type_id => @account.ci_types.services.id, :deleted => true)
    delete(:bulk_delete_forever, controller_params(:ids => service.display_id))
    assert_response(204)
    service.reload
    expect(service.trashed).to(eq(true))
  end

  it("bulk delete forever without ids") do
    delete(:bulk_delete_forever, controller_params)
    assert_response(400)
    match_json([bad_request_error_pattern("ids", "This field cannot be empty", :code => "missing_field")])
  end

  it("bulk delete forever with more than 30 ids") do
    ids = (1..50).to_a.join(",")
    delete(:bulk_delete_forever, controller_params(:ids => ids))
    assert_response(400)
    match_json([bad_request_error_pattern("ids", "Bulk Actions cannot be applied on more than 30 items")])
  end

  it("bulk delete forever with invalid param") do
    delete(:bulk_delete_forever, controller_params(:ids => ([1]), :invalid_param => "test"))
    assert_response(400)
    match_json([bad_request_error_pattern("invalid_param", :invalid_field)])
  end

  it("bulk delete forever should not delete active services") do
    service = create_config_item(:ci_type_id => @account.ci_types.services.id)
    delete(:bulk_delete_forever, controller_params(:ids => service.display_id))
    assert_response(207)
    actual_response = parse_response(response.body)
    expected_response = multi_status_response_pattern(1, "access_denied" => ([service.display_id]))
    expect(actual_response).to(eq(expected_response))
  end

  it("bulk delete forever with partial success") do
    service = create_config_item(:ci_type_id => @account.ci_types.services.id, :deleted => true)
    ids = [service.display_id, -1]
    delete(:bulk_delete_forever, controller_params(:ids => ids.join(",")))
    assert_response(207)
    actual_response = parse_response(response.body)
    expected_response = multi_status_response_pattern(ids.size, "access_denied" => ([-1]))
    expect(actual_response).to(eq(expected_response))
  end

  it("bulk delete forever without access") do
    new_group = create_group(@account)
    asset_type_id = Cmdb::CiType.services.id
    invalid_service = create_config_item(:ci_type_id => asset_type_id, :group_id => create_group(@account).id, :deleted => true)
    user = add_test_agent(@account, :group_id => new_group.id, :user_roles_attributes => ([{ :role_id => create_role(:privilege_list => ([:view_ci, :manage_ci, :delete_ci])).id, :scope => User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]))
    ids = [invalid_service.display_id]
    login_as(user)
    @request.headers['Authorization'] = "Token #{auth_header}"
    @request.headers['run-as-user'] = user.email
    delete(:bulk_delete_forever, controller_params(:ids => ids.join(",")))
    assert_response(207)
    actual_response = parse_response(response.body)
    expected_response = multi_status_response_pattern(1, "access_denied" => ids)
    expect(actual_response).to(eq(expected_response))
  end

  it("bulk delete forever for services with empty mandatory fields") do
    service = create_config_item(ci_type_id: @account.ci_types.services.id, deleted: true)
    service2 = create_config_item(ci_type_id: @account.ci_types.services.id, deleted: true)
    set_field_as_mandatory(name: 'location')
    bulk_delete_ids = [service.display_id, service2.display_id]
    delete(:bulk_delete_forever, controller_params(ids: bulk_delete_ids.join(',')))
    assert_response(204)
    service.reload
    expect(service.trashed).to(eq(true))
  end

  it("destroy for service in workspace without privilege") do
    begin
      (
      workspace = create_workspace(:state => Workspace::WORKSPACE_STATE[:active], :primary => false)
      service = create_config_item(:ci_type_id => Cmdb::CiType.services.id, :workspace_id => workspace.display_id)
      test_agent = add_test_esm_agent(@account)
      login_as(test_agent)
      delete(:destroy, controller_params(:id => service.display_id))
      assert_response(403))
    ensure
    end
  end

  it("destroy for service in archived workspace") do
    begin
      (
      workspace = create_workspace(:state => Workspace::WORKSPACE_STATE[:archived], :primary => false)
      service = create_config_item(:ci_type_id => Cmdb::CiType.services.id, :workspace_id => workspace.display_id)
      delete(:destroy, controller_params(:id => service.display_id))
      assert_response(403))
    ensure
    end
  end

  # ESM Tests - End
  def enable_ams
    @account.features.alert_management.create
    save_alert_config
  end

  def enable_esm
    add_users_to_primary_workspace
    allow_any_instance_of(Workspace).to receive(:current).and_return(Workspace.primary_workspace)
  end
end
