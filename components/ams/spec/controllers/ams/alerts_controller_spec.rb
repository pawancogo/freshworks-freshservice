# frozen_string_literal: true
require_relative '../../spec_helper'
module Ams
  RSpec.describe AlertsController, type: :controller, v2_controller: true do
    routes { Ams::Engine.routes }
    include(Ticket::TicketsTestHelper)
    include(AlertsHelper)
    include ControllerTestHelper

    before do
      setup
      common_setup
    end
    def common_setup
      @alert = alert_index_data
    end
    it("index") do
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@alert))
      resource = parse_alert(@alert)["resource"]
      get(:index, controller_params(filter_params("resource", @alert.resource)))
      assert_response(200)
      expect((JSON.parse(response.body)["alerts"].count > 0)).to(be_truthy)
      expect((JSON.parse(response.body)["alerts"].first["resource"] == resource)).to(be_truthy)
    end
    it("index with acknowledged by name") do
      alert = sample_alert
      user = add_agent(@account, role_ids: ([@account.roles.agent_role.id]))
      alert["acknowledged_by"] = user.id
      @alert = alert_index_data(alert)
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@alert))
      get(:index, controller_params(filter_params("resource", @alert.resource)))
      assert_response(200)
      expect((JSON.parse(response.body)["alerts"].count > 0)).to(be_truthy)
      expect((JSON.parse(response.body)["alerts"].first["acknowledged_by_name"] == user.name)).to(be_truthy)
      user.destroy
    end
    it("index without workspace ids") do
      begin
        (allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@alert))
        workspace_id = parse_alert(@alert)["workspace_id"]
        get(:index, controller_params(filter_params("resource", @alert.resource)))
        assert_response(200)
        expect((JSON.parse(response.body)["alerts"].count > 0)).to(be_truthy)
        expect((JSON.parse(response.body)["alerts"].first["workspace_id"] == workspace_id)).to(be_truthy))
      end
    end
    it("index with workspace ids") do
      begin
        (allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@alert))
        workspace_id = parse_alert(@alert)["workspace_id"]
        get(:index, controller_params(filter_params("workspace_id", @alert.workspace_id)))
        assert_response(200)
        expect((JSON.parse(response.body)["alerts"].count > 0)).to(be_truthy)
        expect((JSON.parse(response.body)["alerts"].first["workspace_id"] == workspace_id)).to(be_truthy))
      end
    end
    it("index with incident id") do
      begin
        (allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@alert))
        incident_id = parse_alert(@alert)["incident_id"]
        get(:index, controller_params(filter_params("incident_id", @alert.incident_id)))
        assert_response(200)
        expect((JSON.parse(response.body)["alerts"].count > 0)).to(be_truthy)
        expect((JSON.parse(response.body)["alerts"].first["incident_id"] == incident_id)).to(be_truthy))
      end
    end
    context 'with view name in params' do
      it 'gives alerts list' do
        allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@alert))
        input_params = controller_params(filter_params('workspace_id', @alert.workspace_id))
        input_params[:params][:view] = :archived
        get(:index, input_params)
        assert_response(200)
        expect(parsed_response['alerts'].count).to be(1)
      end
    end
    it("index with asset id") do
      begin
        (asset_id = parse_alert(@alert)['asset_id']
        allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@alert))
        get(:index, controller_params(filter_params("asset_id", asset_id)))
        assert_response(200)
        expect((JSON.parse(response.body)["alerts"].count > 0)).to(be_truthy)
        expect((JSON.parse(response.body)["alerts"].first["asset_id"] == asset_id)).to(be_truthy))
      end
    end
    it("index no current workspace") do
      begin
        (allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@alert))
        get(:index, controller_params(filter_params("resource", @alert.resource)))
        assert_response(200)
        expect(Workspace.current).to(be_nil))
      end
    end
    it("show") do
      @alert = alert_show_data
      alert_id = JSON.parse(@alert.body)["alert"]["id"]
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@alert))
      get(:show, controller_params(id: alert_id))
      assert_response(200)
      expect(JSON.parse(response.body)["alert"]).to_not(be_nil)
      expect((JSON.parse(response.body)["alert"]["id"] == alert_id)).to(be_truthy)
    end
    it("update") do
      alert = sample_alert
      alert_id = alert["id"]
      user = @account.technicians.last
      alert["acknowledged_by"] = user.id
      @alert = alert_show_data(alert)
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@alert))
      put(:update, controller_params(id: alert_id, alert: ({ acknowledged_by: user.id })))
      assert_response(200)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response["alert"]).to_not(be_nil)
      expect((parsed_response["alert"]["id"] == alert_id)).to(be_truthy)
      expect((parsed_response["alert"]["acknowledged_by_name"] == user.name)).to(be_truthy)
    end
    it("update without privilege") do
      alert = sample_alert
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(alert))
      allow_any_instance_of(User).to(receive(:privilege?).with(:manage_alerts, nil, options: { workspace_id: nil, account_level_access: false }).and_return(false))
      put(:update, controller_params(id: alert["id"], alert: ({ acknowledged_by: rand((1..100)) })))
      assert_response(403)
    end
    it("searchprops tags") do
      search_val = Faker::Name.name
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(search_result(search_val)))
      get(:tags, controller_params(search_params("tags", search_val)))
      assert_response(200)
      expect((JSON.parse(response.body)["results"].count > 0)).to(be_truthy)
      expect(JSON.parse(response.body)["results"].first.start_with?(search_val)).to(eq(true))
    end
    it("searchprops resource") do
      search_val = Faker::Name.name
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(search_result(search_val)))
      get(:alert_resource, controller_params(search_params('resource', search_val)))
      assert_response(200)
      expect((JSON.parse(response.body)["results"].count > 0)).to(be_truthy)
      expect(JSON.parse(response.body)["results"].first.start_with?(search_val)).to(eq(true))
    end
    it("searchprops tags no results") do
      search_val = Faker::Name.name
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(empty_search_result))
      get(:tags, controller_params(search_params('tags', search_val)))
      assert_response(200)
      expect((JSON.parse(response.body)["results"].count == 0)).to(be_truthy)
    end
    it("logs") do
      alert = sample_alert
      logs = alert_logs(alert)
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(logs))
      get(:logs, controller_params(id: alert["id"]))
      assert_response(200)
      expect((JSON.parse(response.body)["logs"].count > 1)).to(be_truthy)
    end
    it("activities") do
      alert = sample_alert
      activities = alert_activities(alert)
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(activities))
      get(:activities, controller_params(id: alert["id"]))
      assert_response(200)
      expect((JSON.parse(response.body)["activities"].count > 1)).to(be_truthy)
    end
    it("ticket") do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:workspace).and_return(Workspace.primary_workspace)
      requester = add_new_user(@account)
      post(:ticket, construct_params(ticket_params(requester.id, rand((1..4)))))
      assert_response(200)
      expect(JSON.parse(response.body)["alert_ticket"]["id"]).to_not(be_nil)
      requester.destroy
    end
    it("ticket with valid categories") do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:workspace).and_return(Workspace.primary_workspace)
      requester = add_new_user(@account)
      payload = ticket_params(requester.id, rand((1..4)))
      category = @account.shared_picklist_value_from_cache.first
      sub_category = category[:nested_options].first if category.present?
      item_category = sub_category[:nested_options].first if sub_category.present?
      payload.merge!(category: category[:value], sub_category: sub_category[:value], item_category: item_category[:value])
      post(:ticket, construct_params(payload))
      assert_response(200)
      new_ticket = @account.tickets.find(JSON.parse(response.body)["alert_ticket"]["id"])
      expect(new_ticket).to_not(be_nil)
      expect(category[:value]).to(eq(new_ticket.category))
      expect(sub_category[:value]).to(eq(new_ticket.sub_category))
      expect(item_category[:value]).to(eq(new_ticket.item_category))
      requester.destroy
    end
    it("ticket with invalid categories") do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:workspace).and_return(Workspace.primary_workspace)
      requester = add_new_user(@account)
      payload = ticket_params(requester.id, rand((1..4)))
      payload.merge!(category: Faker::Lorem.sentence, sub_category: Faker::Lorem.sentence, item_category: Faker::Lorem.sentence)
      post(:ticket, construct_params(payload))
      assert_response(200)
      new_ticket = @account.tickets.find(JSON.parse(response.body)["alert_ticket"]["id"])
      expect(new_ticket).to_not(be_nil)
      expect(new_ticket.category).to(be_nil)
      expect(new_ticket.sub_category).to(be_nil)
      expect(new_ticket.item_category).to(be_nil)
      requester.destroy
    end
    it("invalid ticket") do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:workspace).and_return(Workspace.primary_workspace)
      requester = add_new_user(@account)
      post(:ticket, construct_params(ticket_params(requester.id, rand((5..10)))))
      assert_response(422)
      expect(JSON.parse(response.body)["errors"].present?).to(eq(true))
    end

    describe '#ticket - major_incident create' do
      let(:test_user) { add_new_user(@account) }
      let(:payload) do
        ticket_params(test_user.id, rand((1..4))).tap do |hsh|
          hsh['ticket_type'] = Ams::Constants::TICKET_TYPE[:major_incident]
          hsh['workspace_id'] = Workspace.current.display_id
        end
      end

      context 'with major_incident feature' do
        before do
          @account.features.major_incident.create
          Workspace.primary_workspace.make_current
          allow_any_instance_of(described_class).to receive(:check_privilege).and_return(true)
          allow_any_instance_of(Helpdesk::Ticket).to receive(:workspace).and_return(Workspace.current)
        end
        context 'when user is having mi_create privilege' do
          before do
            test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:mi_create])
            agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
            login_as(agent)
          end

          it 'creates major incident as expected' do
            post(:ticket, construct_params(payload))
            expect(response.status).to eq(200)
            expect(parsed_response['alert_ticket']['id']).to be_present
          end
        end

        context 'when user is not having mi_create privilege' do
          before do
            test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:view_alerts])
            agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
            login_as(agent)
          end

          it 'throws forbidden error' do
            post(:ticket, construct_params(payload))
            expect(response.status).to eq(403)
            expect(parsed_response['errors'].first['code']).to eq('forbidden')
            expect(parsed_response['errors'].first['message']).to eq('Forbidden')
          end
        end
      end

      context 'without major_incident feature' do
        before { @account.features.major_incident.destroy }
        it 'throws unprocessable_entity error' do
          post(:ticket, construct_params(payload))
          expect(response.status).to eq(422)
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors']).to eq([ { 'field' => 'error', 'message' => 'Major Incident not enabled', 'code' => 'unprocessable_entity' }])
        end
      end
    end

    it("bulk update") do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:workspace).and_return(Workspace.primary_workspace)
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(failed_ids))
      put(:bulk_update, construct_params('alerts' => { 'ids' => ([rand((1..10))]) }, 'update_field' => 'state'))
      assert_response(200)
      expect(JSON.parse(@response.body)["failed_alert_ids"].present?).to(eq(true))
    end
    it("bulk update for inc") do
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(failed_ids))
      put(:bulk_update, construct_params("alert" => { "ids" => ([rand((1..10))]) }, "incident_id" => rand(1000..2000), "update_field" => 'incident_id'))
      assert_response(422)
      expect(JSON.parse(response.body)["errors"].present?).to(eq(true))
    end
    %w[attach detach].each do |endpoint|
      define_method("test_#{endpoint}_with_invalid_incident") do
        alert_id = parse_alert(@alert)["id"]
        allow_any_instance_of(ProxyService).to(receive(:perform).and_return([]))
        put(endpoint, controller_params(id: alert_id, incident_id: Faker::Number.number(digits: 4), incident_ref_id: Faker::Number.number(digits: 4)))
        assert_response(422)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response.present?).to(eq(true))
        expect(parsed_response["description"].eql?("Validation failed")).to(eq(true))
        expect(parsed_response.dig("errors", 0, "message").eql?("No such incident is found")).to(eq(true))
      end
      define_method("test_#{endpoint}_with_valid_incident") do
        alert_id = parse_alert(@alert)["id"]
        allow_any_instance_of(ProxyService).to(receive(:perform).and_return([]))
        put(endpoint, controller_params(id: alert_id, incident_id: @account.tickets.first.display_id, incident_ref_id: @account.tickets.first.id))
        assert_response(204)
      end
    end
    it("destroy") do
      alert_id = parse_alert(@alert)["id"]
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return([]))
      delete(:destroy, controller_params(id: alert_id))
      assert_response(204)
    end
    it("bulk destroy") do
      alert_id = parse_alert(@alert)["id"]
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return([]))
      put(:bulk_destroy, controller_params(ids: alert_id))
      assert_response(204)
    end

    describe '#unarchive' do
      it 'unarchives alert and returns 204' do
        allow_any_instance_of(ProxyService).to(receive(:perform).and_return([]))
        alert_id = parse_alert(@alert)['id']
        put :unarchive, controller_params(id: alert_id)
        assert_response(204)
      end
    end
  end
end
