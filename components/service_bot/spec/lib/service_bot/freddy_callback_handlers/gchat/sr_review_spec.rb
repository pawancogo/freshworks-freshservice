# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::SrReview, type: :controller do
  include Catalog::ItemHelper

  def create_catalog_item_with_custom_fields
    category = create_service_category
    new_item = create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
    item_fields = [:custom_text, :custom_dropdown].map { |type| get_field({ type: type }) }
    new_item.fields = item_fields
    new_item.save
    new_item
  end

  def new_params(item, scope: 'DM')
    {
      channel_context: {
        user_email: 'user@example.com',
        account_id: 3432,
        request_id: '84c74a78-1cd9-400c-ab8d-32b5ffecba89',
        portal_id: 1000009755,
        fs_request_id: 'de1fa083-b104-4a3d-8824-d8b083d5b851',
        user_id: 1000128284,
        event_type: 'message_received',
        scope: scope,
        channel_type: 'GCHAT',
        channel_id: 7839866231326600499,
        markdown_text: 'I have printer issues'
      },
      responses: [{
        intent_type: 'review_service_request',
        nlu_intent: 'service_items',
        intent_meta: {
          service_item_id: item.id,
          status: :INVALID,
          fields: [
            { name: 'employee_first_name', value: 'Surya' },
            { name: 'employee_last_name', value: 'G' },
            { name: 'job_title', value: 'Manager' }
          ]
        }
      }],
      id: 'gchat',
      context_switch_message: nil
    }.with_indifferent_access
  end

  describe '#call' do
    context 'when validation succeeds' do
      context 'when scope is DM' do
        it 'calls Private handler' do
          @agent.make_current
          item = create_catalog_item_with_custom_fields
          params = new_params(item, scope: 'DM')
          allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: params).and_return(
            double('Validator', valid?: true, valid_label_field_values: [
              { name: 'sample', value: 'test', label: 'Sample' },
              { name: 'sample1', value: 'test', label: 'Sample1' }
            ])
          )
          expect(ServiceBot::FreddyCallbackHandlers::Gchat::SrReviewIntent::PrivateHandler)
            .to receive(:new).with(params: params).and_return(double('PrivateHandler', call: 'success'))
          expect(described_class.new(params: params).call).to eq('success')
        end
      end

      context 'when scope is GROUP and item is public' do
        it 'calls Public handler' do
          @agent.make_current
          item = create_catalog_item_with_custom_fields
          allow(item).to receive(:private_item?).and_return(false)
          allow(Account.current).to receive_message_chain(:catalog_items, :find_by).and_return(item)
          params = new_params(item, scope: 'GROUP')
          allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: params).and_return(
            double('Validator', valid?: true, valid_label_field_values: [])
          )
          expect(ServiceBot::FreddyCallbackHandlers::Gchat::SrReviewIntent::PublicHandler)
            .to receive(:new).with(params: params).and_return(double('PublicHandler', call: 'success'))
          described_class.new(params: params).call
        end
      end

      context 'when scope is GROUP and item is private' do
        it 'calls Private handler so the user is moved to the DM context-switch flow immediately' do
          @agent.make_current
          item = create_catalog_item_with_custom_fields
          allow(item).to receive(:private_item?).and_return(true)
          allow(Account.current).to receive_message_chain(:catalog_items, :find_by).and_return(item)
          params = new_params(item, scope: 'GROUP')
          allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: params).and_return(
            double('Validator', valid?: true, valid_label_field_values: [])
          )
          expect(ServiceBot::FreddyCallbackHandlers::Gchat::SrReviewIntent::PrivateHandler)
            .to receive(:new).with(params: params).and_return(double('PrivateHandler', call: 'success'))
          expect(described_class.new(params: params).call).to eq('success')
        end
      end
    end

    describe '#item (private)' do
      it 'looks up catalog item by service_item_id from responses intent_meta' do
        @agent.make_current
        item = create_catalog_item_with_custom_fields
        allow(Account.current).to receive_message_chain(:catalog_items, :find_by).with(id: item.id).and_return(item)
        params = new_params(item)
        handler = described_class.new(params: params)
        expect(handler.send(:item)).to eq(item)
      end

      it 'is memoized' do
        @agent.make_current
        item = create_catalog_item_with_custom_fields
        allow(Account.current).to receive_message_chain(:catalog_items, :find_by).and_return(item)
        handler = described_class.new(params: new_params(item))
        first = handler.send(:item)
        second = handler.send(:item)
        expect(first).to equal(second)
      end
    end

    context 'when validation fails' do
      it 'sends feedback and calls SrPartialFormFill with params_with_form_fill_status' do
        @agent.make_current
        item = create_catalog_item_with_custom_fields
        params = new_params(item)
        allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: params).and_return(double('Validator', valid?: false))
        allow(ServiceBot::Freddy::Feedback::ValidationFailure).to receive(:new).with(trace_id: nil, params: params).and_return(double('Feedback', call: 'success'))
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFill).to receive(:new) do |args|
          expect(args[:params][:responses].first[:intent_meta][:status]).to eq(:INVALID)
        end.and_return(double('PartialFormFill', call: 'success'))
        described_class.new(params: params).call
      end
    end
  end

  describe 'routing when scope is neither DM nor GROUP' do
    context 'when validation succeeds' do
      it 'calls Private handler when the catalog item is private' do
        @agent.make_current
        item = create_catalog_item_with_custom_fields
        allow(item).to receive(:private_item?).and_return(true)
        allow(Account.current).to receive_message_chain(:catalog_items, :find_by).and_return(item)
        params = new_params(item, scope: 'OTHER')
        allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: params).and_return(
          double('Validator', valid?: true, valid_label_field_values: [])
        )
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::SrReviewIntent::PrivateHandler)
          .to receive(:new).with(params: params).and_return(double('PrivateHandler', call: 'success'))
        expect(described_class.new(params: params).call).to eq('success')
      end

      it 'calls Public handler when the catalog item is not private' do
        @agent.make_current
        item = create_catalog_item_with_custom_fields
        allow(item).to receive(:private_item?).and_return(false)
        allow(Account.current).to receive_message_chain(:catalog_items, :find_by).and_return(item)
        params = new_params(item, scope: 'OTHER')
        allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: params).and_return(
          double('Validator', valid?: true, valid_label_field_values: [])
        )
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::SrReviewIntent::PublicHandler)
          .to receive(:new).with(params: params).and_return(double('PublicHandler', call: 'success'))
        expect(described_class.new(params: params).call).to eq('success')
      end
    end
  end
end
