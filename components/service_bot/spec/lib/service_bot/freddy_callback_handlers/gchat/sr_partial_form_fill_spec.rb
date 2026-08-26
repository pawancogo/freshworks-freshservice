# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFill, type: :controller do
  def params(item, scope, intent_type: 'create_service_request_partial_form')
    ActionController::Parameters.new({
                                       channel_context: {
                                         user_email: 'user@example.com',
                                         account_id: 34322,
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
                                         intent_type: intent_type,
                                         nlu_intent: 'service_items',
                                         intent_meta: {
                                           service_item_id: item.id,
                                           fields: [
                                             { name: 'employee_first_name', value: 'Surya' },
                                             { name: 'end_date', value: '2023-07-03T14:50:59+05:30' }
                                           ]
                                         }
                                       }],
                                       id: 'gchat'
                                     })
  end

  def item_double(complex: false, private_item: false)
    double('Item',
           name: 'Sample',
           id: 1,
           display_id: 1,
           catalog_item_url: 'https://localhost/catalog/items/1',
           va_complex_form?: complex,
           private_item?: private_item)
  end

  describe '#call' do
    context 'when item is present' do
      context 'when scope is DM' do
        it 'calls private handler' do
          @agent.make_current
          item = item_double
          allow(Account.current).to receive_message_chain(:catalog_items, :find_by).and_return(item)
          expect(ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFillIntent::PrivateHandler)
            .to receive(:new).with(params: params(item, 'DM')).and_return(double('PrivateHandler', call: 'success'))
          described_class.new(params: params(item, 'DM')).call
        end
      end

      context 'when scope is GROUP and intent type is create_service_request_partial_form' do
        it 'calls public handler' do
          @agent.make_current
          item = item_double
          allow(Account.current).to receive_message_chain(:catalog_items, :find_by).and_return(item)
          expect(ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFillIntent::PublicHandler)
            .to receive(:new).with(params: params(item, 'GROUP')).and_return(double('PublicHandler', call: 'success'))
          described_class.new(params: params(item, 'GROUP')).call
        end
      end

      context 'when scope is GROUP and intent type is create_service_request_complex_form' do
        context 'when item is public' do
          it 'calls public handler' do
            @agent.make_current
            item = item_double(private_item: false)
            allow(Account.current).to receive_message_chain(:catalog_items, :find_by).and_return(item)
            request_params = params(item, 'GROUP', intent_type: 'create_service_request_complex_form')
            expect(ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFillIntent::PublicHandler)
              .to receive(:new).with(params: request_params).and_return(double('PublicHandler', call: 'success'))
            described_class.new(params: request_params).call
          end
        end

        context 'when item is private' do
          it 'calls public handler' do
            @agent.make_current
            item = item_double(private_item: true)
            allow(Account.current).to receive_message_chain(:catalog_items, :find_by).and_return(item)
            request_params = params(item, 'GROUP', intent_type: 'create_service_request_complex_form')
            expect(ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFillIntent::PublicHandler)
              .to receive(:new).with(params: request_params).and_return(double('PublicHandler', call: 'success'))
            described_class.new(params: request_params).call
          end
        end
      end
    end

    context 'when item is not present' do
      it 'calls UnknownIntent with item_not_found message' do
        @agent.make_current
        payload = params(item_double, 'DM')
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::UnknownIntent).to receive(:new).with(
          params: hash_including(message: I18n.t('answer_bot.templates.item_not_found'), hide_feedback_buttons: true)
        ).and_return(double('UnknownIntent', call: 'success'))
        allow(Account.current).to receive_message_chain(:catalog_items, :find_by).and_return(nil)
        described_class.new(params: payload).call
      end
    end
  end

  describe '#create_service_request_complex_form? (private)' do
    it 'returns true when intent_type is create_service_request_complex_form' do
      @agent.make_current
      item = item_double
      p = params(item, 'DM', intent_type: 'create_service_request_complex_form')
      handler = described_class.new(params: p)
      expect(handler.send(:create_service_request_complex_form?)).to be true
    end

    it 'returns false when intent_type is something else' do
      @agent.make_current
      item = item_double
      p = params(item, 'DM', intent_type: 'create_service_request_partial_form')
      handler = described_class.new(params: p)
      expect(handler.send(:create_service_request_complex_form?)).to be false
    end
  end

  describe 'routing when scope is neither DM nor GROUP' do
    context 'when intent is create_service_request_partial_form' do
      it 'calls private handler via !create_service_request_complex_form? path' do
        @agent.make_current
        item = item_double
        allow(Account.current).to receive_message_chain(:catalog_items, :find_by).and_return(item)
        request_params = params(item, 'OTHER', intent_type: 'create_service_request_partial_form')
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFillIntent::PrivateHandler)
          .to receive(:new).with(params: request_params).and_return(double('PrivateHandler', call: 'success'))
        described_class.new(params: request_params).call
      end
    end

    context 'when intent is create_service_request_complex_form' do
      it 'calls public handler when the item is public' do
        @agent.make_current
        item = item_double(private_item: false)
        allow(Account.current).to receive_message_chain(:catalog_items, :find_by).and_return(item)
        request_params = params(item, 'OTHER', intent_type: 'create_service_request_complex_form')
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFillIntent::PublicHandler)
          .to receive(:new).with(params: request_params).and_return(double('PublicHandler', call: 'success'))
        described_class.new(params: request_params).call
      end

      it 'calls private handler when the item is private' do
        @agent.make_current
        item = item_double(private_item: true)
        allow(Account.current).to receive_message_chain(:catalog_items, :find_by).and_return(item)
        request_params = params(item, 'OTHER', intent_type: 'create_service_request_complex_form')
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFillIntent::PrivateHandler)
          .to receive(:new).with(params: request_params).and_return(double('PrivateHandler', call: 'success'))
        described_class.new(params: request_params).call
      end
    end
  end

  describe '#item (private)' do
    it 'memoizes the catalog item lookup' do
      @agent.make_current
      item = item_double
      catalog_scope = double('CatalogScope')
      allow(catalog_scope).to receive(:find_by).with(id: item.id).and_return(item)
      allow(Account.current).to receive(:catalog_items).and_return(catalog_scope)
      handler = described_class.new(params: params(item, 'DM'))
      expect(handler.send(:item)).to eq(item)
      expect(handler.send(:item)).to equal(handler.send(:item))
    end
  end
end
