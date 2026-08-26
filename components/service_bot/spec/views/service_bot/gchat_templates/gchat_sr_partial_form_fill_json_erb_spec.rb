# frozen_string_literal: true

require 'spec_helper'

# rubocop:disable Cop/CopDisableFinder, Metrics/MethodLength -- large JSON fixture builders for template expectations
def gchat_sr_partial_form_expected_output
  {
    cards: [
      {
        card: {
          sections: [
            {
              widgets: [
                {
                  decoratedText: {
                    text: 'I am unable to proceed with your request completely. But don\'t worry, I have filled in the available details already. Kindly provide additional information to continue.',
                    wrapText: true
                  }
                }
              ]
            },
            {
              widgets: [
                {
                  buttonList: {
                    buttons: [
                      {
                        text: 'Add details ↗️',
                        onClick: {
                          openLink: {
                            url: 'https://localhost.freshservice-dev.com/catalog/items/1'
                          }
                        }
                      }
                    ]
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

def gchat_sr_partial_form_expected_output_with_context_switch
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
                    text: 'I am unable to proceed with your request completely. But don\'t worry, I have filled in the available details already. Kindly provide additional information to continue.',
                    wrapText: true
                  }
                }
              ]
            },
            {
              widgets: [
                {
                  buttonList: {
                    buttons: [
                      {
                        text: 'Add details ↗️',
                        onClick: {
                          openLink: {
                            url: 'https://localhost.freshservice-dev.com/catalog/items/1'
                          }
                        }
                      }
                    ]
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

def gchat_sr_complex_form_expected_output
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
                    text: 'I am unable to proceed with your request completely. But don\'t worry, I have filled in the available details already. Kindly provide additional information to continue.',
                    wrapText: true
                  }
                }
              ]
            },
            {
              widgets: [
                {
                  buttonList: {
                    buttons: [
                      {
                        text: 'Add details ↗️',
                        onClick: {
                          openLink: {
                            url: 'https://localhost.freshservice-dev.com/catalog/items/1?trace_id=12345&conversation_id=1234'
                          }
                        }
                      }
                    ]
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

RSpec.describe 'gchat_sr_partial_form_fill.json.erb', type: :view do
  before do
    allow(I18n).to receive(:t).with('integrations.service_bot.gchat.enter_details').and_return('Add details')
  end

  let(:base_template_params) do
    {
      'freddy_feedback' => 'place_request_partial_form',
      'item_name' => 'Sample',
      'display_id' => 1,
      'field_value_map' => { 'employee_first_name' => 'Surya', 'employee_last_name' => 'G', 'job_title' => 'Manager' },
      'item_url' => 'https://localhost.freshservice-dev.com/catalog/items/1',
      'complex' => false,
      'button_label' => 'Add details',
      'display_message' => 'I am unable to proceed with your request completely. But don\'t worry, I have filled in the available details already. Kindly provide additional information to continue.',
      'scope' => 'DM'
    }.with_indifferent_access
  end

  context 'when context switch message is not present' do
    it 'renders template without context switch message' do
      template_params = base_template_params.merge('context_switch_message' => nil)
      expect(SlackBlockKitBuilder.render(params: template_params, template: :gchat_sr_partial_form_fill).deep_symbolize_keys).to eq(gchat_sr_partial_form_expected_output)
    end
  end

  context 'when context switch message is present' do
    it 'renders template with context switch message' do
      template_params = base_template_params.merge(
        'context_switch_message' => 'Sample, continuing the conversation from *time travelers* about this: *new query*'
      )
      expect(SlackBlockKitBuilder.render(params: template_params, template: :gchat_sr_partial_form_fill).deep_symbolize_keys).to eq(gchat_sr_partial_form_expected_output_with_context_switch)
    end
  end

  context 'when catalog item type is complex' do
    it 'renders complex form template with button to go to support portal' do
      template_params = base_template_params.merge(
        'freddy_feedback' => 'browse_service_catalog_clicked',
        'item_url' => 'https://localhost.freshservice-dev.com/catalog/items/1?trace_id=12345&conversation_id=1234',
        'complex' => true,
        'context_switch_message' => 'Sample, continuing the conversation from *time travelers* about this: *new query*'
      )
      expect(SlackBlockKitBuilder.render(params: template_params, template: :gchat_sr_partial_form_fill).deep_symbolize_keys).to eq(gchat_sr_complex_form_expected_output)
    end
  end
end
# rubocop:enable Cop/CopDisableFinder, Metrics/MethodLength
