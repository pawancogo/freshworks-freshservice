# frozen_string_literal: true
require 'spec_helper'

def sr_simple_message_expected_output
  { text: 'Your request has been placed successfully', blocks: [{ type: 'section', text: { type: 'mrkdwn', text: 'Your request has been placed successfully' } }] }
end

def sr_simple_message_expected_output_with_context_switch
  { text: 'Your request has been placed successfully', blocks: [{ type: 'section', text: { type: 'mrkdwn', text: 'Sample, continuing the conversation from *time travelers* about this: *new query*' } }, { type: 'section', text: { type: 'mrkdwn', text: 'Your request has been placed successfully' } }] }
end

describe 'sr_simple_message.json.erb' do
  context 'when context switch message is not present' do
    it 'renders template without context switch message' do
      template_params = { message: 'Your request has been placed successfully', context_switch_message: nil }.with_indifferent_access
      expect(SlackBlockKitBuilder.render(params: template_params, template: :sr_simple_message).deep_symbolize_keys).to eq(sr_simple_message_expected_output)
    end
  end

  context 'when context switch message is present' do
    it 'renders template with context switch message' do
      template_params = { message: 'Your request has been placed successfully', context_switch_message: 'Sample, continuing the conversation from *time travelers* about this: *new query*' }.with_indifferent_access
      expect(SlackBlockKitBuilder.render(params: template_params, template: :sr_simple_message).deep_symbolize_keys).to eq(sr_simple_message_expected_output_with_context_switch)
    end
  end
end
