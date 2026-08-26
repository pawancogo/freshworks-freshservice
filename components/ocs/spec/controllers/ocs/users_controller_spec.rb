require_relative '../../spec_helper'

module Ocs
  RSpec.describe UsersController, type: :controller, v2_controller: true do
    routes { Ocs::Engine.routes }
    before { setup }
    it("export agents") do
      begin
        enable_ocs
        test_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
        get(:export_agents, construct_params(:ids => test_agent.id.to_s))
        assert_response(200)
        csv_array = CSV.parse(response.body, :headers => true)
        expect("text/csv; header=present; charset=utf-8").to(eq(response.header["Content-Type"]))
        export_fields.each do |name, value|
          expect((csv_array.first[name] == test_agent.public_send(value))).to(be_truthy)
        end
      ensure
        disable_ocs
      end
    end
    it("export agents when accept language provided") do
      begin
        enable_ocs
        stub_private_api
        @controller.request.headers["Accept-Language"] = "fr"
        test_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
        get(:export_agents, construct_params(:ids => test_agent.id.to_s))
        assert_response(200)
        csv_array = CSV.parse(response.body, :headers => true)
        expect(I18n.t('export_data.agents.fields.first_name')).to(eq(csv_array.headers.first))
      ensure
        (stub_public_api
        disable_ocs)
      end
    end
    it("export agents without privilege") do
      begin
        enable_ocs
        test_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
        stub_privileges(:manage_agents)
        get(:export_agents, construct_params(:ids => test_agent.id.to_s))
        assert_response(403)
      ensure

        disable_ocs
      end
    end
    it("export agents when ocs disabled") do
      disable_ocs
      test_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
      get(:export_agents, construct_params(:ids => test_agent.id.to_s))
      assert_response(403)
    end
    it("export agents when no ids given") do
      begin
        (enable_ocs
        get(:export_agents, construct_params(:ids => ""))
        response_data = JSON.parse(response.body)
        assert_response(400)
        expect("blank_user_ids").to(eq(response_data["code"])))
      ensure
        disable_ocs
      end
    end
    it("export requesters") do
      begin
        (enable_ocs
        test_user = add_new_user(@account)
        get(:export_requesters, construct_params(:ids => test_user.id.to_s))
        assert_response(200)
        csv_array = CSV.parse(response.body, :headers => true)
        expect("text/csv; header=present; charset=utf-8").to(eq(response.header["Content-Type"]))
        export_fields.each do |name, value|
          expect((csv_array.first[name] == test_user.public_send(value))).to(be_truthy)
        end)
      ensure
        disable_ocs
      end
    end
    it("export requesters when accept language provided") do
      begin
        (enable_ocs
        stub_private_api
        @controller.request.headers["Accept-Language"] = "fr"
        test_user = add_new_user(@account)
        get(:export_requesters, construct_params(:ids => test_user.id.to_s))
        assert_response(200)
        csv_array = CSV.parse(response.body, :headers => true)
        expect(I18n.t("export_data.agents.fields.first_name")).to(eq(csv_array.first.first[0])))
      ensure
        (stub_public_api
        disable_ocs)
      end
    end
    it("export requesters without privileges") do
      begin
        (enable_ocs
        test_user = add_new_user(@account)
        stub_privileges(:view_contacts, :manage_contacts)
        get(:export_requesters, construct_params(:ids => test_user.id.to_s))
        assert_response(403))
      ensure

        disable_ocs
      end
    end
    it("export requesters when ocs disabled") do
      disable_ocs
      test_user = add_new_user(@account)
      get(:export_requesters, construct_params(:ids => test_user.id.to_s))
      assert_response(403)
    end
    it("export requesters when no ids given") do
      begin
        (enable_ocs
        get(:export_requesters, construct_params(:ids => ""))
        response_data = JSON.parse(response.body)
        assert_response(400)
        expect("blank_user_ids").to(eq(response_data["code"])))
      ensure
        disable_ocs
      end
    end
    it("bulk update") do
      begin
        (enable_ocs
        test_user1 = add_new_user(@account)
        phone = "+919999999999"
        mobile = "+919999999999"
        params = { :users => ([{ :id => test_user1.id, :name => test_user1.name, :email => test_user1.email, :phone => phone, :mobile => mobile }]) }
        put(:bulk_update, construct_params(params))
        user_response = JSON.parse(response.body)["users"][0]["data"]
        assert_response(200)
        expect(phone).to(eq(user_response["phone"]))
        expect(mobile).to(eq(user_response["mobile"]))
        test_user1.reload
        expect(phone).to(eq(test_user1.phone))
        expect(mobile).to(eq(test_user1.mobile)))
      ensure
        disable_ocs
      end
    end
    it("bulk update for freshid v2 enabled account") do
      begin
        (enable_ocs
         test_user1 = add_new_user(@account)
         allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(true))
         allow_any_instance_of(User).to(receive(:update_freshid_user).and_return(Freshid::V2::Models::User.new({ email: test_user1.email, alias: [] })))
         phone = '+919999999999'
         mobile = '+919999999999'
         params = { users: ([{ id: test_user1.id, name: test_user1.name, email: test_user1.email, phone: phone, mobile: mobile }]) }
         put(:bulk_update, construct_params(params))
         assert_response(200)
         test_user1.reload
         expect(phone).to(eq(test_user1.phone))
         expect(mobile).to(eq(test_user1.mobile)))
      ensure

        disable_ocs
      end
    end
    it("bulk partial update") do
      begin
        (enable_ocs
        test_user1 = add_new_user(@account)
        test_user2 = add_new_user(@account)
        params = { :users => ([{ :id => test_user1.id, :name => test_user1.name, :email => test_user1.email, :phone => "+919999999999", :mobile => "+919999999999" }, { :id => test_user2.id, :name => test_user2.name, :email => test_user2.email, :phone => "9999999999", :mobile => nil }]) }
        put(:bulk_update, construct_params(params))
        response_data = JSON.parse(response.body)
        assert_response(207)
        expect(200).to(eq(response_data["users"][0]["status"]))
        expect(400).to(eq(response_data["users"][1]["status"])))
      ensure
        disable_ocs
      end
    end
    it("bulk update without privileges") do
      begin
        enable_ocs
        test_user1 = add_new_user(@account)
        stub_privileges(:manage_agents, :view_contacts, :manage_contacts)
        params = { :users => ([{ :id => test_user1.id, :name => test_user1.name, :email => test_user1.email, :phone => "+919999999999", :mobile => "+919999999999" }]) }
        put(:bulk_update, construct_params(params))
        assert_response(403)
      ensure

        disable_ocs
      end
    end
    it("bulk update when ocs disabled") do
      disable_ocs
      put(:bulk_update, construct_params({}))
      assert_response(403)
    end
    it("bulk update without users in params") do
      begin
        (enable_ocs
        params = { :users => ([]) }
        put(:bulk_update, construct_params(params))
        assert_response(400))
      ensure
        disable_ocs
      end
    end
    private
    def enable_ocs
      unless @account.oncall_scheduling_enabled? then
        @account.features.oncall_scheduling.create
      end
    end
    def disable_ocs
      if @account.oncall_scheduling_enabled? then
        @account.features.oncall_scheduling.destroy
      end
    end
    def stub_privileges(*privileges)
      privileges.each do |privilege|
        allow_any_instance_of(User).to receive(:privilege?).with(privilege, nil, :options => ({ :workspace_id => nil, :account_level_access => false })).and_return(false)
      end
    end
    def export_fields
      field_ids = [:first_name, :last_name, :phone, :mobile]
      field_ids.index_by { |field| I18n.t("export_data.agents.fields.#{field}") }
    end
  end
end
