# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../service_bot/freddy_callback_handlers/service_items_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItemsIntent do
  include ServiceItemsParamsHelpers
  include Catalog::ItemHelper

  def service_item_intent_params(payload: nil, visibility: :anyone, items: nil, items_size: 3, group_visibility: nil)
    payload || items_intent_meta(items || create_service_items(visibility: visibility, group_visibility: group_visibility, size: items_size))
  end

  before { @agent.make_current }
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  context 'when results not affected by ACL' do
    context 'when scope is GROUP' do
      it 'it calls public handler' do
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::PublicHandler).to receive(:call).once
        ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItemsIntent.new(params: payload(service_item_intent_params, scope: 'GROUP')).call
      end
    end

    context 'when scope is DM' do
      it 'it calls v1 private handler for V1 accounts' do
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::V1PrivateHandler).to receive(:call).once
        ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItemsIntent.new(params: payload(service_item_intent_params)).call
      end

      it 'it calls v2 private handler for V2 accounts' do
        allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::V2PrivateHandler).to receive(:call).once
        ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItemsIntent.new(params: payload(service_item_intent_params)).call
      end
    end

    context 'when items are not left after ACL check' do
      it 'it calls unknown handler' do
        allow_any_instance_of(ServiceBot::Intents::ServiceItems).to receive(:process).and_return(Catalog::Item.none)
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent).to receive(:call).once
        ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItemsIntent.new(params: payload(service_item_intent_params(group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level]))).call
      end
    end
  end

  context 'when scope is DM and chatgpt is enabled for the account' do
    it 'calls unknown handler' do
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent).to receive(:call).once
      ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItemsIntent.new(params: payload(service_item_intent_params)).call
    end
  end

  context 'when scope is GROUP and chatgpt and conversational_support_in_msteams_channel are enabled for the account' do
    it 'calls unknown handler' do
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent).to receive(:call).once
      ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItemsIntent.new(params: payload(service_item_intent_params)).call
    end
  end
end
