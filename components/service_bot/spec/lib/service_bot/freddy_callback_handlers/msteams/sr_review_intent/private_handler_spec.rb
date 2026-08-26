# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::SrReviewIntent::PrivateHandler do
  include Catalog::ItemHelper

  before { @agent.make_current }
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def create_catalog_item_with_custom_fields
    category = create_service_category
    new_item = create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
    item_fields = [:custom_text, :custom_dropdown].map { |type| get_field({ type: type }) }
    new_item.fields = item_fields
    new_item.save
    new_item
  end

  def response
    { is_markdown: true, body: { "MSTEAMS" => { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" }, "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Kindly verify if I've captured all the necessary details correctly for your v8qzig1lm9wxwcnu0d8ypm53hnucys 1702982827 request. If there are any corrections, kindly inform me.", "wrap" => true }, { "type" => "TextBlock", "text" => "**Sample**", "wrap" => true }, { "type" => "TextBlock", "text" => "test", "wrap" => true }, { "type" => "TextBlock", "text" => "**Sample1**", "wrap" => true }, { "type" => "TextBlock", "text" => "test", "wrap" => true }] }] } } }, realm: "msteams", user_email: User.current.email, act_as: "bot" }
  end

  def params(item, scope)
    ActionController::Parameters.new({
                                       "channel_context": {
                                         "user_email": User.current.email,
                                         "account_id": Account.current.id,
                                         "request_id": "84c74a78-1cd9-400c-ab8d-32b5ffecba89",
                                         "portal_id": 1000009755,
                                         "fs_request_id": "de1fa083-b104-4a3d-8824-d8b083d5b851",
                                         "user_id": 1000128284,
                                         "event_type": "message_received",
                                         "scope": scope,
                                         "channel_type": "MS_TEAMS",
                                         "channel_id": 7839866231326600499,
                                         "intent_preferences": {
                                           "solution_articles_enabled": true,
                                           "service_items_enabled": true
                                         },
                                         "markdown_text": "I have printer issues"
                                       },
                                       "responses": [{
                                                       "intent_type": "review_service_request",
                                                       "nlu_intent": "service_items",
                                                       "intent_meta": {
                                                         "service_item_id": item.id,
                                                         "status": :INVALID,
                                                         "fields": [
                                                           {
                                                             "name": "employee_first_name",
                                                             "value": "Surya"
                                                           },
                                                           {
                                                             "name": "employee_last_name",
                                                             "value": "G"
                                                           },
                                                           {
                                                             "name": "job_title",
                                                             "value": "Manager"
                                                           }
                                                         ]
                                                       }
                                                     }],
                                       "id": "Msteams"
                                     })
  end

  describe '#call' do
    context 'when scope is GROUP' do
      it 'posts context switch message, ask to check DM in channel and review message to DM' do
        item = create_catalog_item_with_custom_fields
        req_params = params(item, 'GROUP')
        allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: req_params).and_return(double('Validator', valid?: true, valid_label_field_values:
          [{ name: 'sample', value: 'test', label: 'Sample' },
           { name: 'sample1', value: 'test', label: 'Sample1' }
          ]))
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
        allow(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).twice.and_return(double('PostMessage', call: 'success'))
        ServiceBot::FreddyCallbackHandlers::Msteams::SrReviewIntent::PrivateHandler.new(params: req_params).call
      end
    end

    context 'when scope is DM' do
      it 'posts review message to DM' do
        item = create_catalog_item_with_custom_fields
        allow(ServiceBot::ViewHelper).to receive(:random_description).and_return('Please check if I\'ve accurately documented everything for your mlsxabjcg21rj3iegin5cth3vp1mwz 1689774218 request. Inform me of any necessary corrections.')
        allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: params(item, 'DM')).and_return(double('Validator', valid?: true, valid_label_field_values:
          [{ name: 'sample', value: 'test', label: 'Sample' },
           { name: 'sample1', value: 'test', label: 'Sample1' }
          ]))
        allow(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
        ServiceBot::FreddyCallbackHandlers::Msteams::SrReviewIntent::PrivateHandler.new(params: params(item, 'DM')).call
      end
    end

    context 'when scope is Group' do
      it 'posts context switch event to freddy' do
        Sidekiq::Testing.inline! do
          Sidekiq::Worker.clear_all
          @agent.make_current
          item = create_catalog_item_with_custom_fields
          req_params = params(item, 'GROUP')
          allow(ServiceBot::ViewHelper).to receive(:random_description).and_return('Please check if I\'ve accurately documented everything for your mlsxabjcg21rj3iegin5cth3vp1mwz 1689774218 request. Inform me of any necessary corrections.')
          allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: req_params).and_return(double('Validator', valid?: true, valid_label_field_values:
            [{ name: 'sample', value: 'test', label: 'Sample' },
             { name: 'sample1', value: 'test', label: 'Sample1' }
            ]))
          allow(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
          allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
          expect(IntegrationServices::Services::Freddy::ContextSwitch).to receive(:new).with(params: req_params.slice(:conversation_id, :channel_context)).and_return(double('ContextSwitch', call: 'success'))
          ServiceBot::FreddyCallbackHandlers::Msteams::SrReviewIntent::PrivateHandler.new(params: req_params).call
        end
      end
    end
  end

  describe '#post_sr_review_payload' do
    let(:params) { { channel_context: { fs_request_id: 'abc-123' } }.with_indifferent_access }
    subject(:handler) { described_class.new(params: params) }

    before do
      allow(handler).to receive(:template_params).and_return({ message: 'message' })
      allow(handler).to receive(:context_message).and_return('context_switch_message')
    end

    context 'when mee_msteams_streaming? is true' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
        allow(handler).to receive(:dm_or_streaming_payload).and_return(:streaming_payload_result)
      end

      it 'calls dm_or_streaming_payload and returns its result' do
        expect(handler.send(:post_sr_review_payload)).to eq(:streaming_payload_result)
      end
    end

    context 'when mee_msteams_streaming? is false' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:teams_dm_payload).and_return(:dm_payload_result)
      end

      it 'builds and returns teams_dm_payload from MessagePayloadFactory' do
        expect(handler.send(:post_sr_review_payload)).to eq(:dm_payload_result)
      end
    end
  end
end
