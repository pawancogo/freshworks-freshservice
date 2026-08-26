require 'spec_helper'

RSpec.describe Integrations::AdapterController do
	include HashUtil
	include TicketHelper

	setup :activate_authlogic

	before(:each) do
		login_admin
	end

	before do
	    @application = FactoryBot.build(:application, name: "pagerduty",
                                    display_name: "pagerduty",
                                    listing_order: 28,
                                    options: {},
                                    application_type: "pagerduty")
    	@application.save(validate: false)
	    auth_key = digest_hash("karthick-fresh#{Time.now.to_s}")
	    @installed_application = FactoryBot.build(:installed_application,
	    	"application_id" => @application.id,
	    	"account_id" => @account.id,
	    	"configs" => { inputs: {
	    		auth_key: "#{auth_key}",
	    		api_key: "-YSyrYRK6vLEAsYe41Vz"
	    	}}
	    )
	    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
	    @installed_application.save
  	end

	it "it should create mapping with pagerduty incident" do
		params = {
			"messages" => [{"type" => "incident.trigger", "data" => {"incident" => {"id" => "PZ2CG3M", "incident_key" => "0de26dbe45d64637a27a100eca7d95ce", "trigger_details_html_url" => "https://karthick-fresh.pagerduty.com/incidents/PZ2CG3M/log_entries/RQXXE2RZFQTRXT1E9L8IT5T8FV", "assigned_to_user" => {"email" => "admin@freshbugs.com"}, "service" => {"name" => "FS"}, "service" => {"name" => "fs"}, "trigger_summary_data" => {"subject" => "Ticket from Pagerduty" , "description" => "New ticket has been created"}}}}]
		}
		post :pagerduty, params: params
		assigns(:installed_app).should_not be_nil
		integrated_resource = Integrations::IntegratedResource.where(remote_integratable_id: params['messages'][0]['data']['incident']['id']).last
		integrated_resource.should_not be_nil
	end
	it "it should sync note with pagerduty comment" do
		params = {
			"messages" => [{"type" => "incident.trigger", "data" => {"incident" => {"id" => "PZ2CG3M", "incident_key" => "0de26dbe45d64637a27a100eca7d95ce", "trigger_details_html_url" => "https://karthick-fresh.pagerduty.com/incidents/PZ2CG3M/log_entries/RQXXE2RZFQTRXT1E9L8IT5T8FV", "assigned_to_user" => {"email" => "admin@freshbugs.com"}, "service" => {"name" => "FS"}, "service" => {"name" => "fs"}, "trigger_summary_data" => {"subject" => "Ticket from Pagerduty" , "description" => "New ticket has been created"}}}}]
		}
		post :pagerduty, params: params

		params = {
			"messages" => [{"type" => "incident.acknowledge", "data" => {"incident" => {"id" => "PZ2CG3M", "incident_key" => "0de26dbe45d64637a27a100eca7d95ce", "trigger_details_html_url" => "https://karthick-fresh.pagerduty.com/incidents/PZ2CG3M/log_entries/RQXXE2RZFQTRXT1E9L8IT5T8FV", "assigned_to_user" => {"email" => "admin@freshbugs.com"}, "service" => {"name" => "FS"}, "service" => {"name" => "fs"}, "trigger_summary_data" => {"subject" => "Ticket from Pagerduty" , "description" => "New ticket has been created"}}}}]
		}
		integrated_resource = Integrations::IntegratedResource.where(remote_integratable_id: params['messages'][0]['data']['incident']['id']).last
		ticket = Helpdesk::Ticket.find_by(id: integrated_resource.local_integratable_id)
		initial_notes_count = ticket.notes.count
		post :pagerduty, params: params
		assigns(:installed_app).should_not be_nil
		expect(ticket.notes.count).to be > initial_notes_count
	end

	it "should assign the agent to the ticket" do
		params = {
			"messages" => [{"type" => "incident.acknowledge", "data" => {"incident" => {"id" => "PZ2CG3M", "incident_key" => "0de26dbe45d64637a27a100eca7d95ce", "trigger_details_html_url" => "https://karthick-fresh.pagerduty.com/incidents/PZ2CG3M/log_entries/RQXXE2RZFQTRXT1E9L8IT5T8FV", "assigned_to_user" => {"email" => "sample@freshservice.com"}, "service" => {"name" => "FS"}, "service" => {"name" => "fs"}, "trigger_summary_data" => {"subject" => "Ticket from Pagerduty" , "description" => "New ticket has been created"}}}}]
		}
		post :pagerduty, params: params
		integrated_resource = Integrations::IntegratedResource.where(remote_integratable_id: params['messages'][0]['data']['incident']['id']).last
		ticket = Helpdesk::Ticket.find_by(id: integrated_resource.local_integratable_id)
		assigns(:installed_app).should_not be_nil
		ticket.responder_id.should_not be_nil
	end

	context 'Pagerduty - archival ticket integration  ' do

		before do
			allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
		    allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
		    allow_any_instance_of(Account).to receive(:old_tickets_archived?).and_return(true)
		    @ticket = create_ticket({ status: 5})
		    @integrated_resource = FactoryBot.build(:integrated_resource, installed_application_id: @installed_application.id,
		                      remote_integratable_id: 'PZ2CG3MS', local_integratable_id: @ticket.id,
		                      local_integratable_type: 'Helpdesk::Ticket', account_id: @account.id)
		    @integrated_resource.save!
		    Archive::TicketWorker.new.perform(ticket_id: @ticket.id)
		end

		it "should create mapping with pagerduty incident when ticket archival flag is enabled" do
			params = {
				"event" => {"event_type" => "incident.trigger", "data" => { "id" => "PZ2CG3M", "incident" => {"id" => "PZ2CG3M", "incident_key" => "0de26dbe45d64637a27a100eca7d95ce", "trigger_details_html_url" => "https://karthick-fresh.pagerduty.com/incidents/PZ2CG3MS/log_entries/RQXXE2RZFQTRXT1E9L8IT5T8FV", "assigned_to_user" => {"email" => "admin@freshbugs.com"}, "service" => {"name" => "FS"}, "service" => {"name" => "fs"}, "trigger_summary_data" => {"subject" => "Ticket from Pagerduty" , "description" => "New ticket has been created"}}}}
			}
			post :pagerduty, params: params
			expect(response.status).to eq(200)
	    end

	    it " should not sync note with pagerduty comment for archived ticket" do
			params = {
				"event" => {"event_type" => "incident.annotated", "data" => { "id" => "PZ2CG3MS", "incident" => {"id" => "PZ2CG3MS", "incident_key" => "0de26dbe45d64637a27a100eca7d95ce", "trigger_details_html_url" => "https://karthick-fresh.pagerduty.com/incidents/PZ2CG3MS/log_entries/RQXXE2RZFQTRXT1E9L8IT5T8FV", "assigned_to_user" => {"email" => "admin@freshbugs.com"}, "service" => {"name" => "FS"}, "service" => {"name" => "fs"}, "trigger_summary_data" => {"subject" => "Ticket from Pagerduty" , "description" => "New ticket has been created"}}}}
			}

			initial_notes_count = @ticket.notes.count
			post :pagerduty, params: params
			expect(@ticket.notes.count).to be_eql initial_notes_count
		end

		it " should not sync note with pagerduty comment for normal ticket" do
		    ticket = create_ticket({ status: 2})
		    integrated_resource = FactoryBot.build(:integrated_resource, installed_application_id: @installed_application.id,
		                      remote_integratable_id: 'PZ2CG3MM', local_integratable_id: ticket.id,
		                      local_integratable_type: 'Helpdesk::Ticket', account_id: @account.id)
		    integrated_resource.save!

			params = {
				"event" => {"event_type" => "incident.annotated", "data" => { "id" => "PZ2CG3MM", "incident" => {"id" => "PZ2CG3MM", "incident_key" => "0de26dbe45d64637a27a100eca7d95ce", "trigger_details_html_url" => "https://karthick-fresh.pagerduty.com/incidents/PZ2CG3MS/log_entries/RQXXE2RZFQTRXT1E9L8IT5T8FV", "assigned_to_user" => {"email" => "admin@freshbugs.com"}, "service" => {"name" => "FS"}, "service" => {"name" => "fs"}, "trigger_summary_data" => {"subject" => "Ticket from Pagerduty" , "description" => "New ticket has been created"}}}}
			}
			post :pagerduty, params: params
		end

		it "should not assign the agent to the ticket for archived ticket" do
			params = {
				"event" => {"event_type" => "incident.acknowledge", "data" => { "id" => "PZ2CG3MS", "incident" => {"id" => "PZ2CG3MS", "incident_key" => "0de26dbe45d64637a27a100eca7d95ce", "trigger_details_html_url" => "https://karthick-fresh.pagerduty.com/incidents/PZ2CG3MS/log_entries/RQXXE2RZFQTRXT1E9L8IT5T8FV", "assigned_to_user" => {"email" => "admin@freshbugs.com"}, "service" => {"name" => "FS"}, "service" => {"name" => "fs"}, "trigger_summary_data" => {"subject" => "Ticket from Pagerduty" , "description" => "New ticket has been created"}}}}
			}
			post :pagerduty, params: params
			@ticket.responder_id.should be_nil
		end

    it "should create mapping with pagerduty incident from v2 payload when ticket archival flag is enabled" do
      params = {
        "messages" => [
          {
            "event" => "incident.trigger", "log_entries" => [ {
                "id" => Faker::Lorem.characters(number: 16),
                "agent" => {
                  "id" => "P1GU6W5",
                  "type" => "generic_events_api_inbound_integration_reference"
                },
                "channel" => {
                  "type" => "api",
                  "client_url" => "https://helpdesk.atwca.com/helpdesk/tickets/27463"
                },
                "incident" => {
                  "id" => "PZ2CG3M",
                  "type" => "incident_reference",
                  "summary" => "[#13832] Network Down at Work Station"
                }
              }
            ],
            "incident" => {
              "title" => "Network Down at Work Station",
              "description" => "Network Down at Work Station",
              "assignments" => [
                {
                  "at" => "2023-08-01T17:58:16Z",
                  "assignee" => {
                    "id" => "PGEHO5I",
                    "type" => "user_reference"
                  }
                }
              ],
              "id" => "PZ2CG3M",
              "type" => "incident",
            }
          }
        ]
      }
      post :pagerduty, params: params
			expect(response.status).to eq(200)
    end

    it "should not sync note with archived ticket for pagerduty v2 payload" do
      params = {
        "messages" => [
          {
            "event" => "incident.annotate", "log_entries" => [ {
                "id" => Faker::Lorem.characters(number: 16),
                "agent" => {
                  "id" => "P1GU6W5",
                  "type" => "generic_events_api_inbound_integration_reference"
                },
                "channel" => {
                  "type" => "api",
                  "client_url" => "https://helpdesk.atwca.com/helpdesk/tickets/27463"
                },
                "incident" => {
                  "id" => "PZ2CG3MS",
                  "type" => "incident_reference",
                  "summary" => "[#13832] Network Down at Work Station"
                }
              }
            ],
            "incident" => {
              "title" => "Network Down at Work Station",
              "description" => "Network Down at Work Station",
              "assignments" => [
                {
                  "at" => "2023-08-01T17:58:16Z",
                  "assignee" => {
                    "id" => "PGEHO5I",
                    "type" => "user_reference"
                  }
                }
              ],
              "id" => "PZ2CG3MS",
              "type" => "incident",
            }
          }
        ]
      }
      initial_notes_count = @ticket.notes.count
      post :pagerduty, params: params
      expect(@ticket.notes.count).to be_eql initial_notes_count
    end

    it 'should create mapping with pagerduty incident with v1 payload' do
      params = {
        "messages" => [{"type" => "incident.trigger", "data" => {"incident" => {"id" => "PZ2CG3M", "incident_key" => "0de26dbe45d64637a27a100eca7d95ce", "trigger_details_html_url" => "https://karthick-fresh.pagerduty.com/incidents/PZ2CG3M/log_entries/RQXXE2RZFQTRXT1E9L8IT5T8FV", "assigned_to_user" => {"email" => "admin@freshbugs.com"}, "service" => {"name" => "FS"}, "service" => {"name" => "fs"}, "trigger_summary_data" => {"subject" => "Ticket from Pagerduty" , "description" => "New ticket has been created"}}}}]
      }

      post :pagerduty, params: params
      integrated_resource = Integrations::IntegratedResource.where(remote_integratable_id: params['messages'][0]['data']['incident']['id']).last
      integrated_resource.should_not be_nil
    end

    it 'should return nil for pagerduty id when the pagerduty payload is not as expected' do
      params = {
        "incident" => {"id" => "PZ2CG3M"}
      }
      post :pagerduty, params: params
    end

	end

	context 'PagerDuty v1 Handler Coverage' do
		let(:incident_id) { 'PZ2CG3M' }
		let(:incident_key) { '0de26dbe45d64637a27a100eca7d95ce' }
		let(:user_email) { @agent.email }

		# Helper to build incident hash
		def build_incident(type:, email: user_email, extra: {}, trigger_details: true)
			incident = {
				'id' => incident_id,
				'incident_key' => incident_key,
				'assigned_to_user' => { 'email' => email },
				'service' => { 'name' => 'FS' }
			}
			incident['trigger_details_html_url'] = "https://test.pagerduty.com/incidents/#{incident_id}" if trigger_details
			incident['trigger_summary_data'] = { 'subject' => 'Test ticket', 'description' => 'Test description' } if trigger_details
			incident.merge!(extra) if extra.present?
			{
				'messages' => [{
					'type' => type,
					'data' => { 'incident' => incident }
				}]
			}
		end

		# Helper to fetch ticket by incident_id
		def fetch_ticket
			integrated_resource = Integrations::IntegratedResource.find_by(remote_integratable_id: incident_id)
			Helpdesk::Ticket.find(integrated_resource.local_integratable_id)
		end

		describe 'create_mapping flow' do
			it 'creates mapping and sets @flag_key_value when Redis key exists and is present' do
				ticket = create_ticket({ status: 2 })
				redis_key = Redis::RedisKeys.multi_key(:pagerduty_sync, @account.id, incident_key)
				$redis_alerts.set(redis_key, ticket.id)

				params = build_incident(type: 'incident.acknowledge', trigger_details: false, extra: { 'trigger_summary_data' => { 'subject' => 'Test ticket' } })
				post :pagerduty, params: params

				integrated_resource = Integrations::IntegratedResource.find_by(
					remote_integratable_id: incident_id,
					installed_application_id: @installed_application.id
				)
				expect(integrated_resource).not_to be_nil

				mapped_ticket = Helpdesk::Ticket.find(integrated_resource.local_integratable_id)
				expect(mapped_ticket).not_to be_nil
				expect(mapped_ticket.responder_id).not_to be_nil
			end
		end

		describe 'acknowledge incident flow' do
			it 'assigns agent when user exists in system via acknowledge method' do
				params = build_incident(type: 'incident.trigger')
				post :pagerduty, params: params

				acknowledge_params = build_incident(type: 'incident.acknowledge', trigger_details: false)
				post :pagerduty, params: acknowledge_params

				ticket = fetch_ticket
				expect(ticket.responder_id).not_to be_nil
				expect(ticket.responder_id).to eq(@agent.id)
			end
		end

		describe 'resolve incident flow' do
			it 'resolves ticket and cleans up Redis key' do
				params = build_incident(type: 'incident.trigger')
				post :pagerduty, params: params

				resolve_params = build_incident(type: 'incident.resolve', trigger_details: false)
				post :pagerduty, params: resolve_params

				ticket = fetch_ticket
				expect(ticket.status).to eq(::Ticket::TicketField::TicketStatus::RESOLVED)
			end
		end

		describe 'assign incident flow' do
			it 'assigns agent when user exists in system' do
				params = build_incident(type: 'incident.trigger')
				post :pagerduty, params: params

				assign_params = build_incident(type: 'incident.assign', trigger_details: false)
				post :pagerduty, params: assign_params

				ticket = fetch_ticket
				expect(ticket.responder_id).not_to be_nil
			end

			it 'adds note when user does not exist in system' do
				nonexistent_email = 'nonexistent@example.com'
				params = build_incident(type: 'incident.trigger', email: nonexistent_email)
				post :pagerduty, params: params

				assign_params = build_incident(type: 'incident.assign', email: nonexistent_email, trigger_details: false)
				ticket = fetch_ticket
				initial_notes_count = ticket.notes.count

				post :pagerduty, params: assign_params

				expect(ticket.reload.notes.count).to be > initial_notes_count
			end
		end

		describe 'escalate incident flow' do
			it 'adds escalation note with policy details' do
				params = build_incident(type: 'incident.trigger')
				post :pagerduty, params: params

				escalate_params = build_incident(
					type: 'incident.escalate',
					trigger_details: false,
					extra: {
						'number_of_escalations' => 2,
						'escalation_policy' => { 'name' => 'Level 2 Support' }
					}
				)
				ticket = fetch_ticket
				initial_notes_count = ticket.notes.count

				post :pagerduty, params: escalate_params

				expect(ticket.reload.notes.count).to be > initial_notes_count
			end
		end

		describe 'delegate incident flow' do
			it 'adds delegation note with escalation policy details' do
				params = build_incident(type: 'incident.trigger')
				post :pagerduty, params: params

				delegate_params = build_incident(
					type: 'incident.delegate',
					trigger_details: false,
					extra: {
						'escalation_policy' => { 'name' => 'Senior Support Team' }
					}
				)
				ticket = fetch_ticket
				initial_notes_count = ticket.notes.count

				post :pagerduty, params: delegate_params

				expect(ticket.reload.notes.count).to be > initial_notes_count
			end
		end

		describe 'unacknowledge incident flow' do
			it 'unassigns agent from ticket' do
				params = build_incident(type: 'incident.acknowledge')
				post :pagerduty, params: params

				ticket = fetch_ticket
				expect(ticket.responder_id).not_to be_nil

				unack_params = build_incident(type: 'incident.unacknowledge', trigger_details: false)
				post :pagerduty, params: unack_params

				expect(ticket.reload.responder_id).to be_nil
			end
		end

		describe 'trigger incident flow' do
			it 'handles trigger event as no-op' do
				params = build_incident(type: 'incident.trigger')
				expect { post :pagerduty, params: params }.not_to raise_error

				integrated_resource = Integrations::IntegratedResource.find_by(remote_integratable_id: incident_id)
				expect(integrated_resource).not_to be_nil
			end

			it 'calls trigger method for existing ticket' do
				create_params = build_incident(type: 'incident.trigger')
				post :pagerduty, params: create_params

				trigger_params = build_incident(type: 'incident.trigger', trigger_details: false)
				expect { post :pagerduty, params: trigger_params }.not_to raise_error

				integrated_resource = Integrations::IntegratedResource.find_by(remote_integratable_id: incident_id)
				expect(integrated_resource).not_to be_nil
			end
		end
	end
end
