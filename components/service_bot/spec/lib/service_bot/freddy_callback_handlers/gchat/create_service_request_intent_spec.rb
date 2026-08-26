# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::CreateServiceRequestIntent, type: :unit do
  def base_params(scope: 'DM')
    {
      conversation_id: 'a14cda08-37e5-488b-8617-ff890519a727',
      message_id: '24851e3d-c6a0-443d-a0c6-5a8939d4befa',
      query_text: 'need laptop',
      channel_context: {
        scope: scope,
        channel_type: 'GCHAT',
        channel_unique_id: 'gchat-ws',
        user_email: 'requester@example.com',
        account_id: 1,
        group_id: (scope == 'GROUP') ? '33000005005' : nil,
        event_type: 'message_received',
        channel_message_id: 'msg-1',
        channel_thread_id: nil
      },
      responses: [
        {
          intent_type: 'create_service_request',
          intent_meta: {
            service_item_id: 1,
            fields: [{ name: 'cf_text', value: 'ok' }],
            status: :VALID
          }
        }
      ]
    }.with_indifferent_access
  end

  describe '#call' do
    context 'when validation fails' do
      it 'delegates to SrPartialFormFill with INVALID merged into intent_meta' do
        allow_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:valid?).and_return(false)
        partial = instance_double(ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFill, call: nil)
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFill).to receive(:new) do |kwargs|
          inner = kwargs[:params]
          expect(inner[:responses].first[:intent_meta][:status]).to eq(:INVALID)
          partial
        end
        described_class.new(params: base_params).call
      end
    end

    context 'when validation and place order succeed' do
      before do
        @agent.make_current
        allow_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:item_fields_map).and_return({})
      end

      it 'notifies via ConfirmationMessagePrivateHandler in DM scope' do
        allow_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:valid?).and_return(true)
        ticket = double('Ticket', as_blueprint: {
          human_display_id: '42',
          ticket_link: 'https://example.com/t/42',
          subject: 'SR subject'
        })
        place_order = double('SrPlaceOrder', execute: true, ticket: ticket)
        allow(ServiceBot::Services::SrPlaceOrder).to receive(:new).with(
          hash_including(item: anything, payload: anything, channel: :gchat)
        ).and_return(place_order)

        item = double('CatalogItem', name: 'Catalog item', private_item?: false)
        allow_any_instance_of(described_class).to receive(:item).and_return(item)

        handler = instance_double(ServiceBot::FreddyCallbackHandlers::Gchat::CreateServiceRequest::ConfirmationMessagePrivateHandler, call: true)
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::CreateServiceRequest::ConfirmationMessagePrivateHandler).to receive(:new).with(
          hash_including(params: hash_including(:item_name, :ticket))
        ).and_return(handler)

        described_class.new(params: base_params(scope: 'DM')).call
        expect(handler).to have_received(:call)
      end

      it 'notifies via ConfirmationMessagePublicHandler in group scope for public item' do
        allow_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:valid?).and_return(true)
        ticket = double('Ticket', as_blueprint: {
          human_display_id: '43',
          ticket_link: 'https://example.com/t/43',
          subject: 'SR subject'
        })
        place_order = double('SrPlaceOrder', execute: true, ticket: ticket)
        allow(ServiceBot::Services::SrPlaceOrder).to receive(:new).and_return(place_order)

        item = double('CatalogItem', name: 'Public item', private_item?: false)
        allow_any_instance_of(described_class).to receive(:item).and_return(item)

        handler = instance_double(ServiceBot::FreddyCallbackHandlers::Gchat::CreateServiceRequest::ConfirmationMessagePublicHandler, call: true)
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::CreateServiceRequest::ConfirmationMessagePublicHandler).to receive(:new).with(
          hash_including(params: hash_including(:item_name, :ticket))
        ).and_return(handler)

        described_class.new(params: base_params(scope: 'GROUP')).call
        expect(handler).to have_received(:call)
      end
    end
  end

  describe '#item (private)' do
    it 'looks up catalog item by service_item_id from intent_meta' do
      @agent.make_current
      catalog_item = double('CatalogItem', id: 42, name: 'Laptop')
      catalog_scope = double('CatalogScope')
      allow(catalog_scope).to receive(:find_by).with(id: 42).and_return(catalog_item)
      allow(Account.current).to receive(:catalog_items).and_return(catalog_scope)

      params = base_params.tap { |p| p[:responses][0][:intent_meta][:service_item_id] = 42 }
      intent = described_class.new(params: params)
      expect(intent.send(:item)).to eq(catalog_item)
    end

    it 'returns nil when service_item_id does not match any catalog item' do
      @agent.make_current
      catalog_scope = double('CatalogScope')
      allow(catalog_scope).to receive(:find_by).with(id: 999).and_return(nil)
      allow(Account.current).to receive(:catalog_items).and_return(catalog_scope)

      params = base_params.tap { |p| p[:responses][0][:intent_meta][:service_item_id] = 999 }
      intent = described_class.new(params: params)
      expect(intent.send(:item)).to be_nil
    end
  end

  describe '#processed_fields (private)' do
    it 'maps non-date-time fields directly to output' do
      @agent.make_current
      field_def = double('FieldDef', service_field_type: :custom_text)
      item = double('CatalogItem', name: 'item', private_item?: false)
      allow_any_instance_of(described_class).to receive(:item).and_return(item)
      allow_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:item_fields_map).and_return(
        { 'cf_text' => field_def }
      )

      params = base_params.deep_merge(
        responses: [base_params[:responses][0].deep_merge(
          intent_meta: { service_item_id: 1, fields: [{ name: 'cf_text', value: 'hello' }] }
        )]
      )
      intent = described_class.new(params: params)
      result = intent.send(:processed_fields)
      expect(result[:cf_text]).to eq('hello')
    end

    it 'splits date-time fields into _date and _time keys' do
      @agent.make_current
      date_field_def = double('DateFieldDef', service_field_type: :custom_date_time)
      item = double('CatalogItem', name: 'item', private_item?: false)
      allow_any_instance_of(described_class).to receive(:item).and_return(item)
      allow_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:item_fields_map).and_return(
        { 'cf_delivery_date' => date_field_def }
      )

      params = base_params.deep_merge(
        responses: [base_params[:responses][0].deep_merge(
          intent_meta: {
            service_item_id: 1,
            fields: [{ name: 'cf_delivery_date', value: '2024-07-15T10:30:00+05:30' }]
          }
        )]
      )
      intent = described_class.new(params: params)
      result = intent.send(:processed_fields)
      expect(result[:cf_delivery_date_date]).to eq('2024-07-15')
      expect(result[:cf_delivery_date_time]).to match(/10:30/)
    end

    it 'skips fields not present in item_fields_map' do
      @agent.make_current
      allow_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:item_fields_map).and_return({})
      intent = described_class.new(params: base_params)
      result = intent.send(:processed_fields)
      expect(result).to be_empty
    end
  end

  context 'when validation passes but place_service_request fails' do
    it 'delegates to SrPartialFormFill with INVALID merged into intent_meta' do
      @agent.make_current
      allow_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:valid?).and_return(true)
      allow_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:item_fields_map).and_return({})
      place_order = double('SrPlaceOrder', execute: false, ticket: nil)
      allow(ServiceBot::Services::SrPlaceOrder).to receive(:new).with(
        hash_including(item: anything, payload: anything, channel: :gchat)
      ).and_return(place_order)

      item = double('CatalogItem', name: 'Catalog item', private_item?: false)
      allow_any_instance_of(described_class).to receive(:item).and_return(item)

      partial = instance_double(ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFill, call: nil)
      expect(ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFill).to receive(:new) do |kwargs|
        expect(kwargs[:params][:responses].first[:intent_meta][:status]).to eq(:INVALID)
        partial
      end

      described_class.new(params: base_params(scope: 'DM')).call
    end
  end

  context 'when validation and place order succeed in group scope with a private catalog item' do
    before do
      @agent.make_current
      allow_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:item_fields_map).and_return({})
    end

    it 'notifies via ConfirmationMessagePrivateHandler' do
      allow_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:valid?).and_return(true)
      ticket = double('Ticket', as_blueprint: {
        human_display_id: '44',
        ticket_link: 'https://example.com/t/44',
        subject: 'SR subject'
      })
      place_order = double('SrPlaceOrder', execute: true, ticket: ticket)
      allow(ServiceBot::Services::SrPlaceOrder).to receive(:new).with(
        hash_including(item: anything, payload: anything, channel: :gchat)
      ).and_return(place_order)

      item = double('CatalogItem', name: 'Private group item', private_item?: true)
      allow_any_instance_of(described_class).to receive(:item).and_return(item)

      handler = instance_double(ServiceBot::FreddyCallbackHandlers::Gchat::CreateServiceRequest::ConfirmationMessagePrivateHandler, call: true)
      expect(ServiceBot::FreddyCallbackHandlers::Gchat::CreateServiceRequest::ConfirmationMessagePrivateHandler).to receive(:new).with(
        hash_including(params: hash_including(:item_name, :ticket))
      ).and_return(handler)

      described_class.new(params: base_params(scope: 'GROUP')).call
      expect(handler).to have_received(:call)
    end
  end
end
