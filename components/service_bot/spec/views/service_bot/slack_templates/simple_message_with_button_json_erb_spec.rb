# frozen_string_literal: true
require 'spec_helper'

def output_with_button
  { text: 'simple message', blocks: [{ type: 'divider' }, { type: 'section', text: { type: 'mrkdwn', text: 'simple message' } }, { type: 'actions', elements: [{ type: 'button', text: { type: 'plain_text', text: 'button', emoji: true }, value: '{"trace_id":"trace_id","conversation_id":null,"query_text":"query_text","group_id":null,"parent_thread_id":null,"channel_unique_id":null}', action_id: nil }] }] }
end

def output_without_button
  { text: 'simple message', blocks: [{ type: 'section', text: { type: 'mrkdwn', text: 'simple message' }}, { type: 'actions', elements: [{ type: 'button', text: { type: 'plain_text', text: 'button', emoji: true}, value: '{"trace_id":"trace_id","conversation_id":null,"query_text":"query_text","group_id":null,"parent_thread_id":null,"channel_unique_id":null}', action_id: nil}]}]}
end

def output_without_divider
  { text: 'simple message', blocks: [{ type: 'section', text: { type: 'mrkdwn', text: 'simple message' } }] }
end

describe 'simple_message_with_button.json.erb' do
  context 'when divider and button both are present' do
    it 'renders template' do
      template_params = { message: 'simple message', show_divider: true, show_button: true, button_name: 'button', trace_id: 'trace_id', query_text: 'query_text' }
      expect(SlackBlockKitBuilder.render(params: template_params, template: :simple_message_with_button).deep_symbolize_keys).to eq(output_with_button)
    end
  end

  context 'when only button is present' do
    it 'renders template' do
      template_params = { message: 'simple message', button_name: 'button', show_button: true, trace_id: 'trace_id', query_text: 'query_text' }
      expect(SlackBlockKitBuilder.render(params: template_params, template: :simple_message_with_button).deep_symbolize_keys).to eq(output_without_button)
    end
  end

  context 'when only divider and button both are not present' do
    it 'renders template' do
      template_params = { message: 'simple message', trace_id: 'trace_id', query_text: 'query_text' }
      expect(SlackBlockKitBuilder.render(params: template_params, template: :simple_message_with_button).deep_symbolize_keys).to eq(output_without_divider)
    end
  end
end
