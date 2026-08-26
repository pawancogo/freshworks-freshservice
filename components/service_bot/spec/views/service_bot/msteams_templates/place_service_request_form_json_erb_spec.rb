# frozen_string_literal: true
require 'spec_helper'
describe 'place_service_request_form.json.erb' do

  def expected_template
    {:type => 'AdaptiveCard', :body => [{type: 'Container', items: [{type: 'ColumnSet', columns: [{type: 'Column', width: '70', items: [{type: 'TextBlock', text: 'test_sr_item', size: 'Large', wrap: true, weight: 'Bolder'}, {type: 'TextBlock', text: 'test_sr_item', wrap: true}], verticalContentAlignment: 'Center'}, {type: 'Column', width: 30, items: [{type: 'Image', url: 'https://google.com', horizontalAlignment: 'Right', backgroundImage: {verticalAlignment: 'Center'}}]}], bleed: true, horizontalAlignment: 'Center'}]}, {type: 'Container', items: [{type: 'TextBlock', text: '💰 $699.87', size: 'Small', spacing: 'Small', wrap: true, isSubtle: true}, {type: 'TextBlock', text: 'Approximately available in 11 hours', size: 'Small', spacing: 'Small', wrap: true, isSubtle: true}]}, {type: 'Container', items: [{type: 'ActionSet', actions: [{type: 'Action.Submit', title: 'Continue', data: {msteams: {type: 'task/fetch'}, display_id: 49, trace_id: '1@123', conversation_id: '1', action_id: 'FS_SERVICE_BOT_MSTEAMS_OPEN_REQUESTED_ITEMS_FORM_CONTINUE_IN_DM', ext_conversation_id: nil, ext_conversation_type: nil}}]}]}], :$schema => 'http://adaptivecards.io/schemas/adaptive-card.json', :version => '1.2'}.with_indifferent_access
  end

  def params
    { item: { name: 'test_sr_item', display_id: 49, currency_symbol: '$', cost: '699.87', short_description: 'test_sr_item', icon_url: 'https://google.com', delivery_time: 11, open_in_portal: nil }, trace_id: '1@123', conversation_id: '1', scope: 'DM', portal_url: 'https://localhost.freshservice-dev.com/support/catalog/items/50?trace_id=1@123&advice_type=service_item_suggest' }
  end

  it 'renders place request form' do
    expect(SlackBlockKitBuilder.render(params: params, template: :place_service_request_form)).to eq(expected_template)
  end
end
