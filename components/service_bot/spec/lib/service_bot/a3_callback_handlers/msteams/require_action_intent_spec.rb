# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::RequireActionIntent, type: :unit do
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
      metadata: { channel_context: { scope: 'GROUP', channel_type: 'ms_teams' } }
    }.with_indifferent_access
  end

  def stub_account(catalog_item: nil, v2_account: true)
    catalog_items = double(find_by: catalog_item)
    account = instance_double(Account, catalog_items: catalog_items, msteams_v2_account?: v2_account)
    allow(Account).to receive(:current).and_return(account)
    [account, catalog_items]
  end

  before do
    allow(ServiceBot::A3::HtmlToPlainText).to receive(:sanitize).and_return('Need confirmation')
  end

  describe '#type' do
    it 'resolves to GROUP for public catalog items in group scope' do
      stub_account(catalog_item: instance_double('CatalogItem', private_item?: false, attachment_mandatory: false))

      expect(described_class.new(params: params).send(:type)).to eq('GROUP')
    end

    it 'resolves to GROUP when item is nil' do
      stub_account

      expect(described_class.new(params: params).send(:type)).to eq('GROUP')
    end

    it 'resolves to :v2_dm when scope is DM and account is V2' do
      dm_params = params.deep_dup
      dm_params[:metadata][:channel_context][:scope] = 'DM'
      stub_account(v2_account: true)

      expect(described_class.new(params: dm_params).send(:type)).to eq(:v2_dm)
    end

    it 'resolves to :v1_dm when scope is DM and account is V1' do
      dm_params = params.deep_dup
      dm_params[:metadata][:channel_context][:scope] = 'DM'
      stub_account(v2_account: false)

      expect(described_class.new(params: dm_params).send(:type)).to eq(:v1_dm)
    end

    it 'resolves to :v2_dm when catalog item is private on V2 account' do
      stub_account(catalog_item: instance_double('CatalogItem', private_item?: true, attachment_mandatory: false), v2_account: true)

      expect(described_class.new(params: params).send(:type)).to eq(:v2_dm)
    end

    it 'resolves to :v1_dm when catalog item is private on V1 account' do
      stub_account(catalog_item: instance_double('CatalogItem', private_item?: true, attachment_mandatory: false), v2_account: false)

      expect(described_class.new(params: params).send(:type)).to eq(:v1_dm)
    end

    it 'resolves to :v2_dm when form completion is PARTIAL in group scope on V2 account' do
      partial_params = params.deep_dup
      partial_params[:intent_params][:messages][0][:service_item_data][:form_completion_type] = 'PARTIAL'
      stub_account(catalog_item: instance_double('CatalogItem', private_item?: false, attachment_mandatory: false), v2_account: true)

      expect(described_class.new(params: partial_params).send(:type)).to eq(:v2_dm)
    end

    it 'resolves to :v1_dm when form completion is PARTIAL in group scope on V1 account' do
      partial_params = params.deep_dup
      partial_params[:intent_params][:messages][0][:service_item_data][:form_completion_type] = 'PARTIAL'
      stub_account(catalog_item: instance_double('CatalogItem', private_item?: false, attachment_mandatory: false), v2_account: false)

      expect(described_class.new(params: partial_params).send(:type)).to eq(:v1_dm)
    end
  end

  describe '#call' do
    it 'routes to SrMultiturnIntent::PublicHandler for non-private service item' do
      stub_account(catalog_item: instance_double('CatalogItem', private_item?: false, attachment_mandatory: false))

      group_handler = instance_double(ServiceBot::FreddyCallbackHandlers::Msteams::SrMultiturnIntent::PublicHandler, call: true)
      expect(ServiceBot::FreddyCallbackHandlers::Msteams::SrMultiturnIntent::PublicHandler).to receive(:new)
        .with(
          params: hash_including(
            conversation_id: 'pt-1',
            query_text: nil,
            responses: [{ message_text: 'Need confirmation' }]
          )
        ).and_return(group_handler)

      described_class.new(params: params).call
    end

    it 'routes to V2DmHandler for private service item on V2 account' do
      stub_account(catalog_item: instance_double('CatalogItem', private_item?: true, attachment_mandatory: false), v2_account: true)

      dm_handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::RequireActionIntent::V2DmHandler, call: true)
      expect(ServiceBot::A3CallbackHandlers::Msteams::RequireActionIntent::V2DmHandler).to receive(:new)
        .with(
          params: hash_including(
            conversation_id: 'pt-1',
            query_text: nil,
            responses: [{ message_text: 'Need confirmation' }]
          )
        ).and_return(dm_handler)

      described_class.new(params: params).call
    end

    it 'routes to V1DmHandler for private service item on V1 account' do
      stub_account(catalog_item: instance_double('CatalogItem', private_item?: true, attachment_mandatory: false), v2_account: false)

      dm_handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::RequireActionIntent::V1DmHandler, call: true)
      expect(ServiceBot::A3CallbackHandlers::Msteams::RequireActionIntent::V1DmHandler).to receive(:new)
        .with(
          params: hash_including(
            conversation_id: 'pt-1',
            query_text: nil,
            responses: [{ message_text: 'Need confirmation' }]
          )
        ).and_return(dm_handler)

      described_class.new(params: params).call
    end

    it 'routes to V2DmHandler when scope is DM on V2 account' do
      dm_params = params.deep_dup
      dm_params[:metadata][:channel_context][:scope] = 'DM'
      stub_account(v2_account: true)

      dm_handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::RequireActionIntent::V2DmHandler, call: true)
      expect(ServiceBot::A3CallbackHandlers::Msteams::RequireActionIntent::V2DmHandler).to receive(:new)
        .with(
          params: hash_including(
            conversation_id: 'pt-1',
            query_text: nil,
            responses: [{ message_text: 'Need confirmation' }]
          )
        ).and_return(dm_handler)

      described_class.new(params: dm_params).call
    end

    it 'routes to V1DmHandler when scope is DM on V1 account' do
      dm_params = params.deep_dup
      dm_params[:metadata][:channel_context][:scope] = 'DM'
      stub_account(v2_account: false)

      dm_handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::RequireActionIntent::V1DmHandler, call: true)
      expect(ServiceBot::A3CallbackHandlers::Msteams::RequireActionIntent::V1DmHandler).to receive(:new)
        .with(
          params: hash_including(
            conversation_id: 'pt-1',
            query_text: nil,
            responses: [{ message_text: 'Need confirmation' }]
          )
        ).and_return(dm_handler)

      described_class.new(params: dm_params).call
    end

    it 'routes to V2DmHandler for PARTIAL form completion in group scope on V2 account' do
      partial_params = params.deep_dup
      partial_params[:intent_params][:messages][0][:service_item_data][:form_completion_type] = 'PARTIAL'
      stub_account(catalog_item: instance_double('CatalogItem', private_item?: false, attachment_mandatory: false), v2_account: true)

      dm_handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::RequireActionIntent::V2DmHandler, call: true)
      expect(ServiceBot::A3CallbackHandlers::Msteams::RequireActionIntent::V2DmHandler).to receive(:new)
        .with(
          params: hash_including(
            conversation_id: 'pt-1',
            query_text: nil,
            responses: [{ message_text: 'Need confirmation' }]
          )
        ).and_return(dm_handler)

      described_class.new(params: partial_params).call
    end

    it 'routes to V1DmHandler for PARTIAL form completion in group scope on V1 account' do
      partial_params = params.deep_dup
      partial_params[:intent_params][:messages][0][:service_item_data][:form_completion_type] = 'PARTIAL'
      stub_account(catalog_item: instance_double('CatalogItem', private_item?: false, attachment_mandatory: false), v2_account: false)

      dm_handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::RequireActionIntent::V1DmHandler, call: true)
      expect(ServiceBot::A3CallbackHandlers::Msteams::RequireActionIntent::V1DmHandler).to receive(:new)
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
      fallback = instance_double(ServiceBot::A3CallbackHandlers::Msteams::SimpleMessageIntent, call: true)

      expect(ServiceBot::A3CallbackHandlers::Msteams::SimpleMessageIntent).to receive(:new)
        .with(params: fallback_params).and_return(fallback)

      described_class.new(params: fallback_params).call
    end
  end
end
