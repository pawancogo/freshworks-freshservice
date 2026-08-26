# frozen_string_literal: true

require 'spec_helper'

def gchat_sr_simple_message_expected_output
  {
    cards: [
      {
        card: {
          sections: [
            {
              widgets: [
                {
                  decoratedText: {
                    text: 'Your request has been placed successfully',
                    wrapText: true
                  }
                }
              ]
            }
          ]
        }
      }
    ]
  }
end

def gchat_sr_simple_message_expected_output_with_context_switch
  {
    cards: [
      {
        card: {
          sections: [
            {
              widgets: [
                {
                  decoratedText: {
                    text: '<font color=\'#0000FF\'></font> re: <font color=\'#0000FF\'></font> Sample, continuing the conversation from *time travelers* about this: *new query*',
                    wrapText: true
                  }
                }
              ]
            },
            {
              widgets: [
                {
                  decoratedText: {
                    text: 'Your request has been placed successfully',
                    wrapText: true
                  }
                }
              ]
            }
          ]
        }
      }
    ]
  }
end

RSpec.describe 'gchat_sr_simple_message.json.erb', type: :view do
  context 'when context switch message is not present' do
    it 'renders template without context switch message' do
      template_params = { message: 'Your request has been placed successfully', context_switch_message: nil }.with_indifferent_access
      expect(SlackBlockKitBuilder.render(params: template_params, template: :gchat_sr_simple_message).deep_symbolize_keys).to eq(gchat_sr_simple_message_expected_output)
    end
  end

  context 'when context switch message is present' do
    before do
      allow(I18n).to receive(:t).with('integrations.service_bot.gchat.articles_context_switch_message_first').and_return('re:')
    end

    it 'renders template with context switch message' do
      template_params = { message: 'Your request has been placed successfully', context_switch_message: 'Sample, continuing the conversation from *time travelers* about this: *new query*' }.with_indifferent_access
      expect(SlackBlockKitBuilder.render(params: template_params, template: :gchat_sr_simple_message).deep_symbolize_keys).to eq(gchat_sr_simple_message_expected_output_with_context_switch)
    end
  end
end
