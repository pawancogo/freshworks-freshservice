# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../freddy_callback_handlers/service_items_params_helpers.rb'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::V2PrivateHandler do
  include ServiceItemsParamsHelpers
  include Catalog::ItemHelper

  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  context 'when results not affected by ACL' do
    it 'return the items response when service items are more than 3' do
      stub_catalog_item_icon_url
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      items = create_service_items(size: 5)
      service_item_intent = ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::V2PrivateHandler.new(items: items, params: payload(items))
      template_values = service_item_intent.send(:template_values)
      service_item_intent.call
      expect(template_values.dig(:service_items).size).to eq(3)
      expect(template_values.dig(:feedback_controls, :search_solution_articles)).to be true
      expect(template_values.dig(:feedback_controls, :more_service_items)).to be true
      expect(template_values.dig(:feedback_controls, :search_on_portal)).to be false
    end

    it 'return the items response when service items are equal to 3' do
      stub_catalog_item_icon_url
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      items = create_service_items(size: 3)
      service_item_intent = ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::V2PrivateHandler.new(items: items, params: payload(items))
      template_values = service_item_intent.send(:template_values)
      service_item_intent.call
      expect(template_values.dig(:service_items).size).to eq(3)
      expect(template_values.dig(:feedback_controls, :search_solution_articles)).to be true
      expect(template_values.dig(:feedback_controls, :more_service_items)).to be false
      expect(template_values.dig(:feedback_controls, :search_on_portal)).to be true
    end

    it 'return the items response when service items are less than 3' do
      stub_catalog_item_icon_url
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      items = create_service_items(size: 2)
      service_item_intent = ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::V2PrivateHandler.new(items: items, params: payload(items))
      template_values = service_item_intent.send(:template_values)
      service_item_intent.call
      expect(template_values.dig(:service_items).size).to eq(2)
      expect(template_values.dig(:feedback_controls, :search_solution_articles)).to be true
      expect(template_values.dig(:feedback_controls, :more_service_items)).to be false
      expect(template_values.dig(:feedback_controls, :search_on_portal)).to be true
    end

    it 'return the items response when service items are more than 3 for second level response' do
      stub_catalog_item_icon_url
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      items = create_service_items(size: 5)
      service_item_intent = ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::V2PrivateHandler.new(items: items, params: payload(items, solution_articles_enabled: false))
      template_values = service_item_intent.send(:template_values)
      service_item_intent.call
      expect(template_values.dig(:service_items).size).to eq(3)
      expect(template_values.dig(:feedback_controls, :search_solution_articles)).to be false
      expect(template_values.dig(:feedback_controls, :more_service_items)).to be false
      expect(template_values.dig(:feedback_controls, :search_on_portal)).to be true
    end
  end

  context 'when results affected by ACL' do
    it 'render top 3 items found after acl when number of items are more than 3' do
      stub_catalog_item_icon_url
      items = create_service_items(size: 4)
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      service_item_intent = ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::V2PrivateHandler.new(items: items, params: payload(create_service_items(size: 5)))
      template_values = service_item_intent.send(:template_values)
      service_item_intent.call
      expect(template_values.dig(:service_items).size).to eq(3)
      expect(template_values.dig(:feedback_controls, :search_solution_articles)).to be true
      expect(template_values.dig(:feedback_controls, :more_service_items)).to be true
      expect(template_values.dig(:feedback_controls, :search_on_portal)).to be false
    end

    it 'render 2 items found after acl when number of items are 2' do
      stub_catalog_item_icon_url
      items = create_service_items(size: 2)
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      service_item_intent = ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::V2PrivateHandler.new(items: items, params: payload(create_service_items(size: 5)))
      template_values = service_item_intent.send(:template_values)
      service_item_intent.call
      expect(template_values.dig(:service_items).size).to eq(2)
      expect(template_values.dig(:feedback_controls, :search_solution_articles)).to be true
      expect(template_values.dig(:feedback_controls, :more_service_items)).to be false
      expect(template_values.dig(:feedback_controls, :search_on_portal)).to be true
    end
  end

  context 'ask user to check in DM' do
    it 'skips call in DM scope' do
      stub_catalog_item_icon_url
      service_items = create_service_items(size: 2)
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::V2PrivateHandler.new(items: service_items, params: payload(service_items)).call
    end

    it 'asks user to check in Group scope' do
      stub_catalog_item_icon_url
      service_items = create_service_items(size: 2)
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).twice
      ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::V2PrivateHandler.new(items: service_items, params: payload(service_items, scope: 'GROUP')).call
    end
  end

  describe '#payload' do
    let(:params) { { channel_context: { fs_request_id: 'abc-123' } }.with_indifferent_access }
    let(:items) { [] }

    subject(:handler) { described_class.new(params: params, items: items) }
    before do
      allow(handler).to receive(:template_values).and_return({ some_key: 'some_value' })
    end

    context 'when mee_msteams_streaming? is true' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
        allow(handler).to receive(:dm_or_streaming_payload).and_return(:streaming_payload_result)
      end

      it 'calls dm_or_streaming_payload and returns its result' do
        expect(handler.send(:payload)).to eq(:streaming_payload_result)
      end
    end

    context 'when mee_msteams_streaming? is false' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:teams_dm_payload).and_return(:dm_payload_result)
      end

      it 'builds and returns teams_dm_payload from MessagePayloadFactory' do
        expect(handler.send(:payload)).to eq(:dm_payload_result)
      end
    end
  end
end
