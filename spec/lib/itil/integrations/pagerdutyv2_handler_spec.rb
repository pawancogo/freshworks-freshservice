# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Itil::Integrations::Pagerdutyv2Handler do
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
    user_config = {account: 'dev-freshservicedev', service_key: 'dummytoken', service_name: 'ghost'}
    @user_creds = Integrations::UserCredential.add_or_update(@installed_application, Account.current.agents.first, user_config)
    @response_from_pd = { text: '{"incident": { "description": "this is des"}, "user": { "email": "sample@freshservice.com"}}', status: 200}
    @app_config = { account: 'dev-freshservicedev'}
    allow_any_instance_of(Itil::Integrations::Pagerdutyv2Handler).to receive(:get_installed_app_data).and_return(@installed_application)
    allow_any_instance_of(Itil::Integrations::Pagerdutyv2Handler).to receive(:get_installed_app_credentials).and_return(@app_config)
    allow_any_instance_of(Itil::Integrations::Pagerdutyv2Handler).to receive(:get_api_token).and_return('dummytoken')
    allow_any_instance_of(Itil::Integrations::Pagerdutyv2Handler).to receive(:make_rest_call).and_return(@response_from_pd)
  end

  it "should create Freservice ticket properly with PagerDuty v2 payload" do
    incident_id = Faker::Lorem.characters(number: 10)
    incident_trigger = {
      "event" => "incident.trigger",
      "log_entries" => [
        {
          "id" => Faker::Lorem.characters(number: 16),
          "type" => "trigger_log_entry",
          "summary" => "Triggered through the API.",
          "self" => "https://api.pagerduty.com/log_entries/R61W4ZBP690BRLBACSPSBG2BHY",
          "html_url" => "https://sandeep.pagerduty.com/incidents/Q38KMHFLVHF41T/log_entries/R61W4ZBP690BRLBACSPSBG2BHY",
          "created_at" => "2023-07-13T10:48:46Z",
          "agent" => {
            "id" => "PJMXJO3",
            "type" => "generic_events_api_inbound_integration_reference",
            "summary" => "Freshservice",
            "self" => "https://api.pagerduty.com/services/PBT0CMK/integrations/PJMXJO3",
            "html_url" => "https://sandeep.pagerduty.com/services/PBT0CMK/integrations/PJMXJO3"
          },
          "channel" => {
            "type" => "api",
            "service_key" => "bdb3a66d421c4f94ab3b9fa9d2fcb645",
            "description" => "[Phish Alert] Impressed with Your LinkedIn",
            "subject" => "Incident Subject",
            "incident_key" => "c257f4a586984cd3bb060fe81b44443c",
            "details" => nil
          },
          "incident" => {
            "id" => incident_id,
            "type" => "incident_reference",
            "summary" => "[#5458] Live call from: +15802333535",
            "self" => "https://api.pagerduty.com/incidents/Q0ZR5231CHDXA1",
            "html_url" => "https://sandeep.pagerduty.com/incidents/Q0ZR5231CHDXA1"
          }
        }
      ],
      "incident" => {
        "incident_number" => 6567,
        "title" => "[Phish Alert] Impressed with Your LinkedIn",
        "description" => "[Phish Alert] Impressed with Your LinkedIn",
        "created_at" => "2023-07-13T10:48:46Z",
        "updated_at" => "2023-07-13T10:48:46Z",
        "status" => "triggered",
        "assignments" => [
          {
          "at" => "2023-07-13T10:48:46Z",
          "assignee" => {
            "id" => "PRZ9722",
            "type" => "user_reference",
            "summary" => "Shannon Schultz",
            "self" => "https://api.pagerduty.com/users/PRZ9722",
            "html_url" => "https://audaxgroup.pagerduty.com/users/PRZ9722"
          }
          }
        ],
        "id" => incident_id,
        "assignments" => [
          {
            "at" => "2023-07-13T11:08:21Z",
            "assignee" => {
              "id" => "PW6O4OX",
              "type" => "user_reference",
              "summary" => "Dee Cady-Christman",
              "self" => "https://api.pagerduty.com/users/PW6O4OX",
              "html_url" => "https://sandeep.pagerduty.com/users/PW6O4OX"
            }
          }
        ]
      }
    }
    create_pd_ticket_and_link_in_fs(incident_trigger)
    expect(@integrated_resources.nil?).to be(false), "Integrated resource entry is nil"
  end

  it "should not create a new ticket when ticket is already created in Freshservice" do
    incident_id = Faker::Lorem.characters(number: 10)
    ticket_obj  = create_ticket
    incident_trigger_with_workflow = {
      "event" => "incident.trigger",
      "log_entries" => [
        {
          "id" => Faker::Lorem.characters(number: 16),
          "type" => "trigger_log_entry",
          "summary" => "Triggered through the API.",
          "self" => "https://api.pagerduty.com/log_entries/R61W4ZBP690BRLBACSPSBG2BHY",
          "html_url" => "https://audaxgroup.pagerduty.com/incidents/Q38KMHFLVHF41T/log_entries/R61W4ZBP690BRLBACSPSBG2BHY",
          "created_at" => "2023-07-13T10:48:46Z",
          "agent" => {
            "id" => "PJMXJO3",
            "type" => "generic_events_api_inbound_integration_reference",
            "summary" => "Freshservice",
            "self" => "https://api.pagerduty.com/services/PBT0CMK/integrations/PJMXJO3",
            "html_url" => "https://audaxgroup.pagerduty.com/services/PBT0CMK/integrations/PJMXJO3"
          },
          "channel" => {
            "type" => "api",
            "service_key" => "bdb3a66d421c4f94ab3b9fa9d2fcb645",
            "description" => "[Phish Alert] Impressed with Your LinkedIn",
            "subject" => "Incident Subject",
            "incident_key" => "c257f4a586984cd3bb060fe81b44443c",
            "details" => nil,
            "client_url" => "https://#{current_account.full_domain}/helpdesk/tickets/#{ticket_obj.display_id}",
          },
          "incident" => {
            "id" => incident_id,
            "type" => "incident_reference",
            "summary" => "[#5458] Live call from: +15802333535",
            "self" => "https://api.pagerduty.com/incidents/Q0ZR5231CHDXA1",
            "html_url" => "https://stridebank.pagerduty.com/incidents/Q0ZR5231CHDXA1"
          }
        }
      ],
      "incident" => {
        "incident_number" => 6567,
        "title" => "[Phish Alert] Impressed with Your LinkedIn",
        "description" => "[Phish Alert] Impressed with Your LinkedIn",
        "created_at" => "2023-07-13T10:48:46Z",
        "updated_at" => "2023-07-13T10:48:46Z",
        "status" => "triggered",
        "id" => incident_id,
        "assignments" => [
          {
            "at" => "2023-07-13T11:08:21Z",
            "assignee" => {
              "id" => "PW6O4OX",
              "type" => "user_reference",
              "summary" => "Dee Cady-Christman",
              "self" => "https://api.pagerduty.com/users/PW6O4OX",
              "html_url" => "https://stridebank.pagerduty.com/users/PW6O4OX"
            }
          }
        ]
      }
    }
    create_pd_ticket_and_link_in_fs(incident_trigger_with_workflow)
    expect(@integrated_resources.nil?).to be(false), "Integrated resource entry is nil"
    expect(@integrated_resources.local_integratable_id).to be(ticket_obj.id), "Pagerduty payload triggered created duplicate ticket in FS."
  end

  it "should add a note in Freshservice ticket when note is added in pagerduty incident" do
    incident_id = Faker::Lorem.characters(number: 10)
    incident_trigger = {
      "event" => "incident.trigger",
      "log_entries" => [
        {
          "id" => Faker::Lorem.characters(number: 16),
          "type" => "trigger_log_entry",
          "summary" => "Triggered through the API.",
          "self" => "https://api.pagerduty.com/log_entries/R61W4ZBP690BRLBACSPSBG2BHY",
          "html_url" => "https://sandeep.pagerduty.com/incidents/Q38KMHFLVHF41T/log_entries/R61W4ZBP690BRLBACSPSBG2BHY",
          "created_at" => "2023-07-13T10:48:46Z",
          "agent" => {
            "id" => "PJMXJO3",
            "type" => "generic_events_api_inbound_integration_reference",
            "summary" => "Freshservice",
            "self" => "https://api.pagerduty.com/services/PBT0CMK/integrations/PJMXJO3",
            "html_url" => "https://sandeep.pagerduty.com/services/PBT0CMK/integrations/PJMXJO3"
          },
          "channel" => {
            "type" => "api",
            "service_key" => "bdb3a66d421c4f94ab3b9fa9d2fcb645",
            "description" => "[Phish Alert] Impressed with Your LinkedIn",
            "subject" => "Incident Subject",
            "incident_key" => "c257f4a586984cd3bb060fe81b44443c",
            "details" => nil
          },
          "incident" => {
            "id" => incident_id,
            "type" => "incident_reference",
            "summary" => "[#5458] Live call from: +15802333535",
            "self" => "https://api.pagerduty.com/incidents/Q0ZR5231CHDXA1",
            "html_url" => "https://sandeep.pagerduty.com/incidents/Q0ZR5231CHDXA1"
          }
        }
      ],
      "incident" => {
        "incident_number" => 6567,
        "title" => "[Phish Alert] Impressed with Your LinkedIn",
        "description" => "[Phish Alert] Impressed with Your LinkedIn",
        "created_at" => "2023-07-13T10:48:46Z",
        "updated_at" => "2023-07-13T10:48:46Z",
        "status" => "triggered",
        "assignments" => [
          {
            "at" => "2023-07-13T10:48:46Z",
            "assignee" => {
              "id" => "PRZ9722",
              "type" => "user_reference",
              "summary" => "Shannon Schultz",
              "self" => "https://api.pagerduty.com/users/PRZ9722",
              "html_url" => "https://audaxgroup.pagerduty.com/users/PRZ9722"
            }
          }
        ],
        "id" => incident_id,
        "assignments" => [
          {
            "at" => "2023-07-13T11:08:21Z",
            "assignee" => {
              "id" => "PW6O4OX",
              "type" => "user_reference",
              "summary" => "Dee Cady-Christman",
              "self" => "https://api.pagerduty.com/users/PW6O4OX",
              "html_url" => "https://sandeep.pagerduty.com/users/PW6O4OX"
            }
          }
        ]
      }
    }
    create_pd_ticket_and_link_in_fs(incident_trigger)
    incident_note = {
      "event" => "incident.annotate",
      "log_entries" => [
        {
          "id" => "R62VRGXHY5D5F3XY33Y147QN9B",
          "type" => "annotate_log_entry",
          "summary" => "Note added by Eric Masengarb.",
          "self" => "https://api.pagerduty.com/log_entries/R62VRGXHY5D5F3XY33Y147QN9B",
          "html_url" => nil,
          "created_at" => "2023-07-13T20:05:13-05:00",
          "agent" => {
            "id" => "PDN66XS",
            "type" => "user_reference",
            "summary" => "Eric Masengarb",
            "self" => "https://api.pagerduty.com/users/PDN66XS",
            "html_url" => "https://sendiks.pagerduty.com/users/PDN66XS"
          },
          "channel" => {
            "type" => "note",
            "summary" => "Resolution note: The incident \"Message from Unknown sender at 1822\" has been resolved.",
            "content" => "Resolution note: The incident \"Message from Unknown sender at 1822\" has been resolved.",
            "subject" => "Incident Subject",
            "details" => "Incident Description",
            "details_omitted" => false,
            "body_omitted" => false
          },
          "incident" => {
            "id" => incident_id,
            "type" => "incident_reference",
            "summary" => "[#3730] Message from Unknown sender at 1822",
            "self" => "https://api.pagerduty.com/incidents/Q0I8SK73QKCKL4",
            "html_url" => "https://sendiks.pagerduty.com/incidents/Q0I8SK73QKCKL4"
          }
        }
      ],
      "incident" => {
        "assignments" => [
          {
            "at" => "2023-07-14T01:04:10Z",
            "assignee" => {
              "id" => "PDN66XS",
              "type" => "user_reference",
              "summary" => "Eric Masengarb",
              "self" => "https://api.pagerduty.com/users/PDN66XS",
              "html_url" => "https://sendiks.pagerduty.com/users/PDN66XS"
            }
          }
        ],
        "id" => incident_id,
        "type" => "incident",
        "summary" => "[#3730] Message from Unknown sender at 1822",
        "self" => "https://api.pagerduty.com/incidents/Q0I8SK73QKCKL4",
        "html_url" => "https://sendiks.pagerduty.com/incidents/Q0I8SK73QKCKL4",
        "alerts" => []
      },
      "created_on" => "2023-07-14T01:05:13Z"
    }
    Itil::Integrations::Pagerdutyv2Handler.new(incident_note, Account.current, @installed_application).notify()
    expect(@linked_ticket.notes.count).to eq(2)
  end

  it "should create ticket even if there are no assignees" do
    incident_id = Faker::Lorem.characters(number: 10)
    incident_trigger_with_no_assignees = {
      "event" => "incident.trigger",
      "log_entries" => [
        {
          "id" => Faker::Lorem.characters(number: 16),
          "type" => "trigger_log_entry",
          "summary" => "Triggered through the API.",
          "self" => "https://api.pagerduty.com/log_entries/R61W4ZBP690BRLBACSPSBG2BHY",
          "html_url" => "https://sandeep.pagerduty.com/incidents/Q38KMHFLVHF41T/log_entries/R61W4ZBP690BRLBACSPSBG2BHY",
          "created_at" => "2023-07-13T10:48:46Z",
          "agent" => {
            "id" => "PJMXJO3",
            "type" => "user_reference",
            "summary" => "Freshservice",
            "self" => "https://api.pagerduty.com/services/PBT0CMK/integrations/PJMXJO3",
            "html_url" => "https://sandeep.pagerduty.com/services/PBT0CMK/integrations/PJMXJO3"
          },
          "channel" => {
            "type" => "api",
            "service_key" => "bdb3a66d421c4f94ab3b9fa9d2fcb645",
            "description" => "[Phish Alert] Impressed with Your LinkedIn",
            "details" => "Incident Description",
            "subject" => "Incident Subject",
            "incident_key" => "c257f4a586984cd3bb060fe81b44443c",
            "details" => nil
          },
          "incident" => {
            "id" => incident_id,
            "type" => "incident_reference",
            "summary" => "[#5458] Live call from: +15802333535",
            "self" => "https://api.pagerduty.com/incidents/Q0ZR5231CHDXA1",
            "html_url" => "https://sandeep.pagerduty.com/incidents/Q0ZR5231CHDXA1"
          }
        }
      ],
      "incident" => {
        "title" => "[Phish Alert] Impressed with Your LinkedIn",
        "description" => "[Phish Alert] Impressed with Your LinkedIn",
        "status" => "triggered",
        "id" => incident_id,
        "assignments" => [ ]
      }
    }
    create_pd_ticket_and_link_in_fs(incident_trigger_with_no_assignees)
    expect(@integrated_resources.nil?).to be(false), "Integrated resource entry is nil"
  end

  it "should not link ticket with pager duty incident if corresponding ticket is not found" do
    ticket_obj = create_ticket
    fake_display_id = ticket_obj.display_id + 3
    incident_id = Faker::Lorem.characters(number: 10)
    incident_trigger_with_workflow = {
      "event" => "incident.trigger",
      "log_entries" => [
        {
          "id" => Faker::Lorem.characters(number: 16),
          "type" => "trigger_log_entry",
          "summary" => "Triggered through the API.",
          "self" => "https://api.pagerduty.com/log_entries/R61W4ZBP690BRLBACSPSBG2BHY",
          "html_url" => "https://audaxgroup.pagerduty.com/incidents/Q38KMHFLVHF41T/log_entries/R61W4ZBP690BRLBACSPSBG2BHY",
          "created_at" => "2023-07-13T10:48:46Z",
          "agent" => {
            "id" => "PJMXJO3",
            "type" => "generic_events_api_inbound_integration_reference",
            "summary" => "Freshservice",
            "self" => "https://api.pagerduty.com/services/PBT0CMK/integrations/PJMXJO3",
            "html_url" => "https://audaxgroup.pagerduty.com/services/PBT0CMK/integrations/PJMXJO3"
          },
          "channel" => {
            "type" => "api",
            "service_key" => "bdb3a66d421c4f94ab3b9fa9d2fcb645",
            "description" => "[Phish Alert] Impressed with Your LinkedIn",
            "incident_key" => "c257f4a586984cd3bb060fe81b44443c",
            "details" => nil,
            "subject" => "Incident Subject",
            "client_url" => "https://#{current_account.full_domain}/helpdesk/tickets/#{fake_display_id}",
          },
          "incident" => {
            "id" => incident_id,
            "type" => "incident_reference",
            "summary" => "[#5458] Live call from: +15802333535",
            "self" => "https://api.pagerduty.com/incidents/Q0ZR5231CHDXA1",
            "html_url" => "https://stridebank.pagerduty.com/incidents/Q0ZR5231CHDXA1"
          }
        }
      ],
      "incident" => {
        "incident_number" => 6567,
        "title" => "[Phish Alert] Impressed with Your LinkedIn",
        "description" => "[Phish Alert] Impressed with Your LinkedIn",
        "created_at" => "2023-07-13T10:48:46Z",
        "updated_at" => "2023-07-13T10:48:46Z",
        "status" => "triggered",
        "id" => incident_id,
        "assignments" => [
          {
            "at" => "2023-07-13T11:08:21Z",
            "assignee" => {
              "id" => "PW6O4OX",
              "type" => "user_reference",
              "summary" => "Dee Cady-Christman",
              "self" => "https://api.pagerduty.com/users/PW6O4OX",
              "html_url" => "https://stridebank.pagerduty.com/users/PW6O4OX"
            }
          }
        ]
      }
    }
    create_pd_ticket_and_link_in_fs(incident_trigger_with_workflow)
    expect(@integrated_resources.nil?).to be(true), "Integrated resource entry is nil"
  end

  it "should create ticket even when there are no user references in pagerduty payload" do
    incident_id = Faker::Lorem.characters(number: 10)
    incident_trigger_with_no_users = {
      "event" => "incident.trigger",
      "log_entries" => [
        {
          "id" => Faker::Lorem.characters(number: 16),
          "type" => "trigger_log_entry",
          "summary" => "Triggered through the API.",
          "self" => "https://api.pagerduty.com/log_entries/R61W4ZBP690BRLBACSPSBG2BHY",
          "html_url" => "https://sandeep.pagerduty.com/incidents/Q38KMHFLVHF41T/log_entries/R61W4ZBP690BRLBACSPSBG2BHY",
          "created_at" => "2023-07-13T10:48:46Z",
          "channel" => {
            "type" => "api",
            "service_key" => "bdb3a66d421c4f94ab3b9fa9d2fcb645",
            "description" => "[Phish Alert] Impressed with Your LinkedIn",
            "incident_key" => "c257f4a586984cd3bb060fe81b44443c",
            "details" => nil,
            "subject" => "Incident Subject",
          },
          "incident" => {
            "id" => incident_id,
            "type" => "incident_reference",
            "summary" => "[#5458] Live call from: +15802333535",
            "self" => "https://api.pagerduty.com/incidents/Q0ZR5231CHDXA1",
            "html_url" => "https://sandeep.pagerduty.com/incidents/Q0ZR5231CHDXA1"
          }
        }
      ],
      "incident" => {
        "title" => "[Phish Alert] Impressed with Your LinkedIn",
        "description" => "[Phish Alert] Impressed with Your LinkedIn",
        "status" => "triggered",
        "id" => incident_id,
        "assignments" => [
          {
            "at" => "2023-07-13T11:08:21Z",
            "assignee" => {
              "id" => "PW6O4OX",
              "type" => "user_reference",
              "summary" => "Dee Cady-Christman",
              "self" => "https://api.pagerduty.com/users/PW6O4OX",
              "html_url" => "https://stridebank.pagerduty.com/users/PW6O4OX"
            }
          }
        ]
      }
    }
    create_pd_ticket_and_link_in_fs(incident_trigger_with_no_users)
    expect(@integrated_resources.nil?).to be(false), "Integrated resource entry is nil"
  end

  it "should not create ticket when the PagerDuty payload is not proper" do
    incident_id = Faker::Lorem.characters(number: 10)
    invalid_incident_trigger_payload = {
      "event" => "incident.trigger",
      "log_entries" => [
        {
          "id" => Faker::Lorem.characters(number: 16),
          "type" => "trigger_log_entry",
          "summary" => "Triggered through the API.",
          "self" => "https://api.pagerduty.com/log_entries/R61W4ZBP690BRLBACSPSBG2BHY",
          "html_url" => "https://sandeep.pagerduty.com/incidents/Q38KMHFLVHF41T/log_entries/R61W4ZBP690BRLBACSPSBG2BHY",
          "created_at" => "2023-07-13T10:48:46Z",
          "channel" => {
            "type" => "api",
            "service_key" => "bdb3a66d421c4f94ab3b9fa9d2fcb645",
            "description" => "[Phish Alert] Impressed with Your LinkedIn",
            "incident_key" => "c257f4a586984cd3bb060fe81b44443c",
            "details" => nil,
            "subject" => "Incident Subject",
          },
          "incident" => {
            "id" => incident_id,
            "type" => "incident_reference",
            "summary" => "[#5458] Live call from: +15802333535",
            "self" => "https://api.pagerduty.com/incidents/Q0ZR5231CHDXA1",
            "html_url" => "https://sandeep.pagerduty.com/incidents/Q0ZR5231CHDXA1"
          }
        }
      ],
      "incident" => {
        "title" => "[Phish Alert] Impressed with Your LinkedIn",
        "description" => "[Phish Alert] Impressed with Your LinkedIn",
        "status" => "triggered",
        "id" => incident_id,
        "assignments" => [ ]
      }
    }
    try_to_create_ticket_without_user(invalid_incident_trigger_payload)
    expect(@integrated_resources.nil?).to be(false), "Integrated resource entry is nil"
  end

  def try_to_create_ticket_without_user(pd_webhook_payload)
    failure_response_from_pd = { text: '{"incident": { "description": "this is des" }}', status: 400}
    allow_any_instance_of(Itil::Integrations::Pagerdutyv2Handler).to receive(:make_rest_call).and_return(failure_response_from_pd)
    Itil::Integrations::Pagerdutyv2Handler.new(pd_webhook_payload, Account.current, @installed_application).notify()
    @integrated_resources = Integrations::IntegratedResource.find_by(remote_integratable_id: pd_webhook_payload["incident"]["id"])
    @linked_ticket = Helpdesk::Ticket.find(@integrated_resources.local_integratable_id) if @integrated_resources && @integrated_resources.local_integratable_id
  end

  def create_pd_ticket_and_link_in_fs(pd_webhook_payload)
    allow_any_instance_of(Itil::Integrations::Pagerdutyv2Handler).to receive(:make_rest_call).and_return(@response_from_pd)
    Itil::Integrations::Pagerdutyv2Handler.new(pd_webhook_payload, Account.current, @installed_application).notify()
    @integrated_resources = Integrations::IntegratedResource.find_by(remote_integratable_id: pd_webhook_payload["incident"]["id"])
    @linked_ticket = Helpdesk::Ticket.find(@integrated_resources.local_integratable_id) if @integrated_resources && @integrated_resources.local_integratable_id
 end
end
