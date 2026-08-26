# frozen_string_literal: true
require 'spec_helper'
describe 'msteams_ticket_confirmation_thread.json.erb' do

  def expected_template_with_status
    { 'type' => 'ADAPTIVE_CARD', 'card_info' => { '$schema' => 'http://adaptivecards.io/schemas/adaptive-card.json', 'body' => [{ 'items' => [{ 'text' => '[[#INC_12] - subject](http://localhost.freshservice-dev.com/support/tickets/12)', 'type' => 'TextBlock', 'weight' => 'Bolder', 'wrap' => true }], 'type' => 'Container' }, { 'items' => [{ 'maxLines' => 2, 'size' => 'Medium', 'text' => '**🕹️ Status:** OPEN', 'type' => 'TextBlock' }], 'separator' => true, 'type' => 'Container' }], 'msteams' => { 'width' => 'Full' }, 'type' => 'AdaptiveCard', 'version' => '1.2' } }
  end

  def expected_template_with_due_by
    { 'type' => 'ADAPTIVE_CARD', 'card_info' => { '$schema' => 'http://adaptivecards.io/schemas/adaptive-card.json', 'body' => [{ 'items' => [{ 'text' => '[[#INC_12] - subject](http://localhost.freshservice-dev.com/support/tickets/12)', 'type' => 'TextBlock', 'weight' => 'Bolder', 'wrap' => true }], 'type' => 'Container' }, { 'items' => [{ 'maxLines' => 2, 'size' => 'Medium', 'text' => '**⏰ Due by:** {{DATE(2023-10-10T10:00:00+00:00, SHORT)}} at {{TIME(2023-10-10T10:00:00+00:00)}}', 'type' => 'TextBlock' }], 'separator' => true, 'type' => 'Container' }], 'msteams' => { 'width' => 'Full' }, 'type' => 'AdaptiveCard', 'version' => '1.2' } }
  end

  def expected_template_with_due_by_and_status
    { 'type' => 'ADAPTIVE_CARD', 'card_info' => { '$schema' => 'http://adaptivecards.io/schemas/adaptive-card.json', 'body' => [{ 'items' => [{ 'text' => '[[#INC_12] - subject](http://localhost.freshservice-dev.com/support/tickets/12)', 'type' => 'TextBlock', 'weight' => 'Bolder', 'wrap' => true }], 'type' => 'Container' }, { 'items' => [{ 'maxLines' => 2, 'size' => 'Medium', 'text' => '**🕹️ Status:** OPEN', 'type' => 'TextBlock' }, { 'maxLines' => 2, 'size' => 'Medium', 'text' => '**⏰ Due by:** {{DATE(2023-10-10T10:00:00+00:00, SHORT)}} at {{TIME(2023-10-10T10:00:00+00:00)}}', 'type' => 'TextBlock' }], 'separator' => true, 'type' => 'Container' }], 'msteams' => { 'width' => 'Full' }, 'type' => 'AdaptiveCard', 'version' => '1.2' } }
  end

  it 'when only status is present' do
    params = { human_display_id: 'INC_12', subject: 'subject', ticket_link: 'http://localhost.freshservice-dev.com/support/tickets/12', status: 'OPEN' }
    expect(SlackBlockKitBuilder.render(params: params, template: :msteams_ticket_confirmation_thread)).to eq(expected_template_with_status)
  end

  it 'when only due_by is present' do
    params = { human_display_id: 'INC_12', subject: 'subject', ticket_link: 'http://localhost.freshservice-dev.com/support/tickets/12', due_by: DateTime.parse('2023-10-10T10:00:00Z') }
    expect(SlackBlockKitBuilder.render(params: params, template: :msteams_ticket_confirmation_thread)).to eq(expected_template_with_due_by)
  end

  it 'when due_by and status both are present' do
    params = { human_display_id: 'INC_12', subject: 'subject', ticket_link: 'http://localhost.freshservice-dev.com/support/tickets/12', status: 'OPEN', due_by: DateTime.parse('2023-10-10T10:00:00Z') }
    expect(SlackBlockKitBuilder.render(params: params, template: :msteams_ticket_confirmation_thread)).to eq(expected_template_with_due_by_and_status)
  end
end
