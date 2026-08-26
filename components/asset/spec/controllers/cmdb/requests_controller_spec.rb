require_relative '../../spec_helper'
require 'sidekiq/testing'

describe Cmdb::RequestsController do
	include TicketHelper
	include Cmdb::CmdbTestHelper
	include IntegrationsHelper
	include Itil::ChangeHelper
	include Itil::ItilModuleHelper
	include Cmdb::ProductHelper
	include Cmdb::RedisClearHelper
	include WorkspacesHelper

	setup :activate_authlogic

	before do
		remove_total_asset_key(@account)
		@account.reload
		login_admin
		@agent.make_current
		Sidekiq::Worker.clear_all
	end

	let(:config_item) { create_config_item }

	describe "#index" do
		it "should create new ticket" do
			post :new_ticket, :format => 'html', params: { :asset_id => config_item.id }
			response.should render_template "cmdb/items/_create_new_ticket"
			expect(response).to be_successful_with_body(/#{config_item.name}/)
		end
		it "should create new change" do
			post :new_change, :format => 'html', params: { :type => "assets", :asset_id => config_item.id }
			response.should render_template "itil/changes/_new_change"
			expect(response).to be_successful_with_body(/#{config_item.name}/)
    end

    it "should render new project partial" do
			create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: "freshrelease"})
			allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({text: "{\"projects\":[{\"name\":\"Build a Social Network\",\"key\":\"BSN\"}]}", content_type: "application/json", status: 200})
			post :new_project, format: 'html', params: { type: "assets", asset_id: config_item.id }
			response.should render_template "itil/shared/_freshrelease_v2_project_link_modal"
    end

    it "should render new project task partial" do
			create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: "freshrelease"})
			allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({text: "{\"projects\":[{\"name\":\"Build a Social Network\",\"key\":\"BSN\"}]}", content_type: "application/json", status: 200})
			post :new_project_task, format: 'html', params: { type: "assets", asset_id: config_item.id }
			response.should render_template "itil/shared/_freshrelease_v2_item_link_modal"
    end

    it "should render list incidents partial" do
			post :list_incidents, format: 'html', params: { type: "assets" }
			response.should render_template "itil/shared/_link_module"
    end

    it "should render list changes partial" do
			post :list_changes, format: 'html', params: { type: "assets" }
			response.should render_template "itil/shared/_link_module"
    end

		it "should link incident to the asset" do
			Sidekiq::Testing.fake! do
			ticket = generate_itil_ticket(requester_id: @agent.id).ticket
				post :link_incident, format: 'html', params: { type: "assets", itil_item: [ticket.id], asset_id: config_item.id, display_id: config_item.display_id }
      	job = Sidekiq::Worker.jobs.select { |job| job["args"][0].dig("params", "payload_type") == "ticket_update" }.first
				params = job["args"][0]["params"]
      	expect(params["central_changes"]["model_changes"]["assets"]["added"][0]["id"]).to eq(config_item.display_id)
      	expect(params["central_changes"]["model_changes"]["assets"]["added"][0]["name"]).to eq(config_item.name)
				response.should redirect_to "/cmdb/items/#{config_item.display_id}#requests"
      end
    end

		it "should throw record not found for invalid id" do
			ticket = generate_itil_ticket(requester_id: @agent.id).ticket
			post :link_incident, format: 'html', params: { type: "assets", itil_item: [ticket.id], asset_id: 1000000, display_id: 100000 }
			response.should be_not_found
			response.body.should =~ /You may have mistyped the address or the page may have moved/
		end

		it "should throw record not found for invalid workspace" do
			secondary_workspace = create_workspace({ name: 'Test Workspace 1' })
			Workspace.primary_workspace.make_current
			new_config_item = create_config_item(workspace_id: secondary_workspace.display_id)
			ticket = generate_itil_ticket(requester_id: @agent.id).ticket
			post :link_incident, format: 'html', params: { type: "assets", itil_item: [ticket.id], asset_id: new_config_item.id, display_id: new_config_item.display_id }
			response.should be_not_found
			response.body.should =~ /You may have mistyped the address or the page may have moved/
		end

    it "should link incident to a service asset" do
      Sidekiq::Testing.fake! do
      ticket = generate_itil_ticket(requester_id: @agent.id).ticket
        config_item = create_config_item({ ci_type_id: Cmdb::CiType.services.id })
        post :link_incident, format: 'html', params: { type: "assets", itil_item: [ticket.id], asset_id: config_item.id, display_id: config_item.display_id }
        job = Sidekiq::Worker.jobs.select { |job| job["args"][0].dig("params", "payload_type") == "ticket_update" }.first
        params = job["args"][0]["params"]
        expect(params["central_changes"]["model_changes"]["assets"]["added"][0]["id"]).to eq(config_item.display_id)
        expect(params["central_changes"]["model_changes"]["assets"]["added"][0]["name"]).to eq(config_item.name)
        response.should redirect_to "/cmdb/items/#{config_item.display_id}#requests"
      end
    end

		it "should link change to the asset" do
			Sidekiq::Testing.fake! do
				change = create_change({requester_id: @agent.id, owner_id: @agent.id})
				post :link_change, format: 'html', params: { type: "assets", itil_item_id: change.id, asset_id: config_item.id, display_id: config_item.display_id }
				job = Sidekiq::Worker.jobs.select { |job| job["args"][0].dig("params", "payload_type") == "change_update" }.first
				params = job["args"][0]["params"]
				expect(params["central_changes"]["model_changes"]["assets"]["added"][0]["display_id"]).to eq(config_item.display_id)
				expect(params["central_changes"]["model_changes"]["assets"]["added"][0]["name"]).to eq(config_item.name)
				response.should redirect_to "/cmdb/items/#{config_item.display_id}#requests"
      end
		end
	end
end
