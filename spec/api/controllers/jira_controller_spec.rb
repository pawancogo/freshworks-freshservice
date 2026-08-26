# frozen_string_literal: true

require 'spec_helper'
module ApiIntegrations
  RSpec.describe JiraController, type: :controller, v2_controller: true do
    include JiraTestHelper
    include ControllerTestHelper
    include IntegrationsTestHelper
    include Ticket::TicketsTestHelper
    include UsersHelper

    setup :activate_authlogic

    before do
      @agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
      allow(controller).to receive(:api_current_user).and_return(@agent)
      allow(controller).to receive(:check_privilege).and_return(true)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
      allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
    end

    def request_params
      { version: '_', format: :json }
    end

    def wrap_cname(params = {})
      { jira: params }
    end

    before(:each) do
      log_in(@agent)
      jira_app_setup
    end

    after(:each) do
      uninstall_app("jira")
    end

    it "app not found" do
      uninstall_app("jira")
      ticket = create_ticket
      post :link , params: construct_params(local_integratable_id: ticket.id, local_integratable_type: 'issue-tracking-ticket', remote_key: 'MINO-1'), format: :json
      response_json = JSON.parse(@response.body)
      assert_response(400)
      expect(response_json["exception"]).to(eq(true))
    end

    it "link jira" do
      allow_any_instance_of(Integrations::JiraIssue).to(receive(:make_rest_call).and_return({}))
      ticket = create_ticket
      Sidekiq::Testing.inline! do
        post :link , params: construct_params(local_integratable_id: ticket.id, local_integratable_type: 'issue-tracking-ticket', remote_key: 'MINO-1')[:params], format: :json
        assert_response(200)
      end
      response_data = JSON.parse(@response.body)
      table_json = fetch_data_from_ig
      expect(response_data['integrated_resource']['custom_field']).to_not(be_nil)
      response_data['integrated_resource'] = response_data['integrated_resource'].except!('custom_field')
      expect(response_data).to(eq(table_json))
    end

    it "link jira error" do
      uninstall_app("jira")
      ticket = create_ticket
      Sidekiq::Testing.inline! do
        post :link , params: construct_params(local_integratable_id: ticket.id, local_integratable_type: 'issue-tracking-ticket', remote_key: 'MINO-1')[:params], format: :json
      end
      assert_response(400)
    end

    it 'link jira returns a 404 status when Jira API returns an error response' do
      res_data = { text: '{"errorMessages":["Issue does not exist or you do not have permission to see it."],"errors":{}}', status: 404 }
      allow_any_instance_of(HttpRequestProxy).to(receive(:fetch).and_return(res_data))
      allow_any_instance_of(Integrations::JiraIssue).to receive(:delete_custom_field)
      ticket = create_ticket
      post :link , params: construct_params(local_integratable_id: ticket.id, local_integratable_type: 'issue-tracking-ticket', remote_key: 'MINO-1')[:params], format: :json
      assert_response(404)
    end

    it "unlink jira" do
      allow_any_instance_of(HttpRequestProxy).to(receive(:fetch).and_return(content_type: 'application/json', status: 204))
      table_json = link_jira_issue
      post :unlink, params: construct_params(id: table_json['integrated_resource']['id'], remote_key: 'MINO-1')[:params], format: :json
      assert_response(200)
      expect({ status: true }.deep_stringify_keys!).to(eq(JSON.parse(response.body)))
    end

    it "unlink jira error" do
      allow_any_instance_of(HttpRequestProxy).to(receive(:fetch).and_return(content_type: 'application/json', status: 204))
      table_json = link_jira_issue

      expect_any_instance_of(Integrations::JiraIssue).to receive(:make_rest_call).and_raise(StandardError)
      post :unlink, params: construct_params(id: table_json['integrated_resource']['id'], remote_key: 'MINO-1')[:params], format: :json
      assert_response(400)
    end

    it "destroy jira" do
      allow_any_instance_of(HttpRequestProxy).to(receive(:fetch).and_return(content_type: 'application/json', status: 204))
      table_json = link_jira_issue
      delete :destroy, params: construct_params(id: table_json['integrated_resource']['id'])[:params], format: :json
      assert_response(200)
    end

    it "destroy jira error" do
      allow_any_instance_of(HttpRequestProxy).to(receive(:fetch).and_return(content_type: 'application/json', status: 204))
      table_json = link_jira_issue

      expect_any_instance_of(Integrations::JiraIssue).to receive(:make_rest_call).and_raise(StandardError)
      delete :destroy, params: construct_params(id: table_json['integrated_resource']['id'])[:params], format: :json
      assert_response(400)
    end

    it "projects" do
      allow_any_instance_of(Integrations::JiraIssue).to receive(:make_rest_call).and_return(jira_fetch_project_issues_resp)
      post :projects, params: construct_params({}), format: :json
      assert_response(200)
      response_data = JSON.parse(@response.body)
      expect(response_data).to(eq(project_issues_resp.deep_stringify_keys!))
    end

    it "projects error" do
      uninstall_app("jira")
      allow_any_instance_of(Integrations::JiraIssue).to(receive(:make_rest_call).and_return(jira_fetch_project_issues_resp))
      post :projects, params: construct_params({}), format: :json
      assert_response(400)
    end

    it 'projects error http' do
      allow_any_instance_of(HttpRequestProxy).to(receive(:fetch).and_return(content_type: 'application/json', status: 400, text: ''))
      post :projects, params: construct_params({}), format: :json
      assert_response(200)
      response_data = JSON.parse(@response.body)
      expect(response_data).to(eq({'res_projects': [], 'res_issues': []}.deep_stringify_keys!))
    end

    it "issues" do
      ticket = create_ticket
      create_payload = jira_create_payload(ticket.id)
      allow_any_instance_of(Integrations::JiraIssue).to receive(:make_rest_call).and_return(create_jira_resp)
      post :issues, params: construct_params(create_payload), format: :json
      assert_response(200)
      response_data = JSON.parse(@response.body)
      expect(response_data).to(eq(create_jira_resp.deep_stringify_keys!))
    end

    it 'issues with business agents' do
      begin
        create_payload = business_agent_setup
        post :issues, params: construct_params(create_payload), format: :json
        assert_response(200)
      ensure
      end
    end

    it 'issues return integrated resource' do
      ticket = create_ticket
      create_payload = jira_create_payload(ticket.id)
      allow_any_instance_of(Integrations::JiraIssue).to receive(:make_rest_call).and_return(create_jira_with_key_resp)
      post :issues, params: construct_params(create_payload), format: :json
      assert_response(200)
    end

    it "issues error" do
      uninstall_app("jira")
      ticket = create_ticket
      create_payload = jira_create_payload(ticket.id)
      post :issues, params: construct_params(create_payload)[:params], format: :json
      assert_response(400)
    end

    describe '#jirabizrulespec' do
      it 'should change the stauts of jira ticket when fs ticket is changed status' do
        allow_any_instance_of(HttpRequestProxy).to(receive(:fetch).and_return(content_type: 'application/json', status: 204))
        table_json = link_jira_issue
        ticket = Account.current.tickets.find(table_json['integrated_resource']['local_integratable_id'])
        allow_any_instance_of(Integrations::JiraIssue).to receive(:make_rest_call).and_return({json_data: {status: 200}})
        expect(Integrations::JiraUtil.new.status_changed(ticket, {notify_value: 'update_status'})).to be_nil
      end
      it 'should add comment in jira ticket when fs ticket is changed status' do
        allow_any_instance_of(HttpRequestProxy).to(receive(:fetch).and_return(content_type: 'application/json', status: 204))
        table_json = link_jira_issue
        ticket = Account.current.tickets.find(table_json['integrated_resource']['local_integratable_id'])
        note = ticket.notes.build({
          note_body_attributes: { body: Faker::Lorem.sentence(word_count: 3)},
          private: false,
          incoming: true,
          source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:email],
          account_id: ticket.account_id,
          user_id: ticket.requester.id
        })
        note.save
        allow_any_instance_of(Integrations::JiraIssue).to receive(:make_rest_call).and_return({json_data: {status: 200}})
        expect(Integrations::JiraUtil.new.status_changed(note, {notify_value: 'comment_in_jira'})).not_to be_nil
      end
    end

    def fetch_data_from_ig
      table_data = Integrations::IntegratedResource.where(remote_integratable_id: 'MINO-1')
      JSON.parse(table_data[0].to_json)
    end

    def link_jira_issue
      ticket = create_ticket
      post :link, params: construct_params(local_integratable_id: ticket.id, local_integratable_type: 'issue-tracking-ticket', remote_key: 'MINO-1')[:params], format: :json
      assert_response(200)
      response_data = JSON.parse(@response.body)
      expect(response_data).not_to be_nil
      fetch_data_from_ig
    end

    def jira_app_setup
      uninstall_app("jira")
      install_app("jira", jira_app_configs)
    end

    def business_agent_setup
      allow_any_instance_of(Account).to receive(:business_agent_type_addon?).and_return(true)
      allow_any_instance_of(User).to receive(:business_agent?).and_return(true)
      ticket = create_ticket
      create_payload = jira_create_payload(ticket.id)
      allow_any_instance_of(Integrations::JiraIssue).to receive(:make_rest_call).and_return(create_jira_resp)
      create_payload
    end

    after do
      uninstall_app("jira")
    end
  end
end
