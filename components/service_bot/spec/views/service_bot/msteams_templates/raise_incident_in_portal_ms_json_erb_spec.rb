# frozen_string_literal: true
require 'spec_helper'
describe ' raise_incident_in_portal_ms.json.erb' do

  def expected_template
    { 'type' => 'AdaptiveCard', '$schema' => 'http://adaptivecards.io/schemas/adaptive-card.json', 'version' => '1.2', 'body' => [{ 'type' => 'Container', 'items' => [{ 'type' => 'TextBlock', 'text' => 'You can raise a request for the issue **"raise"** from the portal.', 'wrap' => true }] }, { 'type' => 'Container', 'items' => [{ 'type' => 'ActionSet', 'actions' => [{ 'type' => 'Action.OpenUrl', 'title' => 'Raise a ticket ↗️', 'url' => 'https://localhost.freshgenie.com/support/tickets/new?is_helpful=false&trace_id=abc1234' }] }] }] }
  end

  def params
    { url: 'https://localhost.freshgenie.com/support/tickets/new?is_helpful=false&trace_id=abc1234', query_text: 'raise' }
  end

  it 'renders complex form' do
    expect(SlackBlockKitBuilder.render(params: params, template: :raise_incident_in_portal_ms)).to eq(expected_template)
  end
end
