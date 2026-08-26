# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Itil::Integrations::Pagerdutyv3Handler do
  include IntegrationsHelper
  include TicketHelper
  include UsersHelper

  before do
    @agent.make_current
    @app_name = 'pagerduty'
    @input_options = {
      inputs: {
        pd_domain: 'dev-freshservicedev',
        default_service: 'PZ2Z3AF',
        webhook_v2: 'true',
        api_key: 'dummytoken',
        auth_key: 'dummytoken'
      }
    }
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    @application = FactoryBot.build(:application, name: "pagerduty",
                                    display_name: "pagerduty",
                                    listing_order: 28,
                                    options: {},
                                    application_type: "pagerduty")
    @application.save(validate: false)
    @installed_application = FactoryBot.build(:installed_application, "application_id" => @application.id, "account_id" => @account.id, "configs" => @input_options)
    @installed_application.save
    user_config = {account: 'dev-freshservicedev', service_key: 'c42e91daad204608c041fabc8c6cf68b', service_name: 'ghost'}
    @user_creds = Integrations::UserCredential.add_or_update(@installed_application, Account.current.agents.first, user_config)
    @response_from_pd = { text: '{"incident": { "description": "this is des"}, "user": { "email": "sample@freshservice.com"}}', status: 200}
    @app_config = { account: 'dev-freshservicedev'}
    @trigger_event = {
      "event" => {
        "id" => Faker::Lorem.characters(number: 10),
        "event_type" => "incident.triggered",
        "resource_type" => "incident",
        "occurred_at" => "2023-01-11T06:57:03.447Z",
        "agent" => {
          "html_url" => "https://dev-freshservicedev.pagerduty.com/users/PX38SG0",
          "id" => "PX38SG0",
          "self" => "https://api.pagerduty.com/users/PX38SG0",
          "summary" => "kumara raja",
          "type" => "user_reference"
        },
        "client" => nil,
        "data" => {
          "id" => Faker::Lorem.characters(number: 10),
          "type" => "incident",
          "self" => "https://api.pagerduty.com/incidents/Q186E2JKBUMIBS",
          "html_url" => "https://dev-freshservicedev.pagerduty.com/incidents/Q186E2JKBUMIBS",
          "number" => 58,
          "status" => "triggered",
          "incident_key" => Faker::Lorem.characters(number: 10),
          "created_at" => "2023-01-11T06:57:03Z",
          "title" => Faker::Lorem.characters(number: 10),
          "service" => {
            "html_url" => "https://dev-freshservicedev.pagerduty.com/services/PZ2Z3AF",
            "id" => "PZ2Z3AF",
            "self" => "https://api.pagerduty.com/services/PZ2Z3AF",
            "summary" => "ghost",
            "type" => "service_reference"
          },
          "assignees" => [
            {
              "id" => "PX38SG0",
              "self" => "https://api.pagerduty.com/users/PX38SG0",
              "summary" => "kumara raja",
              "type" => "user_reference"
            }
          ],
          "urgency" => "high"
        }
      }
    }
    @trigger_note = {
      "event" => {
        "id" => Faker::Lorem.characters(number: 10),
        "event_type" => "incident.annotated",
        "resource_type" => "incident",
        "occurred_at" => Time.now.utc.to_s,
        "data" => {
        "incident" => {
          "html_url" => "https://dev-freshservicedev.pagerduty.com/incidents",
          "id" => @trigger_event["event"]["data"]["id"],
          "self" => "https://api.pagerduty.com/incidents/Q19TYIL09S0CZH",
          "summary" => "vignesh venkatesan 1",
          "type" => "incident_reference"
          },
        "id" => "P4ND8DQ",
        "content" => "Note addded in pagerudty",
        "trimmed" => false,
        "type" => "incident_note"
        }
      }
    }
    @trigger_acknowledged = {
      "event" => {
        "id" => Faker::Lorem.characters(number: 10),
        "event_type" => "incident.acknowledged",
        "resource_type" => "incident",
        "occurred_at" => Time.now.utc.to_s,
        "agent" =>  {
          "html_url" => "https://dev-freshservicedev.pagerduty.com/users/PX38SG0",
          "id" => "PX38SG0",
          "self" => "https://api.pagerduty.com/users/PX38SG0",
          "summary" => "kumara raja",
          "type" => "user_reference"
          },
        "data" => {
          "id" => @trigger_event["event"]["data"]["id"],
          "type" => "incident",
          "status" => "acknowledged",
          "incident_key" => @trigger_event["event"]["data"]["incident_key"],
          "created_at" => "2023-01-10T07:27:29Z",
          "title" => "The server is on fire. bharath",
          "urgency": "high",
          "assignees" => [
            {
            "html_url" => "https://dev-freshservicedev.pagerduty.com/users/PX38SG0",
            "id" => "PX38SG0",
            "self" => "https://api.pagerduty.com/users/PX38SG0",
            "summary" => "kumara raja",
            "type" => "user_reference"
            }
          ],
        }
      }
    }
    @trigger_unacknowledged = {
      "event" => {
        "id" => Faker::Lorem.characters(number: 10),
        "event_type" => "incident.unacknowledged",
        "resource_type" => "incident",
        "occurred_at" => Time.now.utc.to_s,
        "agent" =>  {
          "html_url" => "https://dev-freshservicedev.pagerduty.com/users/PX38SG0",
          "id" => "PX38SG0",
          "self" => "https://api.pagerduty.com/users/PX38SG0",
          "summary" => "kumara raja",
          "type" => "user_reference"
          },
        "data" => {
          "id" => @trigger_event["event"]["data"]["id"],
          "type" => "incident",
          "status" => "acknowledged",
          "incident_key" => @trigger_event["event"]["data"]["incident_key"],
          "created_at" => "2023-01-10T07:27:29Z",
          "title" => @trigger_event["event"]["data"]["title"],
          "urgency": "high",
          "assignees" => [
            {
              "html_url" => "https://dev-freshservicedev.pagerduty.com/users/PX38SG0",
              "id" => "PX38SG0",
              "self" => "https://api.pagerduty.com/users/PX38SG0",
              "summary" => "kumara raja",
              "type" => "user_reference"
            }
          ],
        }
      }
    }
    @trigger_resolved = {
      "event" => {
        "id" => Faker::Lorem.characters(number: 10),
        "event_type" => "incident.resolved",
        "resource_type" => "incident",
        "occurred_at" => "2023-01-11T06:57:03.447Z",
        "agent" => {
          "html_url" => "https://dev-freshservicedev.pagerduty.com/users/PX38SG0",
          "id" => "PX38SG0",
          "self" => "https://api.pagerduty.com/users/PX38SG0",
          "summary" => "kumara raja",
          "type" => "user_reference"
          },
        "data" => {
          "id" =>  @trigger_event["event"]["data"]["id"],
          "type" => "incident",
          "self" => "https://api.pagerduty.com/incidents/Q186E2JKBUMIBS",
          "html_url" => "https://dev-freshservicedev.pagerduty.com/incidents/Q186E2JKBUMIBS",
          "number" => 58,
          "status" => "triggered",
          "incident_key" =>  @trigger_event["event"]["data"]["incident_key"],
          "created_at" => "2023-01-11T06:57:03Z",
          "title" =>  @trigger_event["event"]["data"]["title"],
          "service" => {
          "html_url" => "https://dev-freshservicedev.pagerduty.com/services/PZ2Z3AF",
          "id" => "PZ2Z3AF",
          "self" => "https://api.pagerduty.com/services/PZ2Z3AF",
          "summary" => "ghost",
          "type" => "service_reference"
          },
        "assignees" => [
          {
          "id" => "PX38SG0",
          "self" => "https://api.pagerduty.com/users/PX38SG0",
          "summary" => "kumara raja",
          "type" => "user_reference"
          }
        ],
        "escalation_policy": {
          "html_url": "https://dev-freshservicedev.pagerduty.com/escalation_policies/P2Y6AYC",
          "id": "P2Y6AYC",
          "self": "https://api.pagerduty.com/escalation_policies/P2Y6AYC",
          "summary": "esclation 1",
          "type": "escalation_policy_reference"
          },
        "urgency" => "high"
        }
      }
    }
    allow_any_instance_of(Itil::Integrations::Pagerdutyv3Handler).to receive(:get_installed_app_data).and_return(@installed_application)
    allow_any_instance_of(Itil::Integrations::Pagerdutyv3Handler).to receive(:get_installed_app_credentials).and_return(@app_config)
    allow_any_instance_of(Itil::Integrations::Pagerdutyv3Handler).to receive(:get_api_token).and_return('Ji6EwskWE4AXPR6k7Q')
    allow_any_instance_of(Itil::Integrations::Pagerdutyv3Handler).to receive(:make_rest_call).and_return(@response_from_pd)
  end

  it "when incident is trigged in pagerduty we should create a ticket in freshservice" do
    create_pd_ticket_and_link_in_fs
    expect(@integrated_resources.nil?).to be false
  end

  it "should create a incident in freshservice when an incident is created in pagerduty through inbound integrations" do
    trigger_event_through_integration = Marshal.load(Marshal.dump(@trigger_event))
    trigger_event_through_integration['event']['agent']['type'] = 'inbound_integration_reference'
    create_pd_ticket_and_link_in_fs(trigger_event_through_integration)
    expect(@integrated_resources.nil?).to be(false), "Integrated resource entry is nil"
  end

  it "should identify the payload triggered due to workflow action -> send to pagerduty and link pager duty incident to corresponding freshservice incident" do
    ticket_obj = create_ticket
    trigger_event_through_workflow = Marshal.load(Marshal.dump(@trigger_event))
    trigger_event_through_workflow['event']['client'] = { "name" => nil,  "url" => "https://#{current_account.full_domain}/helpdesk/tickets/#{ticket_obj.display_id}" }
    create_pd_ticket_and_link_in_fs(trigger_event_through_workflow)
    expect(@integrated_resources.nil?).to be(false), "Integrated resource entry is nil"
    expect(@integrated_resources.local_integratable_id).to be(ticket_obj.id), "Pagerduty payload triggered created duplicate ticket in FS."
  end

  it "when note is added to incident in pagerduty we should create a note in freshservice" do
    create_pd_ticket_and_link_in_fs
    Itil::Integrations::Pagerdutyv3Handler.new(@trigger_note, Account.current, @installed_application).notify()
    expect(@linked_ticket.notes.count).to eq(2)
  end

  it "when incident is acknowledged in pd we should assign it to ticket in freshservice with email" do
    create_pd_ticket_and_link_in_fs
    allow_any_instance_of(Itil::Integrations::Pagerdutyv3Handler).to receive(:make_rest_call).and_return(@response_from_pd)
    Itil::Integrations::Pagerdutyv3Handler.new(@trigger_acknowledged, Account.current, @installed_application).notify()
    expect(@linked_ticket.reload.responder.nil?).to eq false
  end

  it "when incident is acknowledged in pd we should assign it to ticket in freshservice with out email" do
    create_pd_ticket_and_link_in_fs
    allow_any_instance_of(Itil::Integrations::Pagerdutyv3Handler).to receive(:make_rest_call).and_return({ text: '{"incident": { "description": "this is des"}, "user": { "email": "testemail@freshworks.com"}}', status: 200})
    Itil::Integrations::Pagerdutyv3Handler.new(@trigger_acknowledged, Account.current, @installed_application).notify()
    expect(@linked_ticket.notes.count).to eq(2)
  end

  it "when incident is unacknowledged in pd we should unassign the ticket in freshservice" do
    create_pd_ticket_and_link_in_fs
    Itil::Integrations::Pagerdutyv3Handler.new(@trigger_unacknowledged, Account.current, @installed_application).notify()
    @linked_ticket.reload
    expect(@linked_ticket.responder_id).to be nil
  end

  it "when incident is resolved in pd we should resolve the ticket in freshservice" do
    create_pd_ticket_and_link_in_fs
    Itil::Integrations::Pagerdutyv3Handler.new(@trigger_resolved, Account.current, @installed_application).notify()
    @linked_ticket.reload
    expect(@linked_ticket.status).to be 4
  end

  it "when event is happened which is not on the list we should ignore from freshservice" do
    @trigger_assigned = {
      "event" => {
          "id" => Faker::Lorem.characters(number: 10),
          "event_type" => "incident.assigned",
          "resource_type" => "incident",
          "occurred_at" => "2023-01-11T07:06:24.444Z",
          "agent" => {
            "html_url" => "https://dev-freshservicedev.pagerduty.com/users/PX38SG0",
            "id" => "PX38SG0",
            "self" => "https://api.pagerduty.com/users/PX38SG0",
            "summary" => "kumara raja",
            "type" => "user_reference"
          },
          "data" => {
            "id" => @trigger_event["event"]["data"]["id"],
            "type" => "incident",
            "self" => "https://api.pagerduty.com/incidents/Q186E2JKBUMIBS",
            "html_url" => "https://dev-freshservicedev.pagerduty.com/incidents/Q186E2JKBUMIBS",
            "number" => 58,
            "status" => "triggered",
            "incident_key" => @trigger_event["event"]["data"]["incident_key"],
            "created_at" => "2023-01-11T06:57:03Z",
            "title" => @trigger_event["event"]["data"]["title"],
            "service" => {
              "html_url" => "https://dev-freshservicedev.pagerduty.com/services/PZ2Z3AF",
              "id" => "PZ2Z3AF",
              "self" => "https://api.pagerduty.com/services/PZ2Z3AF",
              "summary" => "ghost",
              "type" => "service_reference"
            },
            "assignees" => [
              {
                "html_url" => "https://dev-freshservicedev.pagerduty.com/users/PX38SG0",
                "id" => "PX38SG0",
                "self" => "https://api.pagerduty.com/users/PX38SG0",
                "summary" =>  "kumara raja",
                "type" => "user_reference"
              }
            ],
            "escalation_policy" => {
              "html_url" => "https://dev-freshservicedev.pagerduty.com/escalation_policies/PFTFVEF",
              "id" => "PFTFVEF",
              "self" => "https://api.pagerduty.com/escalation_policies/PFTFVEF",
              "summary" => "Default",
              "type" => "escalation_policy_reference"
            },

            "urgency" => "high"
          }
        }
    }
    Itil::Integrations::Pagerdutyv3Handler.new(@trigger_assigned, Account.current, @installed_application).notify()
  end

  it "when exception is raised we sould logg it in console" do
    allow_any_instance_of(Itil::Integrations::Pagerdutyv3Handler).to receive(:triggered).and_raise(RestClient::Exception)
    Itil::Integrations::Pagerdutyv3Handler.new(@trigger_event, Account.current, @installed_application).notify()
  end

  it "when incident is esclated in pd we should add a note to the ticket in freshservice" do
    create_pd_ticket_and_link_in_fs
    @trigger_escalated = {
      "event" => {
          "id" => Faker::Lorem.characters(number: 10),
          "event_type" => "incident.escalated",
          "resource_type" => "incident",
          "occurred_at" => "2023-01-11T07:06:24.444Z",
          "agent" => {
            "html_url" => "https://dev-freshservicedev.pagerduty.com/users/PX38SG0",
            "id" => "PX38SG0",
            "self" => "https://api.pagerduty.com/users/PX38SG0",
            "summary" => "kumara raja",
            "type" => "user_reference"
          },
          "data" => {
            "id" => @trigger_event["event"]["data"]["id"],
            "type" => "incident",
            "self" => "https://api.pagerduty.com/incidents/Q186E2JKBUMIBS",
            "html_url" => "https://dev-freshservicedev.pagerduty.com/incidents/Q186E2JKBUMIBS",
            "number" => 58,
            "status" => "triggered",
            "incident_key" => @trigger_event["event"]["data"]["incident_key"],
            "created_at" => "2023-01-11T06:57:03Z",
            "title" => @trigger_event["event"]["data"]["title"],
            "service" => {
              "html_url" => "https://dev-freshservicedev.pagerduty.com/services/PZ2Z3AF",
              "id" => "PZ2Z3AF",
              "self" => "https://api.pagerduty.com/services/PZ2Z3AF",
              "summary" => "ghost",
              "type" => "service_reference"
            },
            "assignees" => [
              {
                "html_url" => "https://dev-freshservicedev.pagerduty.com/users/PX38SG0",
                "id" => "PX38SG0",
                "self" => "https://api.pagerduty.com/users/PX38SG0",
                "summary" =>  "kumara raja",
                "type" => "user_reference"
              }
            ],
            "escalation_policy" => {
              "html_url" => "https://dev-freshservicedev.pagerduty.com/escalation_policies/PFTFVEF",
              "id" => "PFTFVEF",
              "self" => "https://api.pagerduty.com/escalation_policies/PFTFVEF",
              "summary" => "Default",
              "type" => "escalation_policy_reference"
            },

            "urgency" => "high"
          }
        }
    }
    Itil::Integrations::Pagerdutyv3Handler.new(@trigger_escalated, Account.current, @installed_application).notify()
    expect(@linked_ticket.notes.count).to eq(2)
  end

  it "when incident is delegated in pd we should add a note to the ticket in freshservice" do
    create_pd_ticket_and_link_in_fs
    @trigger_delegate = {
        "event" => {
          "id" => Faker::Lorem.characters(number: 10),
          "event_type" => "incident.delegated",
          "resource_type" => "incident",
          "occurred_at" => "2023-01-11T06:57:03.447Z",
          "agent" => {
            "html_url" => "https://dev-freshservicedev.pagerduty.com/users/PX38SG0",
            "id" => "PX38SG0",
            "self" => "https://api.pagerduty.com/users/PX38SG0",
            "summary" => "kumara raja",
            "type" => "user_reference"
          },
          "data" => {
            "id" =>  @trigger_event["event"]["data"]["id"],
            "type" => "incident",
            "self" => "https://api.pagerduty.com/incidents/Q186E2JKBUMIBS",
            "html_url" => "https://dev-freshservicedev.pagerduty.com/incidents/Q186E2JKBUMIBS",
            "number" => 58,
            "status" => "triggered",
            "incident_key" => @trigger_event["event"]["data"]["incident_key"],
            "created_at" => "2023-01-11T06:57:03Z",
            "title" => @trigger_event["event"]["data"]["title"],
            "service" => {
              "html_url" => "https://dev-freshservicedev.pagerduty.com/services/PZ2Z3AF",
              "id" => "PZ2Z3AF",
              "self" => "https://api.pagerduty.com/services/PZ2Z3AF",
              "summary" => "ghost",
              "type" => "service_reference"
            },
            "assignees" => [
              {
                "id" => "PX38SG0",
                "self" => "https://api.pagerduty.com/users/PX38SG0",
                "summary" => "kumara raja",
                "type" => "user_reference"
              }
            ],
            "escalation_policy" => {
              "html_url" => "https://dev-freshservicedev.pagerduty.com/escalation_policies/P2Y6AYC",
              "id" => "P2Y6AYC",
              "self" => "https://api.pagerduty.com/escalation_policies/P2Y6AYC",
              "summary" => "esclation 1",
              "type" => "escalation_policy_reference"
            },
            "urgency" => "high"
          }
        }
      }
    Itil::Integrations::Pagerdutyv3Handler.new(@trigger_delegate, Account.current, @installed_application).notify()
    expect(@linked_ticket.notes.count).to eq(2)
  end

  it "when app config is nil the api calls from the payload should not go" do
    allow_any_instance_of(Itil::Integrations::Pagerdutyv3Handler).to receive(:load_installed_app_data).and_return(nil)
    create_pd_ticket_and_link_in_fs
  end

  it "when user from pagerduty not in freshservice" do
    allow_any_instance_of(Itil::Integrations::Pagerdutyv3Handler).to receive(:get_user).and_return(nil)
    create_pd_ticket_and_link_in_fs
  end

  it "when there is no user form the incident trigger payload" do
    @trigger_event_without_agent = {
      "event" => {
        "id" => Faker::Lorem.characters(number: 10),
        "event_type" => "incident.triggered",
        "resource_type" => "incident",
        "occurred_at" => "2023-01-11T06:57:03.447Z",
        "data" => {
          "id" => Faker::Lorem.characters(number: 10),
          "type" => "incident",
          "self" => "https://api.pagerduty.com/incidents/Q186E2JKBUMIBS",
          "html_url" => "https://dev-freshservicedev.pagerduty.com/incidents/Q186E2JKBUMIBS",
          "number" => 58,
          "status" => "triggered",
          "incident_key" => Faker::Lorem.characters(number: 10),
          "created_at" => "2023-01-11T06:57:03Z",
          "title" => Faker::Lorem.characters(number: 10),
          "service" => {
          "html_url" => "https://dev-freshservicedev.pagerduty.com/services/PZ2Z3AF",
          "id" => "PZ2Z3AF",
          "self" => "https://api.pagerduty.com/services/PZ2Z3AF",
          "summary" => "ghost",
          "type" => "service_reference"
        },
        "urgency" => "high"
        }
      }
    }
    Itil::Integrations::Pagerdutyv3Handler.new(@trigger_event_without_agent, Account.current, @installed_application).notify()
  end

  it "when pd ticket is created from Freshservice we should just create the mapping" do
    ticket = create_ticket
    allow_any_instance_of(Itil::Integrations::Pagerdutyv3Handler).to receive(:make_rest_call).and_return(@response_from_pd)
    allow_any_instance_of(Itil::Integrations::Pagerdutyv3Handler).to receive(:get_others_redis_key).and_return(ticket.id)
    @trigger_event = {
      "event" => {
        "id" => Faker::Lorem.characters(number: 10),
        "event_type" => "incident.triggered",
        "resource_type" => "incident",
        "occurred_at" => "2023-01-11T06:57:03.447Z",
        "agent" => {
          "html_url" => "https://dev-freshservicedev.pagerduty.com/users/PX38SG0",
          "id" => "PX38SG0",
          "self" => "https://api.pagerduty.com/users/PX38SG0",
          "summary" => "kumara raja",
          "type" => "user_reference"
        },
        "data" => {
          "id" => Faker::Lorem.characters(number: 10),
          "type" => "incident",
          "self" => "https://api.pagerduty.com/incidents/Q186E2JKBUMIBS",
          "html_url" => "https://dev-freshservicedev.pagerduty.com/incidents/Q186E2JKBUMIBS",
          "number" => 58,
          "status" => "triggered",
          "incident_key" => Faker::Lorem.characters(number: 10),
          "created_at" => "2023-01-11T06:57:03Z",
          "title" => Faker::Lorem.characters(number: 10),
          "service" => {
            "html_url" => "https://dev-freshservicedev.pagerduty.com/services/PZ2Z3AF",
            "id" => "PZ2Z3AF",
            "self" => "https://api.pagerduty.com/services/PZ2Z3AF",
            "summary" => "ghost",
            "type" => "service_reference"
          },
          "assignees" => [
            {
              "id" => "PX38SG0",
              "self" => "https://api.pagerduty.com/users/PX38SG0",
              "summary" => "kumara raja",
              "type" => "user_reference"
            }
          ],
          "urgency" => "high"
        }
      }
    }
    Itil::Integrations::Pagerdutyv3Handler.new(@trigger_event, Account.current, @installed_application).notify()
    @integrated_resources = Integrations::IntegratedResource.find_by(local_integratable_id: ticket.id)
  end

  it "when pd ticket is created from Freshservice we should just create the mapping without user" do
    ticket = create_ticket
    allow_any_instance_of(Itil::Integrations::Pagerdutyv3Handler).to receive(:make_rest_call).and_return(@response_from_pd)
    allow_any_instance_of(Itil::Integrations::Pagerdutyv3Handler).to receive(:get_user).and_return(nil)
    allow_any_instance_of(Itil::Integrations::Pagerdutyv3Handler).to receive(:get_others_redis_key).and_return(ticket.id)
    @trigger_event = {
      "event" => {
        "id" => Faker::Lorem.characters(number: 10),
        "event_type" => "incident.triggered",
        "resource_type" => "incident",
        "occurred_at" => "2023-01-11T06:57:03.447Z",
        "agent" => {
          "html_url" => "https://dev-freshservicedev.pagerduty.com/users/PX38SG0",
          "id" => "PX38SG0",
          "self" => "https://api.pagerduty.com/users/PX38SG0",
          "summary" => "kumara raja",
          "type" => "user_reference"
        },
        "data" => {
          "id" => Faker::Lorem.characters(number: 10),
          "type" => "incident",
          "self" => "https://api.pagerduty.com/incidents/Q186E2JKBUMIBS",
          "html_url" => "https://dev-freshservicedev.pagerduty.com/incidents/Q186E2JKBUMIBS",
          "number" => 58,
          "status" => "triggered",
          "incident_key" => Faker::Lorem.characters(number: 10),
          "created_at" => "2023-01-11T06:57:03Z",
          "title" => Faker::Lorem.characters(number: 10),
          "service" => {
            "html_url" => "https://dev-freshservicedev.pagerduty.com/services/PZ2Z3AF",
            "id" => "PZ2Z3AF",
            "self" => "https://api.pagerduty.com/services/PZ2Z3AF",
            "summary" => "ghost",
            "type" => "service_reference"
          },
          "assignees" => [
            {
              "id" => "PX38SG0",
              "self" => "https://api.pagerduty.com/users/PX38SG0",
              "summary" => "kumara raja",
              "type" => "user_reference"
            }
          ],
          "urgency" => "high"
        }
      }
    }
    Itil::Integrations::Pagerdutyv3Handler.new(@trigger_event, Account.current, @installed_application).notify()
    integrated_resources = Integrations::IntegratedResource.find_by(local_integratable_id: ticket.id)
    expect(integrated_resources).should_not be_nil
  end

  it "should create ticket when there is no assignees and user in pagerduty payload" do
    trigger_event_with_no_user_payload = {
      "event" => {
        "id" => Faker::Lorem.characters(number: 10),
        "event_type" => "incident.triggered",
        "resource_type" => "incident",
        "occurred_at" => "2023-01-11T06:57:03.447Z",
        "agent" => {
          "html_url" => "https://dev-freshservicedev.pagerduty.com/users/PX38SG0",
          "id" => "PX38SG0",
          "self" => "https://api.pagerduty.com/users/PX38SG0",
          "summary" => "Freshservice Production",
          "type" => "inbound_integration_reference"
        },
        "data" => {
          "id" => Faker::Lorem.characters(number: 10),
          "type" => "incident",
          "self" => "https://api.pagerduty.com/incidents/Q186E2JKBUMIBS",
          "html_url" => "https://dev-freshservicedev.pagerduty.com/incidents/Q186E2JKBUMIBS",
          "number" => 58,
          "status" => "triggered",
          "incident_key" => Faker::Lorem.characters(number: 10),
          "created_at" => "2023-01-11T06:57:03Z",
          "title" => Faker::Lorem.characters(number: 10),
          "service" => {
            "html_url" => "https://dev-freshservicedev.pagerduty.com/services/PZ2Z3AF",
            "id" => "PZ2Z3AF",
            "self" => "https://api.pagerduty.com/services/PZ2Z3AF",
            "summary" => "ghost",
            "type" => "service_reference"
          },
          "urgency" => "high"
        }
      }
    }
    create_pd_ticket_and_link_in_fs(trigger_event_with_no_user_payload)
    expect(@integrated_resources).should_not be_nil
  end

  it "should not create ticket when the PagerDuty payload is not proper" do
    @trigger_event = {
      "event" => {
        "id" => Faker::Lorem.characters(number: 10),
        "event_type" => "incident.triggered",
        "resource_type" => "incident",
        "occurred_at" => "2023-01-11T06:57:03.447Z",
        "agent" => {
          "html_url" => "https://dev-freshservicedev.pagerduty.com/users/PX38SG0",
          "id" => "PX38SG0",
          "self" => "https://api.pagerduty.com/users/PX38SG0",
          "summary" => "kumara raja",
          "type" => "user_reference"
        },
        "data" => {
          "id" => Faker::Lorem.characters(number: 10)
        }
      }
    }
    try_to_create_ticket_without_user(@trigger_event)
    expect(@integrated_resources.nil?).to be(true)
  end

  it "should not link the FS ticket with pagerduty incident if FS ticket's display id is not found" do
    ticket_obj = create_ticket
    trigger_event_through_workflow = Marshal.load(Marshal.dump(@trigger_event))
    fake_display_id = ticket_obj.display_id + 3
    trigger_event_through_workflow['event']['client'] = { "name" => nil,  "url" => "https://#{current_account.full_domain}/helpdesk/tickets/#{fake_display_id}" }
    create_pd_ticket_and_link_in_fs(trigger_event_through_workflow)
    expect(@integrated_resources.nil?).to be(true), "Integrated resource entry is not nil"
  end

  def try_to_create_ticket_without_user(pd_webhook_payload)
    failure_response_from_pd = { text: '{"incident": { "description": "this is des" }}', status: 400}
    allow_any_instance_of(Itil::Integrations::Pagerdutyv3Handler).to receive(:make_rest_call).and_return(failure_response_from_pd)
    Itil::Integrations::Pagerdutyv3Handler.new(pd_webhook_payload, Account.current, @installed_application).notify()
    @integrated_resources = Integrations::IntegratedResource.find_by(remote_integratable_id: pd_webhook_payload["event"]["id"])
    @linked_ticket = Helpdesk::Ticket.find(@integrated_resources.local_integratable_id) if @integrated_resources && @integrated_resources.local_integratable_id
  end

  def create_pd_ticket_and_link_in_fs(pd_webhook_payload = @trigger_event)
    allow_any_instance_of(Itil::Integrations::Pagerdutyv3Handler).to receive(:make_rest_call).and_return(@response_from_pd)
    Itil::Integrations::Pagerdutyv3Handler.new(pd_webhook_payload, Account.current, @installed_application).notify()
    @integrated_resources = Integrations::IntegratedResource.find_by(remote_integratable_id: pd_webhook_payload["event"]["data"]["id"])
    @linked_ticket = Helpdesk::Ticket.find(@integrated_resources.local_integratable_id) if @integrated_resources && @integrated_resources.local_integratable_id
  end
end
