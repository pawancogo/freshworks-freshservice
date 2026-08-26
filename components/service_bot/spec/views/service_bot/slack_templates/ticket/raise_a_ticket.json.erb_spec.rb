# frozen_string_literal: true
require 'spec_helper'
describe 'raise_a_ticket.json.erb' do
  it 'renders raise a ticket template' do
    expected_output = {
      "text": 'Raise a Ticket',
      "blocks": [
        {
          "type": 'actions',
          "elements": [
            {
              "type": 'button',
              "text": {
                "type": 'plain_text',
                "text": 'Raise a Ticket',
                "emoji": true
              },
              "value": '{"action_id":1,"group_id":1,"parent_thread_id":1,"trace_id":1,"query_text":"printer issues","is_helpful":false,"conversation_id":null,"channel_unique_id":null}',
              "action_id": '1'
            }
          ]
        }
      ]
    }.with_indifferent_access
    template_params = {action_id: 1, group_id: 1, parent_thread_id:1 , trace_id: 1, query_text: 'printer issues'}
    expect(SlackBlockKitBuilder.render(params: template_params, template: :raise_a_ticket)).to eq(expected_output)
  end
end
