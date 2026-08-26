# frozen_string_literal: true
require 'spec_helper'

def sr_partial_form_expected_output
  { blocks: [{ type: 'section', text: { type: 'mrkdwn', text: 'I am unable to proceed with your request completely. But don’t worry, I have filled in the available details already. Kindly provide additional information to continue.' } }, { type: 'actions', elements: [{ type: 'button', text: { type: 'plain_text', text: 'Add details', emoji: true }, value: '{"display_id":1,"field_value_map":{"employee_first_name":"Surya","employee_last_name":"G","job_title":"Manager"},"freddy_feedback":"place_request_partial_form"}', action_id: 'FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_OPEN_IN_DM_CONTINUE' }] }] }

end

def sr_partial_form_expected_output_with_context_switch
  { blocks: [{ type: 'section', text: { type: 'mrkdwn', text: 'Sample, continuing the conversation from *time travelers* about this: *new query*' } }, { type: 'section', text: { type: 'mrkdwn', text: 'I am unable to proceed with your request completely. But don’t worry, I have filled in the available details already. Kindly provide additional information to continue.' } }, { type: 'actions', elements: [{ type: 'button', text: { type: 'plain_text', text: 'Add details', emoji: true }, value: '{"display_id":1,"field_value_map":{"employee_first_name":"Surya","employee_last_name":"G","job_title":"Manager"},"freddy_feedback":"place_request_partial_form"}', action_id: 'FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_OPEN_IN_DM_CONTINUE' }] }] }

end

def sr_complex_form_expected_response
  { blocks: [{ type: 'section', text: { type: 'mrkdwn', text: 'Sample, continuing the conversation from *time travelers* about this: *new query*' } }, { type: 'section', text: { type: 'mrkdwn', text: 'I am unable to proceed with your request completely. But don’t worry, I have filled in the available details already. Kindly provide additional information to continue.' } }, { type: 'actions', elements: [{ type: 'button', text: { type: 'plain_text', text: 'Open portal :arrow_upper_right:  ', emoji: true }, url: 'https://localhost.freshservice-dev.com/catalog/items/1?trace_id=12345&conversation_id=1234' }] }] }
end

describe 'sr_partial_form_fill.json.erb' do
  context 'when context switch message is not present' do
    it 'renders template without context switch message' do
      template_params = { 'freddy_feedback' => 'place_request_partial_form', 'item_name' => 'Sample', 'display_id' => 1, 'field_value_map' => { 'employee_first_name' => 'Surya', 'employee_last_name' => 'G', 'job_title' => 'Manager' }, 'item_url' => 'https://localhost.freshservice-dev.com/catalog/items/1', 'complex' => false, 'button_label' => 'Add details', 'display_message' => 'I am unable to proceed with your request completely. But don’t worry, I have filled in the available details already. Kindly provide additional information to continue.', 'context_switch_message' => nil, 'scope' => 'DM' }.with_indifferent_access
      expect(SlackBlockKitBuilder.render(params: template_params, template: :sr_partial_form_fill).deep_symbolize_keys).to eq(sr_partial_form_expected_output)
    end
  end

  context 'when context switch message is present' do
    it 'renders template with context switch message' do
      template_params = { 'freddy_feedback' => 'place_request_partial_form', 'item_name' => 'Sample', 'display_id' => 1, 'field_value_map' => { 'employee_first_name' => 'Surya', 'employee_last_name' => 'G', 'job_title' => 'Manager' }, 'item_url' => 'https://localhost.freshservice-dev.com/catalog/items/1', 'complex' => false, 'button_label' => 'Add details', 'display_message' => 'I am unable to proceed with your request completely. But don’t worry, I have filled in the available details already. Kindly provide additional information to continue.', 'context_switch_message' => 'Sample, continuing the conversation from *time travelers* about this: *new query*', 'scope' => 'DM' }.with_indifferent_access
      expect(SlackBlockKitBuilder.render(params: template_params, template: :sr_partial_form_fill).deep_symbolize_keys).to eq(sr_partial_form_expected_output_with_context_switch)
    end
  end

  context 'when catalog item type is complex' do
    it 'renders complex form template with button to go to support portal' do
      template_params = { 'freddy_feedback' => 'browse_service_catalog_clicked', 'item_name' => 'Sample', 'display_id' => 1, 'field_value_map' => { 'employee_first_name' => 'Surya', 'employee_last_name' => 'G', 'job_title' => 'Manager' }, 'item_url' => 'https://localhost.freshservice-dev.com/catalog/items/1?trace_id=12345&conversation_id=1234', 'complex' => true, 'button_label' => 'Add details', 'display_message' => 'I am unable to proceed with your request completely. But don’t worry, I have filled in the available details already. Kindly provide additional information to continue.', 'context_switch_message' => 'Sample, continuing the conversation from *time travelers* about this: *new query*', 'scope' => 'DM' }.with_indifferent_access
      expect(SlackBlockKitBuilder.render(params: template_params, template: :sr_partial_form_fill).deep_symbolize_keys).to eq(sr_complex_form_expected_response)
    end
  end
end
