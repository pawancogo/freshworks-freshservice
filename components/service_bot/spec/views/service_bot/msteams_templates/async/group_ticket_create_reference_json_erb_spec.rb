# frozen_string_literal: true
require 'spec_helper'
describe 'group_ticket_create_reference.json.erb' do

  def expected_template
    { 'type' => 'ADAPTIVE_CARD', 'card_info' => { 'type' => 'AdaptiveCard', 'body' => [{ 'type' => 'Container', 'items' => [{ 'type' => 'TextBlock', 'text' => 'Here is the ticket for your reference - [[SR-2815]](https://localhost.freshgenie.com/support/tickets/2815)', 'wrap' => true }] }, { 'type' => 'Container', 'items' => [{ 'type' => 'TextBlock', 'text' => 'You can go to the servicebot app to see the details', 'wrap' => true }] }, { 'type' => 'Container', 'items' => [{ 'type' => 'ActionSet', 'actions' => [{ 'type' => 'Action.OpenUrl', 'title' => 'Go to app', 'url' => 'https://teams.microsoft.com/l/entity/28:56624ab3-bf9c-468d-85bc-0abd492e783a/personal?conversationType=chat' }] }] }], '$schema' => 'http://adaptivecards.io/schemas/adaptive-card.json', 'version' => '1.2', 'msteams' => { 'width' => 'Full' } } }.with_indifferent_access
  end

  def params
    { message: 'Here is the ticket for your reference - [[SR-2815]](https://localhost.freshgenie.com/support/tickets/2815)', message_tab_url: 'https://teams.microsoft.com/l/entity/28:56624ab3-bf9c-468d-85bc-0abd492e783a/personal?conversationType=chat' }
  end

  it 'renders ticket create reference card' do
    expect(SlackBlockKitBuilder.render(params: params, template: :group_ticket_create_reference)).to eq(expected_template)
  end
end
