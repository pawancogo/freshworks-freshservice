# frozen_string_literal: true
require 'spec_helper'
describe 'teams_sr_partial_form_fill.json.erb' do

  def sr_complex_form_expected_response
    { 'type' => 'ADAPTIVE_CARD', 'card_info' => { 'type' => 'AdaptiveCard', '$schema' => 'http://adaptivecards.io/schemas/adaptive-card.json', 'version' => '1.2', 'msteams' => { 'width' => 'Full' }, 'body' => [{ 'type' => 'Container', 'items' => [{ 'type' => 'TextBlock', 'text' => 'Sample, continuing the conversation from *time travelers* about this: *new query*', 'wrap' => true}]}, { 'type' => 'Container', 'items' => [{ 'type' => 'TextBlock', 'text' => 'I am unable to proceed with your request completely. But don’t worry, I have filled in the available details already. Kindly provide additional information to continue.', 'wrap' => true}, { 'type' => 'ActionSet', 'actions' => [{ 'type' => 'Action.OpenUrl', 'title' => 'Open portal ↗️ ', 'url' => 'https://localhost.freshservice-dev.com/catalog/items/1?trace_id=12345&conversation_id=1234' }]}]}]}}
  end

  context 'when catalog item type is complex' do
    it 'renders complex form template with button to go to support portal' do
      template_params = { 'item_name' => 'Sample', 'display_id' => 1, 'field_value_map' => { 'employee_first_name' => 'Surya', 'employee_last_name' => 'G', 'job_title' => 'Manager' }, 'item_url' => 'https://localhost.freshservice-dev.com/catalog/items/1?trace_id=12345&conversation_id=1234', 'complex' => true, 'button_label' => 'Add details', 'display_message' => 'I am unable to proceed with your request completely. But don’t worry, I have filled in the available details already. Kindly provide additional information to continue.', 'context_switch_message' => 'Sample, continuing the conversation from *time travelers* about this: *new query*', 'scope' => 'DM' }.with_indifferent_access
      expect(SlackBlockKitBuilder.render(params: template_params, template: :teams_sr_partial_form_fill)).to eq(sr_complex_form_expected_response)
    end
  end
end
