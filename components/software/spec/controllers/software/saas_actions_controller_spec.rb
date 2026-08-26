require_relative '../../spec_helper'
module Software
  RSpec.describe SaasActionsController, type: :controller, v2_controller: true do
    routes { Software::Engine.routes }
    include(ResponseFormatHelper)
    include(Software::ApplicationsTestHelper)
    include(Software::ApplicationUsersTestHelper)
    include(Software::SaasActionsTestHelper)
    include(ControllerTestHelper)
    include(JsonPattern)
    include(Itil::OthersRedis)
    include(Catalog::RequestedItemCommonMethods)
    before do
      setup
      common_setup
    end
    def common_setup
      Cmdb::ApplicationUser.destroy_all
      stub_public_api
      unless @account.features_included?(:saas_app_management) then
        @account.features.saas_app_management.create
      end
    end
    it("create service item without saas feature") do
      stub_private_api
      @account.features.saas_app_management.destroy
      post(:create_service_item, construct_params({}))
      assert_response(403)
    end
    it('with multilevel catalog category feature create service item') do
      @account.features.saas_app_management.create
      @account.enable_itsm_category_hierarchy!
      stub_private_api
      create_application
      post(:create_service_item)
      assert_response(204)
      saas_category = @account.catalog_categories.reload.last
      saas_item = saas_category.catalog_items.last
      expect(Software::SaasActionConstants::SAAS_ACTION_CATEGORY[:name]).to(eq(saas_category.name))
      expect(Software::SaasActionConstants::SAAS_ACTION_SERVICE_ITEM[:name]).to(eq(saas_item.name))
      expect(saas_category.id).to(eq(saas_item.category_id))
      expect(Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level]).to(eq(saas_item.group_visibility))
      saas_item.destroy
      saas_category.destroy
      @account.clear_itsm_category_hierarchy!
    end
    it('view service item after multilevel catalog category enabled') do
      @account.features.saas_app_management.create
      stub_private_api
      create_application
      post(:create_service_item)
      assert_response(204)
      @account.enable_itsm_category_hierarchy!
      saas_category = @account.catalog_categories.reload.last
      saas_item = saas_category.catalog_items.reload.last
      expect(Software::SaasActionConstants::SAAS_ACTION_CATEGORY[:name]).to(eq(saas_category.name))
      expect(Software::SaasActionConstants::SAAS_ACTION_SERVICE_ITEM[:name]).to(eq(saas_item.name))
      expect(saas_category.id).to(eq(saas_item.category_id))
      expect(Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level]).to(eq(saas_item.group_visibility))
      saas_item.destroy
      saas_category.destroy
      @account.clear_itsm_category_hierarchy!
    end
    it("fields with no service item") do
      stub_private_api
      User.first.make_current
      get(:fields, controller_params({}))
      assert_response(404)
    end
    it("fields with service item") do
      begin
        (stub_private_api
        User.first.make_current
        saas_item = create_saas_service_item
        get(:fields, controller_params({}))
        assert_response(200)
        parsed_response = JSON.parse(response.body)
        expect("saas_action_fields").to(eq(parsed_response.keys.first)))
      ensure
        (User.reset_current
        saas_item.destroy)
      end
    end
    it("fields with default fields") do
      begin
        (stub_private_api
        User.first.make_current
        saas_item = create_saas_service_item
        get(:fields, controller_params({}))
        assert_response(200)
        parsed_response = JSON.parse(response.body)
        expect("Reason").to(eq(parsed_response.values.flatten.last["label"])))
      ensure
        (User.reset_current
        saas_item.destroy)
      end
    end
    it("fields without manage ci access") do
      begin
        (stub_private_api
        test_agent = add_test_agent(@account, :role => Role.find_by(:name => "Contract Manager").id)
        login_as(test_agent)
        saas_item = create_saas_service_item
        get(:fields, controller_params({}))
        assert_response(403)
        parsed_response = JSON.parse(response.body)
        expect("access_denied").to(eq(parsed_response["code"])))
      ensure
        (test_agent.destroy
        saas_item.destroy)
      end
    end
    it("fields with custom field in service item") do
      begin
        (stub_private_api
        User.first.make_current
        saas_item = create_saas_service_item((custom_field = true))
        get(:fields, controller_params({}))
        assert_response(200)
        parsed_response = JSON.parse(response.body)
        expect("Custom Field").to(eq(parsed_response.values.flatten.last["label"])))
      ensure
        (User.reset_current
        saas_item.destroy)
      end
    end
    it("status to give progress response") do
      stub_private_api
      User.first.make_current
      app = create_application
      app_user = create_app_user(:application => app)
      saas_item = create_saas_service_item
      aktion = saas_item.fields.second.choices.map(&:id).sample
      @redis_key = Redis::RedisKeys.multi_key(:saas_action_sr, "#{@account.id}_#{app.id}", Digest::MD5.hexdigest(((User.current.id.to_s + aktion) + app_user[:user_id].to_s)))
      set_others_hash_keys(@redis_key, :status => "in_progress")
      get(:status, controller_params(:application_id => app.id, :user_ids => app_user[:user_id], :aktion => aktion))
      assert_response(200)
      parsed_response = JSON.parse(response.body)
      expect("in_progress").to(eq(parsed_response["status"]))
      saas_item.destroy
      @account.catalog_categories.find_by(Software::SaasActionConstants::SAAS_ACTION_CATEGORY).destroy
      remove_others_redis_key(@redis_key)
    end
    it("status to give success response") do
      stub_private_api
      User.first.make_current
      app = create_application
      app_user = create_app_user(:application => app)
      saas_item = create_saas_service_item
      aktion = saas_item.fields.second.choices.map(&:id).sample
      @redis_key = Redis::RedisKeys.multi_key(:saas_action_sr, "#{@account.id}_#{app.id}", Digest::MD5.hexdigest(((User.current.id.to_s + aktion) + app_user[:user_id].to_s)))
      Sidekiq::Testing.inline! do
        set_others_hash_keys(@redis_key, :status => "in_progress")
        SidekiqWorker.enqueue(Software::SaasActionWorker, { :user_ids => ([app_user[:user_id]]) }.merge(:requested_item_values => ({ "#{saas_item.display_id}" => ({}) }), :redis_key => (@redis_key), :id => saas_item.id))
      end
      get(:status, controller_params(:application_id => app.id, :user_ids => app_user[:user_id], :aktion => aktion))
      assert_response(200)
      parsed_response = JSON.parse(response.body)
      expected_subject = "Request for #{app_user.user_name} : #{saas_item.name}"
      expect(1).to(eq(parsed_response["success"]["service_requests"].count))
      expect(expected_subject).to(eq(parsed_response["success"]["service_requests"].first["subject"]))
      expect({}).to(eq(get_others_redis_hash(@redis_key)))
      saas_item.destroy
      @account.catalog_categories.find_by(Software::SaasActionConstants::SAAS_ACTION_CATEGORY).destroy
    end
    it("status to give failed user ids") do
      stub_private_api
      User.first.make_current
      app = create_application
      app_user = create_app_user(:application => app)
      saas_item = create_saas_service_item
      aktion = saas_item.fields.second.choices.map(&:id).sample
      @redis_key = Redis::RedisKeys.multi_key(:saas_action_sr, "#{@account.id}_#{app.id}", Digest::MD5.hexdigest(((User.current.id.to_s + aktion) + app_user[:user_id].to_s)))
      Sidekiq::Testing.inline! do
        set_others_hash_keys(@redis_key, :status => "in_progress")
        SidekiqWorker.enqueue(Software::SaasActionWorker, { :user_ids => ([app_user[:user_id]]) }.merge(:requested_item_values => ({}), :redis_key => (@redis_key), :id => nil))
      end
      get(:status, controller_params(:application_id => app.id, :user_ids => app_user[:user_id], :aktion => aktion))
      assert_response(200)
      parsed_response = JSON.parse(response.body)
      expect(1).to(eq(parsed_response["failure"].count))
      expect(app_user[:user_id]).to(eq(parsed_response["failure"].first))
      expect({}).to(eq(get_others_redis_hash(@redis_key)))
    end
    it("status empty response when redis not set") do
      stub_private_api
      app = create_application
      app_user = create_app_user(:application => app)
      aktion = "Deprovision User"
      get(:status, controller_params(:application_id => app.id, :user_ids => app_user[:user_id], :aktion => aktion))
      assert_response(200)
      expect({}).to(eq(JSON.parse(response.body)))
    end
    it("trigger action with invalid params") do
      stub_private_api
      User.first.make_current
      app = create_application
      post(:trigger_action, construct_params(:application_id => app.id, :invalid_params => "invalid"))
      assert_response(400)
    end
    it("trigger action without requested item values") do
      stub_private_api
      User.first.make_current
      app = create_application
      app_user = create_app_user(:application => app)
      post(:trigger_action, construct_params(:application_id => app.id, :user_ids => ("#{app_user.user_id}")))
      assert_response(400)
    end
    it("trigger action with invalid application") do
      stub_private_api
      User.first.make_current
      app = create_application
      saas_item = create_saas_service_item
      aktion = saas_item.fields.second.choices.map(&:id).sample
      app_user = create_app_user(:application => app)
      post(:trigger_action, construct_params(:application_id => -1, :user_ids => ("#{app_user.user_id}"), :aktion => aktion, :requested_item_value_attributes => saas_action_request_params(saas_item, app.name, aktion)))
      assert_response(404)
    end
    it("trigger action with complete check") do
      stub_private_api
      User.first.make_current
      app = create_application
      app_user = create_app_user(:application => app)
      saas_item = create_saas_service_item
      aktion = saas_item.fields.second.choices.map(&:id).sample
      @redis_key = Redis::RedisKeys.multi_key(:saas_action_sr, "#{@account.id}_#{app.id}", Digest::MD5.hexdigest(((User.current.id.to_s + aktion) + app_user[:user_id].to_s)))
      Sidekiq::Testing.inline! do
        post(:trigger_action, construct_params(:application_id => app.id, :user_ids => ("#{app_user.user_id}"), :aktion => aktion, :requested_item_value_attributes => saas_action_request_params(saas_item, app.name, aktion)))
      end
      assert_response(204)
      service_request_subject = construct_ticket_subject(User.current, User.find(app_user.user_id), saas_item, :requested_item_value_attributes => saas_action_request_params(saas_item, app.name, aktion))
      expect(service_request_subject).to(eq(Account.current.service_requests.where(:subject => service_request_subject).first.subject))
    end
    it("trigger action with invalid custom field") do
      stub_private_api
      User.first.make_current
      app = create_application
      app_user = create_app_user(:application => app)
      saas_item = create_saas_service_item
      aktion = saas_item.fields.second.choices.map(&:id).sample
      fields = saas_action_request_params(saas_item, app.name, aktion)
      fields[:custom_field]["invalid_field_#{@account.id}"] = "invalid_field"
      post(:trigger_action, construct_params(:application_id => app.id, :user_ids => ("#{app_user.user_id}"), :aktion => aktion, :requested_item_value_attributes => fields))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [bad_request_error_pattern("invalid_field_#{@account.id}", :'Unexpected/invalid field in request', code: :invalid_field)])
    end
    it("trigger action with invalid custom field value") do
      stub_private_api
      User.first.make_current
      app = create_application
      app_user = create_app_user(:application => app)
      aktion = "Invalid field Value"
      saas_item = create_saas_service_item
      post(:trigger_action, construct_params(:application_id => app.id, :user_ids => ("#{app_user.user_id}"), :aktion => aktion, :requested_item_value_attributes => saas_action_request_params(saas_item, app.name, aktion)))
      assert_response(400)
      match_json([bad_request_error_pattern("app_actions", :"It should be one of these values: '#{Software::SaasActionConstants::SAAS_ACTION_ITEM_FIELDS[1][:choices].join(",")}'", :code => :invalid_value)])
    end
    after do
      if @account.features_included?(:saas_app_management) then
        @account.features.saas_app_management.destroy
      end
      Cmdb::Application.destroy_all
      Cmdb::ApplicationSource.destroy_all
      Cmdb::ApplicationUser.destroy_all
    end
  end
end
