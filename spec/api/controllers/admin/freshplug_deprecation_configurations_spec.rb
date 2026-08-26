# frozen_string_literal: true
require 'spec_helper'

module Admin
  RSpec.describe FreshplugDeprecationConfigurationsController, type: :controller, v2_controller: true do
    include JsonPattern
    include ControllerTestHelper
    include ::RolesHelper
    before do
      setup
    end

    def create_deprecation_of_freshplugs_data(account = Account.current)
      time = Time.now.utc
      acceptance_details = { deprecate_flag: true, warning_enable_time: time, deprecation_time: (time + 25.days) }
      FreshplugDeprecation.set(account.id, acceptance_details)
    end
    def create_deprecation_of_custom_ssl_data(account = Account.current)
      time = Time.now.utc
      acceptance_details = { deprecate_flag: true, warning_enable_time: time, deprecation_time: (time + 25.days) }
      HttpSslDeprecation.set(account.id, acceptance_details)
    end
    def create_deprecation_of_custom_ssl_data_bucket1(account = Account.current, ifbucket1 = true)
      time = Time.now.utc
      details = { deprecate_flag: true, warning_enable_time: time, deprecation_time: (time + 25.days), agent_accepted: true, id: @agent.id, email: @agent.email, name: @agent.name, agent_agreement_time: (time + 2.days), support_help_needed: false, ssl_bucket1: ifbucket1 }
      HttpSslDeprecation.set(account.id, details)
    end
    def create_deprecation_of_custom_ssl_data_agent_agreed(account = Account.current)
      time = Time.now.utc
      details = { deprecate_flag: true, warning_enable_time: time, deprecation_time: (time + 25.days), agent_accepted: true, id: @agent.id, email: @agent.email, name: @agent.name, agent_agreement_time: (time + 2.days), support_help_needed: true }
      HttpSslDeprecation.set(account.id, details)
    end
    it "create with support help needed true" do
      begin
        login_admin
        stub_private_api
        create_deprecation_of_freshplugs_data
        post(:create, construct_params(support_help_needed: true, custom_ssl: false))
        assert_response(202)
        agent_assertions(@agent, "true")
      ensure
        stub_public_api
        FreshplugDeprecation.remove(Account.current.id)
      end
    end
    it "create with support help needed true custom ssl true" do
      begin
        login_admin
        stub_private_api
        create_deprecation_of_custom_ssl_data
        post(:create, construct_params(support_help_needed: true, custom_ssl: true))
        assert_response(202)
        agent_assertions(@agent, "true", true)
      ensure
        stub_public_api
        HttpSslDeprecation.remove(Account.current.id)
      end
    end
    it "create api success with custom admin role" do
      begin
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets view_admin mangage_users assume_agent_identity])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] },
            { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] },
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        stub_private_api
        create_deprecation_of_custom_ssl_data_bucket1
        post(:create, construct_params(support_help_needed: true, custom_ssl: true))
        assert_response(202)
      ensure
        stub_public_api
        HttpSslDeprecation.remove(Account.current.id)
        key = Redis::RedisKeys.key(:http_ssl_migration_user_ids, Account.current.id)
        BaseRedis.srem(key, agent.id)
      end
    end
    it "create api access denied with custom role no admin access" do
      begin
        manage_user_role = create_role(name: Faker::Name.name, privilege_list: (["manage_ci"]))
        @manage_ci_agent = add_test_agent(@account, role: manage_user_role.id)
        login_as(@manage_ci_agent)
        stub_private_api
        create_deprecation_of_custom_ssl_data_bucket1
        post(:create, construct_params(support_help_needed: true, custom_ssl: true))
        assert_response(403)
      ensure
        stub_public_api
        HttpSslDeprecation.remove(Account.current.id)
        key = Redis::RedisKeys.key(:http_ssl_migration_user_ids, Account.current.id)
        BaseRedis.srem(key, @manage_ci_agent.id)
      end
    end
    it "create api access denied with custom role no admin access esm enabled" do
      begin

        manage_user_role = create_role(name: Faker::Name.name, privilege_list: (["manage_ci"]))
        @manage_ci_agent = add_test_agent(@account, role: manage_user_role.id)
        login_as(@manage_ci_agent)
        stub_private_api
        create_deprecation_of_custom_ssl_data_bucket1
        post(:create, construct_params(support_help_needed: true, custom_ssl: true))
        assert_response(403)
      ensure
        stub_public_api

        HttpSslDeprecation.remove(Account.current.id)
        key = Redis::RedisKeys.key(:http_ssl_migration_user_ids, Account.current.id)
        BaseRedis.srem(key, @manage_ci_agent.id)
      end
    end
    it "create with support help needed true custom ssl true msp account" do
      begin
        allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
        login_admin
        stub_private_api
        create_deprecation_of_custom_ssl_data
        post(:create, construct_params(support_help_needed: true, custom_ssl: true))
        assert_response(202)
        agent_assertions(@agent, "true", true)
      ensure
        stub_public_api
        HttpSslDeprecation.remove(Account.current.id)

      end
    end
    it "create with support help needed false custom ssl true msp account" do
      begin
        allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
        login_admin
        stub_private_api
        create_deprecation_of_custom_ssl_data
        post(:create, construct_params(support_help_needed: false, custom_ssl: true))
        assert_response(202)
        agent_assertions(@agent, "false", true)
      ensure
        stub_public_api
        HttpSslDeprecation.remove(Account.current.id)

      end
    end
    it "create with support help needed false" do
      begin
        login_admin
        stub_private_api
        create_deprecation_of_freshplugs_data
        post(:create, construct_params(support_help_needed: false, custom_ssl: false))
        assert_response(202)
        agent_assertions(@agent, "false")
      ensure
        stub_public_api
        FreshplugDeprecation.remove(Account.current.id)
      end
    end
    it "create with support help needed false custom ssl true" do
      begin
        login_admin
        stub_private_api
        create_deprecation_of_custom_ssl_data
        post(:create, construct_params(support_help_needed: false, custom_ssl: true))
        assert_response(202)
        agent_assertions(@agent, "false", true)
      ensure
        stub_public_api
        HttpSslDeprecation.remove(Account.current.id)
      end
    end
    it "create with invalid fields" do
      begin
        login_admin
        stub_private_api
        create_deprecation_of_freshplugs_data
        invalid_value = Faker::Lorem.characters(number: 10)
        post(:create, construct_params(support_help_needed: invalid_value, custom_ssl: false))
        assert_response(400)
        match_json([bad_request_error_pattern("support_help_needed", "is not included in the list").stringify_keys])
      ensure
        stub_public_api
        FreshplugDeprecation.remove(Account.current.id)
      end
    end
    it "create with any agent with support help needed true" do
      begin
        test_user = add_test_agent(@account, role: Role.find_by(name: 'IT Supervisor').id)
        login_as(test_user)
        stub_private_api
        create_deprecation_of_freshplugs_data
        post(:create, construct_params(support_help_needed: true, custom_ssl: false))
        assert_response(403)
      ensure
        stub_public_api
        test_user&.delete
        FreshplugDeprecation.remove(Account.current.id)
      end
    end
    it "create with any agent with support help needed false" do
      begin
        test_user = add_test_agent(@account, role: Role.find_by(name: 'IT Supervisor').id)
        login_as(test_user)
        stub_private_api
        create_deprecation_of_freshplugs_data
        post(:create, construct_params(support_help_needed: false, custom_ssl: false))
        assert_response(403)
      ensure
        stub_public_api
        test_user&.delete
        FreshplugDeprecation.remove(Account.current.id)
      end
    end
    it "create when deprecation of freshplugs data does not exist" do
      begin
        login_admin
        FreshplugDeprecation.remove(Account.current.id)
        HttpSslDeprecation.remove(Account.current.id)
        stub_private_api
        post(:create, construct_params(support_help_needed: true, custom_ssl: false))
        assert_response(403)
      ensure
        stub_public_api
      end
    end
    it "create with occasional agent" do
      begin
        create_deprecation_of_freshplugs_data
        test_user = add_test_agent(@account, occasional: true, role: Role.find_by(name: SpecConstants::ACCOUNT_ADMIN).id)
        login_as(test_user)
        stub_private_api
        post(:create, construct_params(support_help_needed: true, custom_ssl: false))
        assert_response(403)
      ensure
        stub_public_api
        test_user&.delete
        FreshplugDeprecation.remove(Account.current.id)
      end
    end
    it "create with support help needed false custom ssl true bucket1" do
      begin
        login_admin
        stub_private_api
        create_deprecation_of_custom_ssl_data_bucket1
        post(:create, construct_params(support_help_needed: false, custom_ssl: true))
        assert_response(202)
        agent_added_in_redis_key(@agent)
      ensure
        stub_public_api
        HttpSslDeprecation.remove(Account.current.id)
        key = Redis::RedisKeys.key(:http_ssl_migration_user_ids, Account.current.id)
        BaseRedis.srem(key, @agent.id)
      end
    end
    it "create with support help needed false custom ssl agent agreed" do
      begin
        login_admin
        stub_private_api
        create_deprecation_of_custom_ssl_data_agent_agreed
        post(:create, construct_params(support_help_needed: false, custom_ssl: true))
        assert_response(202)
      ensure
        stub_public_api
        HttpSslDeprecation.remove(Account.current.id)
      end
    end
    it "create with support help needed false custom ssl true bucket3" do
      begin
        login_admin
        stub_private_api
        create_deprecation_of_custom_ssl_data_bucket1(Account.current, false)
        post(:create, construct_params(support_help_needed: false, custom_ssl: true))
        assert_response(202)
        agent_added_in_redis_key(@agent)
      ensure
        stub_public_api
        HttpSslDeprecation.remove(Account.current.id)
        key = Redis::RedisKeys.key(:http_ssl_migration_user_ids, Account.current.id)
        BaseRedis.srem(key, @agent.id)
      end
    end
    it "create with support help needed false custom ssl true bucket3 esm enabled" do
      begin

        login_admin
        stub_private_api
        create_deprecation_of_custom_ssl_data_bucket1(Account.current, false)
        post(:create, construct_params(support_help_needed: false, custom_ssl: true))
        assert_response(202)
        agent_added_in_redis_key(@agent)
      ensure
        stub_public_api
        HttpSslDeprecation.remove(Account.current.id)
        key = Redis::RedisKeys.key(:http_ssl_migration_user_ids, Account.current.id)
        BaseRedis.srem(key, @agent.id)
      end
    end
    def agent_assertions(user, support_help_needed, custom_ssl = false)
      if custom_ssl then
        data = HttpSslDeprecation.get(Account.current.id)
      else
        data = FreshplugDeprecation.get(Account.current.id)
      end
      assert(data.present?)
      time_assertions(data)
      assert_equal(data["deprecate_flag"], "true")
      assert_equal(data["agent_accepted"], "true")
      assert_equal(data["id"], "#{user.id}")
      assert_equal(data["email"], "#{user.email}")
      assert_equal(data["name"], "#{user.name}")
      assert_equal(data["support_help_needed"], support_help_needed)
    end
    def agent_added_in_redis_key(user)
      key = Redis::RedisKeys.key(:http_ssl_migration_user_ids, Account.current.id)
      user_ids = BaseRedis.smembers(key)
      assert_equal(user_ids, [user.id.to_s])
    end
    def time_assertions(data)
      assert(data["agent_agreement_time"].present?)
      assert(data["warning_enable_time"].present?)
      assert(data["deprecation_time"].present?)
    end
  end
end
