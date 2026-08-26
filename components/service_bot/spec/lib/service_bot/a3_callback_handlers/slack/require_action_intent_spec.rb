# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::RequireActionIntent, type: :unit do
  let(:params) do
    {
      product_ticket_id: 'pt-1',
      intent_params: {
        messages: [
          {
            message_content: { content: 'Need confirmation' },
            service_item_data: { catalog_id: '176570' }
          }
        ]
      },
      metadata: { channel_context: { scope: 'GROUP' } }
    }.with_indifferent_access
  end

  it 'resolves handler type to GROUP for public catalog items in group scope' do
    item = instance_double('CatalogItem', private_item?: false)
    account = instance_double(Account, catalog_items: double(find_by: item))
    allow(Account).to receive(:current).and_return(account)

    expect(described_class.new(params: params).send(:type)).to eq('GROUP')
  end

  it 'resolves type to GROUP when item is nil (line 24; no DM branch without item)' do
    account = instance_double(Account, catalog_items: double(find_by: nil))
    allow(Account).to receive(:current).and_return(account)

    expect(described_class.new(params: params).send(:type)).to eq('GROUP')
  end

  it 'resolves handler type to DM when scope is DM' do
    dm_params = params.deep_dup
    dm_params[:metadata][:channel_context][:scope] = 'DM'
    allow(Account).to receive(:current).and_return(instance_double(Account))

    expect(described_class.new(params: dm_params).send(:type)).to eq('DM')
  end

  it 'resolves handler type to DM when catalog item is private' do
    item = instance_double('CatalogItem', private_item?: true)
    account = instance_double(Account, catalog_items: double(find_by: item))
    allow(Account).to receive(:current).and_return(account)

    expect(described_class.new(params: params).send(:type)).to eq('DM')
  end

  it 'resolves handler type to DM when form completion is PARTIAL in group scope' do
    partial_params = params.deep_dup
    partial_params[:intent_params][:messages][0][:service_item_data][:form_completion_type] = 'PARTIAL'
    item = instance_double('CatalogItem', private_item?: false)
    account = instance_double(Account, catalog_items: double(find_by: item))
    allow(Account).to receive(:current).and_return(account)

    expect(described_class.new(params: partial_params).send(:type)).to eq('DM')
  end

  it 'routes to SrMultiturnIntent::PublicHandler for non-private service item' do
    item = instance_double('CatalogItem', private_item?: false)
    account = instance_double(Account, catalog_items: double(find_by: item))
    allow(Account).to receive(:current).and_return(account)

    group_handler = instance_double(ServiceBot::FreddyCallbackHandlers::Slack::SrMultiturnIntent::PublicHandler, call: true)
    expect(ServiceBot::FreddyCallbackHandlers::Slack::SrMultiturnIntent::PublicHandler).to receive(:new)
      .with(
        params: hash_including(
          conversation_id: 'pt-1',
          query_text: nil,
          responses: [{ message_text: 'Need confirmation' }]
        )
      ).and_return(group_handler)

    described_class.new(params: params).call
  end

  it 'routes to SrMultiturnIntent::PrivateHandler for private service item' do
    item = instance_double('CatalogItem', private_item?: true)
    account = instance_double(Account, catalog_items: double(find_by: item))
    allow(Account).to receive(:current).and_return(account)

    dm_handler = instance_double(ServiceBot::A3CallbackHandlers::Slack::SrMultiturnIntent::PrivateHandler, call: true)
    expect(ServiceBot::A3CallbackHandlers::Slack::SrMultiturnIntent::PrivateHandler).to receive(:new)
      .with(
        params: hash_including(
          conversation_id: 'pt-1',
          query_text: nil,
          responses: [{ message_text: 'Need confirmation' }]
        )
      ).and_return(dm_handler)

    described_class.new(params: params).call
  end

  it 'routes to SrMultiturnIntent::PrivateHandler when scope is DM' do
    dm_params = params.deep_dup
    dm_params[:metadata][:channel_context][:scope] = 'DM'

    account = instance_double(Account)
    allow(Account).to receive(:current).and_return(account)

    dm_handler = instance_double(ServiceBot::A3CallbackHandlers::Slack::SrMultiturnIntent::PrivateHandler, call: true)
    expect(ServiceBot::A3CallbackHandlers::Slack::SrMultiturnIntent::PrivateHandler).to receive(:new)
      .with(
        params: hash_including(
          conversation_id: 'pt-1',
          query_text: nil,
          responses: [{ message_text: 'Need confirmation' }]
        )
      ).and_return(dm_handler)

    described_class.new(params: dm_params).call
  end

  it 'routes to SrMultiturnIntent::PrivateHandler for PARTIAL form completion in group scope' do
    partial_params = params.deep_dup
    partial_params[:intent_params][:messages][0][:service_item_data][:form_completion_type] = 'PARTIAL'

    item = instance_double('CatalogItem', private_item?: false)
    account = instance_double(Account, catalog_items: double(find_by: item))
    allow(Account).to receive(:current).and_return(account)

    dm_handler = instance_double(ServiceBot::A3CallbackHandlers::Slack::SrMultiturnIntent::PrivateHandler, call: true)
    expect(ServiceBot::A3CallbackHandlers::Slack::SrMultiturnIntent::PrivateHandler).to receive(:new)
      .with(
        params: hash_including(
          conversation_id: 'pt-1',
          query_text: nil,
          responses: [{ message_text: 'Need confirmation' }]
        )
      ).and_return(dm_handler)

    described_class.new(params: partial_params).call
  end

  it 'falls back to SimpleMessageIntent when service_item_data is missing' do
    fallback_params = params.deep_dup
    fallback_params[:intent_params][:messages][0].delete(:service_item_data)
    fallback = instance_double(ServiceBot::A3CallbackHandlers::Slack::SimpleMessageIntent, call: true)

    expect(ServiceBot::A3CallbackHandlers::Slack::SimpleMessageIntent).to receive(:new)
      .with(params: fallback_params).and_return(fallback)

    described_class.new(params: fallback_params).call
  end
end
