# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../freddy_callback_handlers/service_items_params_helpers.rb'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::V1PrivateHandler do
  include ServiceItemsParamsHelpers
  include Catalog::ItemHelper

  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  before do
    allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
    allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
  end

  context 'when results not affected by ACL' do
    it 'return the items response when service items are more than 3' do
      stub_catalog_item_icon_url
      expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
      items = create_service_items(size: 5)
      service_item_intent = ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::V1PrivateHandler.new(items: items, params: payload(items))
      template_values = service_item_intent.send(:template_values)
      service_item_intent.call
      expect(template_values.dig(:service_items).size).to eq(3)
      expect(template_values.dig(:feedback_controls, :search_solution_articles)).to be true
      expect(template_values.dig(:feedback_controls, :more_service_items)).to be true
      expect(template_values.dig(:feedback_controls, :search_on_portal)).to be false
    end

    it 'return the items response when service items are equal to 3' do
      stub_catalog_item_icon_url
      expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
      items = create_service_items(size: 3)
      service_item_intent = ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::V1PrivateHandler.new(items: items, params: payload(items))
      template_values = service_item_intent.send(:template_values)
      service_item_intent.call
      expect(template_values.dig(:service_items).size).to eq(3)
      expect(template_values.dig(:feedback_controls, :search_solution_articles)).to be true
      expect(template_values.dig(:feedback_controls, :more_service_items)).to be false
      expect(template_values.dig(:feedback_controls, :search_on_portal)).to be true
    end

    it 'return the items response when service items are less than 3' do
      stub_catalog_item_icon_url
      expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
      items = create_service_items(size: 2)
      service_item_intent = ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::V1PrivateHandler.new(items: items, params: payload(items))
      template_values = service_item_intent.send(:template_values)
      service_item_intent.call
      expect(template_values.dig(:service_items).size).to eq(2)
      expect(template_values.dig(:feedback_controls, :search_solution_articles)).to be true
      expect(template_values.dig(:feedback_controls, :more_service_items)).to be false
      expect(template_values.dig(:feedback_controls, :search_on_portal)).to be true
    end

    it 'return the items response when service items are more than 3 for second level response' do
      stub_catalog_item_icon_url
      expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
      items = create_service_items(size: 5)
      service_item_intent = ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::V1PrivateHandler.new(items: items, params: payload(items, solution_articles_enabled: false))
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
      expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
      service_item_intent = ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::V1PrivateHandler.new(items: items, params: payload(create_service_items(size: 5)))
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
      expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
      service_item_intent = ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::V1PrivateHandler.new(items: items, params: payload(create_service_items(size: 5)))
      template_values = service_item_intent.send(:template_values)
      service_item_intent.call
      expect(template_values.dig(:service_items).size).to eq(2)
      expect(template_values.dig(:feedback_controls, :search_solution_articles)).to be true
      expect(template_values.dig(:feedback_controls, :more_service_items)).to be false
      expect(template_values.dig(:feedback_controls, :search_on_portal)).to be true
    end

    context 'when locale changed to user specific' do
      it 'translates the results in selected language' do
        I18n.locale = "de"
        stub_catalog_item_icon_url
        items = create_service_items(size: 2)
        expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
        service_item_intent = ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::V1PrivateHandler.new(items: items, params: payload(create_service_items(size: 5)))
        template_values = service_item_intent.send(:template_values)
        service_item_intent.call
        template_values.delete(:excluded_item_ids)
        template_values.delete(:service_items)
        template_values.delete(:feedback_meta)
        expect(template_values).to eq(translated_values)
      ensure
        I18n.locale = I18n.default_locale
      end
    end
  end

  def proxy_obj
    Faraday::Response.new(status: 200, body: {})
  end
end
