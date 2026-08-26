# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Freddy::Acl::ServiceItem do
  include Catalog::ItemHelper
  include Itil::RequesterGroupHelper

  def create_items
    category = create_service_category
    requester_group = create_requester_group(account)
    draft_item = create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft])
    published_item = create_service_item(category.id)
    requester_group_item = create_service_item(category.id, group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], requester_group_visibilities: {group_id: requester_group.id})
    items = { draft_item: draft_item, published_item: published_item, requester_group_item: requester_group_item, user_accessible_items: [published_item] }
    items
  end

  def params(items: nil, user_id: nil)
    {
      'ids': [items[:draft_item].id, items[:published_item].id, items[:requester_group_item].id],
      'module': 'service_items',
      'user_id': user_id
    }
  end

  describe '#call' do
    it 'renders service items accessible to user' do
      items = create_items
      requester = add_new_user(account)
      slack_app = double('Integrations::InstalledApplication', configs: {'inputs' => {'mandate_business_rules' => true}})
      allow(Account.current).to receive(:installed_app_data).with(:service_bot_slack).and_return(slack_app)
      response = Freddy::Acl::ServiceItem.new(params: params(items: items, user_id: requester.id)).call
      item_ids = response['service_items'].map { |item| item[:id] }
      expect(item_ids).to include(items[:user_accessible_items].first.id)
    end
  end
end
