# frozen_string_literal: true
require 'spec_helper'

def service_request_ticket_double
  default_params = {
    url_protocol: 'https',
    account: double('Account', full_domain: 'test-domain.com'),
    display_id: 2,
    human_display_id: 'SR-2',
    portal_host: 'localhost.freshgenie.com'
  }
  double('Ticket', default_params)
end

describe 'sr_ticket_collaboration.json.erb' do
  it 'renders service request ticket collaboration template' do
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
          "text": '<https://localhost.freshgenie.com/a/tickets/2|**[#SR-2]** >'
        }
      },
      {
        "type": 'section',
        "text": {
            "type": 'mrkdwn',
            "text": '**Test SR ticket for collab**'
        }
      },
      {
        "type": 'section',
        "text": {
          "type": 'mrkdwn',
          "text": 'Test SR ticket for collab description'
        }
      },
      {
        "type": 'context',
        "elements": [
        {
          "type": 'mrkdwn',
          "text": '*:joystick: Status*: Open'
        },
        {
          "type": 'mrkdwn',
          "text": '*:hourglass_flowing_sand: Priority*: Low'
        },
        {
          "type": 'mrkdwn',
          "text": '*:moneybag: Total Cost*: $ 100.00'
        },
        {
          "type": 'mrkdwn',
          "text": '*:busts_in_silhouette: Request for*: @Test.user'
        }
        ]
      },
     {
        "type": 'section',
        "text": {
          "type": 'mrkdwn',
          "text": '**Requested items (1)**'
        },
        "accessory": {
          "type": 'button',
          "text": {
            "type": 'plain_text',
            "text": 'View all',
            "emoji": true
          },
          "value": '{"ticket_id":2}',
          "action_id": 'FS_SERVICE_BOT_SLACK_OPEN_REQUESTED_ITEMS_MODAL'
        }
      },
      {
      "type": 'divider'
      },
      {
        "type": 'context',
        "elements": [
        {
          "type": 'image',
          "image_url": 'https://test-domain.com/assets/cdn-ignored/sprites/service-catalog/services-default.png',
          "alt_text": 'image'
        },
        {
          "type": 'mrkdwn',
          "text": "*Test Software* \n Quantity: 1 | Cost: $ 100.00"
        }
        ]
      },
      {
        "type": 'section',
        "text": {
          "type": 'mrkdwn',
          "text": "**:clipboard: Other details\t:paperclip: Attachments (1)**"
        },
        "accessory": {
          "type": 'button',
          "text": {
            "type": 'plain_text',
            "text": 'View all',
            "emoji": true
          },
        "value": "{\"ticket_id\":2}",
        "action_id": 'FS_SERVICE_BOT_SLACK_SR_OPEN_OTHER_DETAILS_MODAL'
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
          "text": 'custom_text'
          },
        {
          "type": 'mrkdwn',
          "text": ': value1'
        }
       ]
      }
      ]
    }
    service_request_hash = {subject: 'Test SR ticket for collab', description: 'Test SR ticket for collab description', status:{name: 'Open'}, priority: {name: 'Low'}, total_cost: '$ 100.00', requested_items_count: 1, icon_url: 'https://test-domain.com/assets/cdn-ignored/sprites/service-catalog/services-default.png', requested_catalog_item: {service_item_name: 'Test Software', quantity: 1, price: '$ 100.00', custom_fields: [{label: 'custom_text', value: 'value1'}]}}
    template_params = {initiator: 'Test User', ticket: service_request_ticket_double, view_all_fields_size: 1, service_request: service_request_hash, user_handle: '@Test.user', attachments_size: 1}
    expect(SlackBlockKitBuilder.render(params: template_params, template: :sr_ticket_collaboration).deep_symbolize_keys).to eq(expected_output)
  end
end
