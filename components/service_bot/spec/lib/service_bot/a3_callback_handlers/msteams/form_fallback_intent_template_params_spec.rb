# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::TemplateParams, type: :unit do
  let(:item) do
    double(
      'catalog_item',
      id: 10,
      name: 'VPN Request',
      display_id: 'SR-10',
      catalog_item_url: 'https://example.test/items/10'
    )
  end

  let(:catalog_items_relation) { double('CatalogItemsRelation') }

  let(:account) do
    instance_double(Account, mee_agent_live_handover?: false, catalog_items: catalog_items_relation)
  end

  let(:params) do
    {
      product_ticket_id: 'conv-1',
      intent_params: {
        messages: [
          {
            message_content: { content: 'partial' },
            service_item_data: {
              catalog_id: 10,
              form_completion_type: 'COMPLEX',
              field_values: [
                { name: 'on', value: '2026-04-01T00:00:00Z' },
                { name: 'due', value: '2026-04-02T15:30:00Z' },
                { name: 'title', value: 'Hello' }
              ]
            }
          }
        ]
      },
      metadata: {
        channel_context: {
          channel_type: 'ms_teams',
          scope: 'GROUP',
          request_id: 'r1',
          conversation_id: 'c1',
          group_id: 'g9',
          message_id: 'm1'
        }
      }
    }.with_indifferent_access
  end

  let(:field_on) do
    double('field_on', service_field_type: :custom_date_time, date_only?: true, name: 'on')
  end
  let(:field_due) do
    double('field_due', service_field_type: :custom_date_time, date_only?: false, name: 'due')
  end
  let(:field_title) do
    double('field_title', service_field_type: :text, date_only?: false, name: 'title')
  end

  let(:validator) do
    instance_double(
      ServiceBot::ServiceRequestFieldValidator,
      valid_fields: [
        { name: 'on', value: '2026-04-01T00:00:00Z' },
        { name: 'due', value: '2026-04-02T15:30:00Z' },
        { name: 'title', value: 'Hello' }
      ],
      item_fields_map: {
        'on' => field_on,
        'due' => field_due,
        'title' => field_title
      }
    )
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(instance_double(User, id: 1))
    allow(catalog_items_relation).to receive(:find_by).with(id: 10).and_return(item)
    allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).and_return(validator)
  end

  describe '#call' do
    it 'builds template params with date-only and date-time field splits and item_url with conversation_id' do
      out = described_class.new(params: params).call

      expect(out[:item_name]).to eq('VPN Request')
      expect(out[:display_id]).to eq('SR-10')
      expect(out[:field_value_map]['on_date']).to eq('2026-04-01')
      expect(out[:field_value_map]['due_date']).to eq('2026-04-02')
      expect(out[:field_value_map]['due_time']).to eq('15:30')
      expect(out[:field_value_map]['title']).to eq('Hello')
      expect(out[:item_url]).to eq('https://example.test/items/10?conversation_id=c1')
    end

    it 'marks template params as non-complex when form_completion_type is not COMPLEX' do
      p = params.deep_dup
      p[:intent_params][:messages][0][:service_item_data][:form_completion_type] = 'SIMPLE'

      out = described_class.new(params: p).call
      expect(out[:complex]).to be false
    end

    it 'skips field map entries when the validator has no matching item field' do
      v = instance_double(
        ServiceBot::ServiceRequestFieldValidator,
        valid_fields: [{ name: 'ghost', value: 'x' }],
        item_fields_map: { 'ghost' => nil, 'on' => field_on }
      )
      allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).and_return(v)

      out = described_class.new(params: params).call
      expect(out[:field_value_map]).not_to have_key('ghost')
    end

    it 'uses enter_details button label when field_value_map is empty' do
      v = instance_double(
        ServiceBot::ServiceRequestFieldValidator,
        valid_fields: [],
        item_fields_map: {}
      )
      allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).and_return(v)
      allow(I18n).to receive(:t).and_call_original
      expect(I18n).to receive(:t).with('integrations.portal_template.enter_details').and_return('Enter')

      out = described_class.new(params: params).call
      expect(out[:button_label]).to eq('Enter')
    end

    context 'when live handover is enabled' do
      before do
        allow(account).to receive(:mee_agent_live_handover?).and_return(true)
        allow(Config).to receive(:agent_handover_links).and_return(
          double(config: { ms_teams: { live_help_url: 'https://help', video_link_text: 'Join' } })
        )
      end

      it 'includes video_call_link and room_name from config' do
        out = described_class.new(params: params).call
        expect(out[:video_call_link]).to eq('https://help')
        expect(out[:room_name]).to eq('Join')
      end

      it 'treats missing agent_handover_links as an empty config (safe dig)' do
        allow(Config).to receive(:agent_handover_links).and_return(nil)

        out = described_class.new(params: params).call
        expect(out[:video_call_link]).to be_nil
        expect(out[:room_name]).to be_nil
      end
    end
  end
end
