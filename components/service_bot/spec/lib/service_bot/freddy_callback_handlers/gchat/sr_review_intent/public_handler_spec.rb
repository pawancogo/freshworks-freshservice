# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::SrReviewIntent::PublicHandler, type: :controller do
  include Catalog::ItemHelper

  before do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def params(options = {})
    {
      channel_context: {
        user_email: @agent.email,
        account_id: 26663,
        request_id: '39796dd6-a812-4c4d-a284-99f716cd1fd9',
        portal_id: 1000001738,
        scope: options[:scope] || 'GROUP',
        channel_type: 'GCHAT',
        channel_id: 7839866231326568286,
        event_type: 'message_received',
        group_id: options[:group_id] || '1222',
        channel_thread_id: options[:channel_thread_id] || '122.33334',
        markdown_text: 'I have printer issues'
      },
      responses: [{
        intent_type: 'review_service_request',
        nlu_intent: 'service_items',
        intent_meta: {
          service_item_id: options[:item]&.id,
          status: :INVALID,
          fields: [
            { name: 'employee_first_name', value: 'Surya' },
            { name: 'employee_last_name', value: 'G' }
          ]
        }
      }],
      id: 'gchat'
    }.with_indifferent_access
  end

  describe '#call' do
    before do
      allow(ServiceBot::ViewHelper).to receive(:random_description).and_return('Review message')
    end

    it 'posts sr_review to channel using channel_payload' do
      category = create_service_category
      item = create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
      item_fields = [:custom_text, :custom_dropdown].map { |type| get_field({ type: type }) }
      item.fields = item_fields
      item.save
      payload = params(scope: 'GROUP', group_id: '1222', channel_thread_id: '122.33334', item: item)
      channel_payload = { channel_payload: true }
      post_message_double = double('PostMessage', call: 'success')

      allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: payload).and_return(
        double('Validator', valid?: true, valid_label_field_values: [])
      )
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        context: payload[:channel_context],
        template: :gchat_sr_review,
        template_params: hash_including(
          :review_message,
          :label_value_display_lines,
          label_value_map: [],
          has_fields: true,
          item_name: item.name
        )
      ).and_return(double(channel_payload: channel_payload))
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: channel_payload).and_return(post_message_double)

      described_class.new(params: payload).call
    end

    it 'uses template_params from SrReviewHelper (label_value_map, has_fields, item_name)' do
      category = create_service_category
      item = create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
      item_fields = [:custom_text, :custom_dropdown].map { |type| get_field({ type: type }) }
      item.fields = item_fields
      item.save
      payload = params(scope: 'GROUP', item: item)
      channel_payload = { channel_payload: true }
      post_message_double = double('PostMessage', call: 'success')

      allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: payload).and_return(
        double('Validator', valid?: true, valid_label_field_values: [{ name: 'sample', value: 'test', label: 'Sample' }])
      )
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        context: payload[:channel_context],
        template: :gchat_sr_review,
        template_params: hash_including(
          :label_value_map,
          :has_fields,
          :item_name,
          :review_message,
          :label_value_display_lines
        )
      ).and_return(double(channel_payload: channel_payload))
      allow(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: channel_payload).and_return(post_message_double)

      described_class.new(params: payload).call
    end
  end
end
