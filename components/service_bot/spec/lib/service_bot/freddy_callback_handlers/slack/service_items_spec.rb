# frozen_string_literal: true
require 'spec_helper'
require_relative 'service_items/service_item_payload_helper.rb'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::ServiceItemsIntent do
  include ServiceItemPayloadHelper
  include Catalog::ItemHelper
  include Itil::RequesterGroupHelper

  before_all do
    @category = create_service_category
    @requester_group = create_requester_group(@account)
    @requester_group_user = add_new_user(@account, requester_group_ids: [@requester_group.id])
    @public_item = create_service_item(@category.id)
    @private_item = create_service_item(@category.id, group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], requester_group_visibilities: {group_id: @requester_group.id})
  end

  context 'when atleast one item is visible to current user' do
    context 'when at least one private item is present' do
      it 'calls the private handler' do
        @agent.make_current
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PrivateHandler).to receive(:call).once
        ServiceBot::FreddyCallbackHandlers::Slack::ServiceItemsIntent.new(params: payload(@private_item)).call
      end
    end

    context 'when all items are public' do
      it 'calls the public handler' do
        @agent.make_current
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PublicHandler).to receive(:call).once
        ServiceBot::FreddyCallbackHandlers::Slack::ServiceItemsIntent.new(params: payload(@public_item)).call
      end
    end
  end

  context 'when all items are not visible to current user' do
    it 'returns nil' do
      @agent.make_current
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::UnknownIntent).to receive(:call).once
      ServiceBot::FreddyCallbackHandlers::Slack::ServiceItemsIntent.new(params: payload).call
    end
  end

  context 'when scope is DM and chatgpt is enabled for the account' do
    it 'calls unknown handler' do
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::UnknownIntent).to receive(:call).once
      ServiceBot::FreddyCallbackHandlers::Slack::ServiceItemsIntent.new(params: payload(scope: 'DM')).call
    end
  end
end
