# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent, type: :unit do
  let(:params) do
    {
      product_ticket_id: 'pt-1',
      intent_params: { messages: [{ message_content: { content: 'created' } }] },
      metadata: { channel_context: { scope: scope, channel_type: 'ms_teams' } }
    }.with_indifferent_access
  end

  def stub_account(catalog_item: nil, v2_account: true)
    catalog_items = instance_double('CatalogItems', find_by: catalog_item)
    account = instance_double(Account, catalog_items: catalog_items, msteams_v2_account?: v2_account)
    allow(Account).to receive(:current).and_return(account)
    [account, catalog_items]
  end

  context 'when scope is GROUP' do
    let(:scope) { 'GROUP' }

    it 'uses GROUP handler type when not DM and catalog item is not private' do
      stub_account

      intent = described_class.new(params: params)
      expect(intent.send(:type)).to eq('GROUP')
    end

    it 'delegates to CreateServiceRequestIntent::Group' do
      stub_account
      group_handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent::Group, call: true)
      expect(ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent::Group).to receive(:new)
        .with(params: params).and_return(group_handler)

      described_class.new(params: params).call
    end

    it 'routes to Group when scope is GROUP and catalog item exists but is not private' do
      public_item = instance_double('CatalogItem', private_item?: false)
      _, catalog_items = stub_account(catalog_item: public_item)

      groupish = params.deep_dup
      groupish[:intent_params][:messages][0][:service_item_data] = { catalog_id: 99 }

      group_handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent::Group, call: true)
      expect(ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent::Group).to receive(:new)
        .with(params: groupish).and_return(group_handler)
      expect(catalog_items).to receive(:find_by).with(id: 99).and_return(public_item)

      described_class.new(params: groupish).call
    end

    it 'routes to V2DmHandler when action annotation points to a private catalog item on V2 account' do
      private_item = instance_double('CatalogItem', private_item?: true)
      _, catalog_items = stub_account(catalog_item: private_item, v2_account: true)

      private_params = params.deep_dup
      private_params[:intent_params][:messages][0][:service_item_data] = { catalog_id: 132_355 }

      dm_handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent::V2DmHandler, call: true)
      expect(ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent::V2DmHandler).to receive(:new)
        .with(params: private_params).and_return(dm_handler)
      expect(catalog_items).to receive(:find_by).with(id: 132_355).and_return(private_item)

      described_class.new(params: private_params).call
    end

    it 'routes to V1DmHandler when action annotation points to a private catalog item on V1 account' do
      private_item = instance_double('CatalogItem', private_item?: true)
      _, catalog_items = stub_account(catalog_item: private_item, v2_account: false)

      private_params = params.deep_dup
      private_params[:intent_params][:messages][0][:service_item_data] = { catalog_id: 132_355 }

      dm_handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent::V1DmHandler, call: true)
      expect(ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent::V1DmHandler).to receive(:new)
        .with(params: private_params).and_return(dm_handler)
      expect(catalog_items).to receive(:find_by).with(id: 132_355).and_return(private_item)

      described_class.new(params: private_params).call
    end
  end

  context 'when scope is DM' do
    let(:scope) { 'DM' }

    it 'returns :v2_dm type when dm_scope? is true on V2 account' do
      stub_account(v2_account: true)

      expect(described_class.new(params: params).send(:type)).to eq(:v2_dm)
    end

    it 'returns :v1_dm type when dm_scope? is true on V1 account' do
      stub_account(v2_account: false)

      expect(described_class.new(params: params).send(:type)).to eq(:v1_dm)
    end

    it 'delegates to CreateServiceRequestIntent::V2DmHandler on V2 account' do
      stub_account(v2_account: true)

      dm_handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent::V2DmHandler, call: true)
      expect(ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent::V2DmHandler).to receive(:new)
        .with(params: params).and_return(dm_handler)

      described_class.new(params: params).call
    end

    it 'delegates to CreateServiceRequestIntent::V1DmHandler on V1 account' do
      stub_account(v2_account: false)

      dm_handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent::V1DmHandler, call: true)
      expect(ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent::V1DmHandler).to receive(:new)
        .with(params: params).and_return(dm_handler)

      described_class.new(params: params).call
    end
  end
end
