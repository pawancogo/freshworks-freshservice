require 'spec_helper'

module Admin
  RSpec.describe DkimConfigsController, type: :controller, v2_controller: true do
    include DkimConfigTestHelper

    before do
      setup
      stub_private_api
      create_dkim_config
    end

    after do
      stub_public_api
    end

    def wrap_cname(params = {})
      { dkim_config: params }
    end
    def proxy_obj(status: , body: nil)
      Faraday::Response.new(status: status, body: body)
    end
    it "index with feature enabled" do
      get(:index, controller_params({}))
      assert_response(200)
      expect(response.body).to match_json_expression(dkim_index_pattern)
    end
    it "create with dkim config failure" do
      begin
        stub_dkim_request(status: 400)
        post(:create, controller_params(id: @dkim_config.id))
        assert_response(400)
        expect(response.body).to match_json_expression(request_error_pattern(:dkim_record_already_exists, domain: @dkim_config.email_domain))
      ensure

      end
    end
    it "create a dkim config" do
      begin
        stub_dkim_request(status: 200, body: get_dkim_response_body)
        post(:create, controller_params(id: @dkim_config.id))
        @dkim_config.reload
        assert_response(201)
        expect(response.body).to match_json_expression(get_dc_show_pattern(dkim_config: (@dkim_config), dkim_id: (@dkim_id)))
      ensure

      end
    end
    it "show a dkim config" do
      dkim_id = rand(1000)
      @dkim_config.update(dkim_config: get_dc_records_pattern(dkim_config: (@dkim_config), dkim_id: dkim_id, verified: true))
      get(:show, controller_params(id: @dkim_config.id))
      assert_response(200)
      expect(response.body).to match_json_expression(get_dc_show_pattern(dkim_config: (@dkim_config), dkim_id: dkim_id, verified: true))
    end
    it "verify a dkim config failure" do
      begin
        stub_dkim_request(status: 400)
        put(:verify, construct_params(id: @dkim_config.id))
        @dkim_config.reload
        assert_response(400)
        expect(response.body).to match_json_expression(request_error_pattern(:invalid_dkim_config, domain: @dkim_config.email_domain))
      ensure

      end
    end
    it "verify a dkim config" do
      begin
        stub_dkim_request(status: 200, body: get_dkim_response_body(verified: true))
        put(:verify, construct_params(id: @dkim_config.id))
        @dkim_config.reload
        assert_response(200)
        expect(response.body).to match_json_expression(get_dc_verify_pattern(dkim_config: (@dkim_config), dkim_id: (@dkim_id)))
      ensure

      end
    end
    it "verify a dkim config sidekiq verification" do
      begin
        stub_dkim_request(status: 200, body: get_dkim_response_body(verified: true))
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          put(:verify, construct_params(id: @dkim_config.id))
          assert_response(200)
          expect((Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"].size == 1))
        end
      ensure

      end
    end
    it "delete a dkim config failure" do
      begin
        stub_dkim_request(status: 500)
        delete(:destroy, construct_params(id: @dkim_config.id))
      rescue => e
        expect("StandardError").to(eq(e.class.to_s))
      ensure

      end
    end
    it "delete a dkim config" do
      begin
        stub_dkim_request(status: 204)
        delete(:destroy, construct_params(id: @dkim_config.id))
        @dkim_config.reload
        assert_response(204)
        expect(0).to(eq(@dkim_config.status))
      ensure

      end
    end
    it "delete dkim and set custom selector" do
      create_dkim_config(dkim_config: get_dc_verify_pattern(dkim_config: (@dkim_config), dkim_id: rand(1000)))
      allow_any_instance_of(DkimConfigService).to receive(:make_client_request).and_return(proxy_obj(status: 204))
      delete(:destroy, construct_params(id: @dkim_config.id))
      @dkim_config.reload
      expect(@dkim_config.dkim_config).to(be_nil)
      expect(DkimConfigConstants::DEFAULT_SELECTOR_VALUE).to(eq(@dkim_config.selector))
    end
    it "delete dkim and max custom selector" do
      create_dkim_config(dkim_config: get_dc_verify_pattern(dkim_config: (@dkim_config), dkim_id: rand(1000)))
      @dkim_config.update(selector: (DkimConfigConstants::MAX_SELECTOR_LIMIT))
      allow_any_instance_of(DkimConfigService).to receive(:make_client_request).and_return(proxy_obj(status: 204))
      delete(:destroy, construct_params(id: @dkim_config.id))
      @dkim_config.reload
      expect(@dkim_config.dkim_config).to(be_nil)
      expect(nil).to(eq(@dkim_config.selector))
    end

    private

    def create_user_role
      @role ||= create_role(name: Faker::Name.name, privilege_list: (%w[manage_tickets 0 edit_ticket_properties]), modules_scope: ({ tickets_scope: "2" }))
    end
    def create_restricted_agent
      @restricted_agent ||= add_agent(@account, name: Faker::Name.name, active: 1, role_ids: ([@role.id]))
    end
    def set_restricted_privilege
      create_user_role
      create_restricted_agent
      @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(@restricted_agent.single_access_token, "X")
    end
    def stub_dkim_request(response_body)
      allow_any_instance_of(DkimConfigService).to receive(:make_client_request).and_return(proxy_obj(**response_body))
    end
  end
end
