# frozen_string_literal: true
require 'spec_helper'

def incident_ticket_double
  default_params = {
    subject: 'Test Incident ticket for collab',
    description: 'Test Incident ticket for collab description',
    status_name: 'Open',
    priority_name: 'Low',
    responder_name: 'Agent 1',
    url_protocol: 'https',
    account: double('Account', full_domain: 'test-domain.com'),
    display_id: 1,
    human_display_id: 'INC-1',
    portal_host: 'localhost.freshgenie.com'
  }
  double('Ticket', default_params)
end

describe 'incident_ticket_collaboration.json.erb' do
  it 'renders incident ticket collaboration template' do
      expected_output = {
        "blocks": [
          {
            "type": 'section',
            "text": {
              "type": 'mrkdwn',
              "text": '**Test User** initiated a new conversation on this ticket'
            }
          },
          {
            "type": 'divider'
          },
          {
            "type": 'section',
            "text": {
              "type": 'mrkdwn',
              "text": '<https://localhost.freshgenie.com/a/tickets/1|**[#INC-1]** >'
            }
          },
          {
            "type": 'section',
            "text": {
              "type": 'mrkdwn',
              "text": '**Test Incident ticket for collab**'
            }
          },
          {
            "type": 'section',
            "text": {
              "type": 'mrkdwn',
              "text": 'Test Incident ticket for collab description'
            }
          },
          {
            "type": 'section',
            "text": {
              "type": 'mrkdwn',
              "text": "**📋 Properties\t:paperclip: Attachments (1)**"
            },
            "accessory": {
              "type": 'button',
              "text": {
                "type": 'plain_text',
                "text": 'View all',
                "emoji": true
              },
              "value": "{\"ticket_id\":1}",
              "action_id": 'FS_SERVICE_BOT_SLACK_INCIDENT_OPEN_OTHER_DETAILS_MODAL'
            }
          },
          {
            "type": 'divider'
          },
          {
            "type": 'section',
            "fields": [
              {
                "type": 'mrkdwn',
                "text": 'Status'
              },
              {
                "type": 'mrkdwn',
                "text": ': Open'
              }
            ]
          },
          {
            "type": 'section',
            "fields": [
              {
                "type": 'mrkdwn',
                "text": 'Priority'
              },
              {
                "type": 'mrkdwn',
                "text": ': Low'
              }
            ]
          },
          {
            "type": 'section',
            "fields": [
              {
                "type": 'mrkdwn',
                "text": 'Due By'
              },
              {
                "type": 'mrkdwn',
                "text": ': Wed, 10 May at 4:25 PM'
              }
            ]
          },
          {
            "type": 'section',
            "fields": [
              {
                "type": 'mrkdwn',
                "text": 'Assigned to'
              },
              {
                "type": 'mrkdwn',
                "text": ': Agent 1'
              }
            ]
          }
        ]
      }
      template_params = {initiator: 'Test User', ticket: incident_ticket_double, due_by: 'Wed, 10 May at 4:25 PM', view_all_fields_size: 1, attachments_size: 1}
      expect(SlackBlockKitBuilder.render(params: template_params, template: :incident_ticket_collaboration).deep_symbolize_keys).to eq(expected_output)
    end
end
