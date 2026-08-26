# frozen_string_literal: true

require 'spec_helper'

# rubocop:disable Cop/CopDisableFinder, Metrics/MethodLength -- large JSON fixture builders for template expectations
def gchat_sr_review_expected_output
  {
    cards: [
      {
        card: {
          sections: [
            {
              widgets: [
                {
                  decoratedText: {
                    text: 'Please check if I\'ve accurately documented everything for your request. Inform me of any necessary corrections.',
                    wrapText: true
                  }
                }
              ]
            },
            {
              widgets: [
                {
                  decoratedText: {
                    text: "<b>Sample</b>:\n test",
                    wrapText: true
                  }
                },
                {
                  decoratedText: {
                    text: "<b>Sample1</b>:\n test",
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

def gchat_sr_review_expected_output_with_context_switch
  {
    cards: [
      {
        card: {
          sections: [
            {
              widgets: [
                {
                  decoratedText: {
                    text: 'Sample, continuing the conversation from *time travelers* about this: *new query*',
                    wrapText: true
                  }
                }
              ]
            },
            {
              widgets: [
                {
                  decoratedText: {
                    text: 'Please check if I\'ve accurately documented everything for your request. Inform me of any necessary corrections.',
                    wrapText: true
                  }
                }
              ]
            },
            {
              widgets: [
                {
                  decoratedText: {
                    text: "<b>Sample</b>:\n test",
                    wrapText: true
                  }
                },
                {
                  decoratedText: {
                    text: "<b>Sample1</b>:\n test",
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

def gchat_sr_review_expected_output_no_fields
  {
    cards: [
      {
        card: {
          sections: [
            {
              widgets: [
                {
                  decoratedText: {
                    text: 'I\'ve placed a request for *Test Item*.',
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

RSpec.describe 'gchat_sr_review.json.erb', type: :view do
  context 'when has_fields is true and context switch message is not present' do
    it 'renders template with review message and label_value_map' do
      allow(ServiceBot::ViewHelper).to receive(:random_description).with(
        'integrations.service_bot.gchat.sr_review',
        item_name: 'Test Item'
      ).and_return(
        'Please check if I\'ve accurately documented everything for your request. Inform me of any necessary corrections.'
      )
      base = {
        'label_value_map' => [
          { 'name' => 'sample', 'value' => 'test', 'label' => 'Sample' },
          { 'name' => 'sample1', 'value' => 'test', 'label' => 'Sample1' }
        ],
        'has_fields' => true,
        'item_name' => 'Test Item',
        'context_switch_message' => nil
      }.with_indifferent_access
      template_params = ServiceBot::FreddyCallbackHandlers::Gchat::SrReviewIntent::RenderedTemplateParams.build(base)
      expect(SlackBlockKitBuilder.render(params: template_params, template: :gchat_sr_review).deep_symbolize_keys)
        .to eq(gchat_sr_review_expected_output)
    end
  end

  context 'when has_fields is true and context switch message is present' do
    it 'renders template with context switch message, review message and label_value_map' do
      allow(ServiceBot::ViewHelper).to receive(:random_description).with(
        'integrations.service_bot.gchat.sr_review',
        item_name: 'Test Item'
      ).and_return(
        'Please check if I\'ve accurately documented everything for your request. Inform me of any necessary corrections.'
      )
      base = {
        'label_value_map' => [
          { 'name' => 'sample', 'value' => 'test', 'label' => 'Sample' },
          { 'name' => 'sample1', 'value' => 'test', 'label' => 'Sample1' }
        ],
        'has_fields' => true,
        'item_name' => 'Test Item',
        'context_switch_message' => 'Sample, continuing the conversation from *time travelers* about this: *new query*'
      }.with_indifferent_access
      template_params = ServiceBot::FreddyCallbackHandlers::Gchat::SrReviewIntent::RenderedTemplateParams.build(base)
      expect(SlackBlockKitBuilder.render(params: template_params, template: :gchat_sr_review).deep_symbolize_keys)
        .to eq(gchat_sr_review_expected_output_with_context_switch)
    end
  end

  context 'when has_fields is false' do
    it 'renders template with sr_confirmation only' do
      allow(I18n).to receive(:t).with('integrations.service_bot.gchat.sr_confirmation', item_name: 'Test Item')
        .and_return('I\'ve placed a request for *Test Item*.')
      base = {
        'label_value_map' => [],
        'has_fields' => false,
        'item_name' => 'Test Item',
        'context_switch_message' => nil
      }.with_indifferent_access
      template_params = ServiceBot::FreddyCallbackHandlers::Gchat::SrReviewIntent::RenderedTemplateParams.build(base)
      expect(SlackBlockKitBuilder.render(params: template_params, template: :gchat_sr_review).deep_symbolize_keys)
        .to eq(gchat_sr_review_expected_output_no_fields)
    end
  end
end
# rubocop:enable Cop/CopDisableFinder, Metrics/MethodLength
