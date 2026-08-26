require 'spec_helper'

RSpec.describe ApiWebhooksController do
	include TicketHelper
	include Ticket::TicketFieldsSpecHelper
	include WorkspaceHelper

  setup :activate_authlogic

	before(:each) do
    request.env["HTTP_ACCEPT"] = "application/json"
		@global_workspace = @account.global_workspace_from_cache.make_current
		@account.reload.make_current
		ci_role = @account.roles.find_by(name: 'Account Admin')&.id
		accessible_workspace = @global_workspace
		ws_info = {
			workspace_info: [
				{ workspace_id: accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role }] }
			]
		}
		@user = add_test_esm_agent(@account, ws_info)
	  log_in(@user)
	end

	it "should create webhooks for user" do
		post :create, params: {"url" => "http://requestb.in/14beecl1", "name" => "user_create", "description" => "testing",
                   "event_data" => [{"name" => "user_action", "value" => "create"}]}
		response.status.should eql(201)
	end

	it "should create webhooks for zapier integration" do
		create_custom_field
		post :create, params: {"url" => "http://requestb.in/14beecl1", "name" => "https://zapier.com/app/editor/subscription:253930560", "description" => "testing",
                   "event_data" => [{"name" => "ticket_action", "value" => "update"}]}
        va_rule_data = VaRule.where(rule_type: 13).first.action_data
		response.status.should eql(201)
		expect(va_rule_data.to_s).to include("custom_dropdown")
		expect(va_rule_data.to_s).to include("custom_text")
		expect(va_rule_data.to_s).to include("custom_number")
		expect(va_rule_data.to_s).to include("custom_checkbox")
		expect(va_rule_data.to_s).to include("custom_paragraph")
		expect(va_rule_data.to_s).to include("custom_decimal")
		expect(va_rule_data.to_s).to include("custom_datetime")
	end

	it "should fail for create webhooks" do
		post :create, params: {"url" => "http://requestb.in/14beecl1", "name" => "user_create", "description" => "testing",
                   "event_data" => [{"name" => "user_action", "value" => "delete"}]}
		response.status.should eql(422)
	end

	it "should delete webhooks" do
		post :create, params: { 'url' => 'http://requestb.in/14beecl1', 'name' => 'user_create', 'description' => 'testing',
									 'event_data' => [{'name' => 'user_action', 'value' => 'create'}]}
		response.status.should eql(201)

		id = VaRule.where(rule_type: 13).first.id
		delete :destroy, format: :json, params: { "controller" => "api_webhooks", "action" => "destroy", "id" => id }
		response.status.should eql 200
	end

	it "should create webhooks for ticket" do
		post :create, params: {"url" => "http://testticketurl.com", "name" => "ticket_create", "description" => "testing",
                   "event_data" => [{"name" => "ticket_action", "value" => "create"}]}
		response.status.should eql 201
	end

	it "should create webhooks for note" do
		post :create, params: {"url" => "http://testnoteurl.com", "name" => "note_create", "description" => "testing",
                   "event_data" => [{"name" => "note_action", "value" => "create"}]}
		response.status.should eql 201
	end

	it "should create webhooks for note with username" do
		post :create, params: {"url" => "http://testnotesurl.com", "username" => "sathish@freshdesk.com",
                   "password" => "test", "name" => "note_create_username", "description" => "testing",
                   "event_data" => [{"name" => "note_action", "value" => "create"}]}
		response.status.should eql 201
	end

	it "should create webhooks for note with api key" do
		post :create, params: {"url" => "http://testnotesapi.com", "api_key" => "dummyapikey", "name" => "note_create_api_key", "description" => "testing",
                   "event_data" => [{"name" => "note_action", "value" => "create"}]}
		response.status.should eql 201
	end

	it "should create webhooks for ticket update" do
		post :create, params: {"url" => "http://ticketupdate.com", "name" => "ticket_update", "description" => "testing",
                   "event_data" => [{"name" => "ticket_action", "value" => "update"}]}
		response.status.should eql 201
	end

	it "should create webhooks for user update" do
		Resque.inline = true 
		post :create, params: {"url" => "http://testnotesapi.com", "api_key" => "dummyapikey", "name" => "user_update", "description" => "testing",
                   "event_data" => [{"name" => "user_action", "value" => "update"}]}
		@ticket = create_ticket({status: 2})
		@ticket.status = 3
		@ticket.save!
    Resque.inline = false
		response.status.should eql 201
	end

	def create_custom_field
		Account.current.ticket_fields.all_custom_fields.destroy_all
		create_custom_field_ticket("custom_text", :text)
		create_custom_field_ticket("custom_number", :number)
		create_custom_field_ticket("custom_checkbox", :checkbox)
		create_custom_field_ticket("custom_decimal", :decimal)
		create_custom_field_ticket("custom_datetime", :date)
		create_custom_field_ticket("custom_paragraph", :paragraph)
    	pos = @account.ticket_fields.last.position
		flexifield_def_id = @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id
    	flexifield_def_entry = FactoryBot.create(:flexifield_def_entry,
                                              flexifield_def_id: flexifield_def_id,
                                              flexifield_alias: "custom_dropdown_#{@account.id}",
                                              flexifield_name: "custom_dropdown",
                                              account_id: @account.id,
                                              flexifield_coltype: 'dropdown')
    	ticket_field = FactoryBot.create(:ticket_field, account_id: @account.id,
                                     name: "custom_dropdown_#{@account.id}",
                                     label: "custom_dropdown",
                                     label_in_portal: "custom_dropdown",
                                     required: true,
                                     flexifield_def_entry_id: flexifield_def_entry.id,
                                     field_type: 'custom_dropdown',
                                     position: pos + 1,
                                     field_options: { section_present: false })
    	FactoryBot.create(:picklist_value, account_id: @account.id,
                                        value: 'First Choice',
                                        pickable_id: ticket_field.id,
                                        pickable_type: ticket_field.class,
                                        position: 1 )
    	FactoryBot.create(:picklist_value, account_id: @account.id,
                                    value: 'Second Choice',
                                    pickable_id: ticket_field.id,
                                    pickable_type: ticket_field.class,
                                    position: 2 )
	  end
end
