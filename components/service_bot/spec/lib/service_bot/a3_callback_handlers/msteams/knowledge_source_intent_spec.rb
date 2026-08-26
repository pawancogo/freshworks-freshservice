# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::KnowledgeSourceIntent, type: :unit do
  let(:account) { instance_double(Account) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(instance_double(User, id: 1))
    allow(account).to receive(:msteams_v2_account?).and_return(true)
  end

  describe '#type' do
    it 'returns :v2_dm when scope is DM and account is V2' do
      params = {
        intent_params: { messages: [{ message_content: { content: 'x' } }] },
        metadata: { channel_context: { scope: 'DM', channel_type: 'ms_teams' } }
      }.with_indifferent_access
      intent = described_class.new(params: params)

      expect(intent.send(:type)).to eq(:v2_dm)
    end

    it 'returns :v1_dm when scope is DM and account is V1' do
      allow(account).to receive(:msteams_v2_account?).and_return(false)
      params = {
        intent_params: { messages: [{ message_content: { content: 'x' } }] },
        metadata: { channel_context: { scope: 'DM', channel_type: 'ms_teams' } }
      }.with_indifferent_access
      intent = described_class.new(params: params)

      expect(intent.send(:type)).to eq(:v1_dm)
    end

    it 'returns GROUP when scope is GROUP and sensitive_solution_articles? is false' do
      params = {
        intent_params: { messages: [{ message_content: { content: 'x' } }] },
        metadata: { channel_context: { scope: 'GROUP', channel_type: 'ms_teams' } }
      }.with_indifferent_access
      intent = described_class.new(params: params)
      allow(intent).to receive(:sensitive_solution_articles?).and_return(false)

      expect(intent.send(:type)).to eq('GROUP')
    end
  end

  describe '#call' do
    let(:dm_params) do
      {
        intent_params: { messages: [{ message_content: { content: 'x' } }] },
        metadata: { channel_context: { scope: 'DM', channel_type: 'ms_teams' } }
      }.with_indifferent_access
    end

    it 'delegates to KnowledgeSourceIntent::V2DmHandler for DM scope on V2 account' do
      handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::KnowledgeSourceIntent::V2DmHandler, call: :d)
      expect(ServiceBot::A3CallbackHandlers::Msteams::KnowledgeSourceIntent::V2DmHandler).to receive(:new)
        .with(params: dm_params).and_return(handler)

      described_class.new(params: dm_params).call
    end

    it 'delegates to KnowledgeSourceIntent::V1DmHandler for DM scope on V1 account' do
      allow(account).to receive(:msteams_v2_account?).and_return(false)
      handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::KnowledgeSourceIntent::V1DmHandler, call: :d)
      expect(ServiceBot::A3CallbackHandlers::Msteams::KnowledgeSourceIntent::V1DmHandler).to receive(:new)
        .with(params: dm_params).and_return(handler)

      described_class.new(params: dm_params).call
    end

    it 'delegates to KnowledgeSourceIntent::Group for GROUP scope without sensitive articles' do
      params = {
        intent_params: { messages: [{ message_content: { content: 'x' } }] },
        metadata: { channel_context: { scope: 'GROUP', channel_type: 'ms_teams' } }
      }.with_indifferent_access
      grp = instance_double(ServiceBot::A3CallbackHandlers::Msteams::KnowledgeSourceIntent::Group, call: :g)

      intent = described_class.new(params: params)
      allow(intent).to receive(:sensitive_solution_articles?).and_return(false)

      expect(ServiceBot::A3CallbackHandlers::Msteams::KnowledgeSourceIntent::Group).to receive(:new)
        .with(params: params).and_return(grp)

      intent.call
    end

    it 'delegates to KnowledgeSourceIntent::V2DmHandler when group scope but sensitive solution articles on V2 account' do
      params = {
        intent_params: { messages: [{ message_content: { content: 'x' } }] },
        metadata: { channel_context: { scope: 'GROUP', channel_type: 'ms_teams' } }
      }.with_indifferent_access
      handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::KnowledgeSourceIntent::V2DmHandler, call: :d)

      intent = described_class.new(params: params)
      allow(intent).to receive(:group_scope?).and_return(true)
      allow(intent).to receive(:sensitive_solution_articles?).and_return(true)

      expect(ServiceBot::A3CallbackHandlers::Msteams::KnowledgeSourceIntent::V2DmHandler).to receive(:new)
        .with(params: params).and_return(handler)

      intent.call
    end

    it 'delegates to KnowledgeSourceIntent::V1DmHandler when group scope but sensitive solution articles on V1 account' do
      allow(account).to receive(:msteams_v2_account?).and_return(false)
      params = {
        intent_params: { messages: [{ message_content: { content: 'x' } }] },
        metadata: { channel_context: { scope: 'GROUP', channel_type: 'ms_teams' } }
      }.with_indifferent_access
      handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::KnowledgeSourceIntent::V1DmHandler, call: :d)

      intent = described_class.new(params: params)
      allow(intent).to receive(:group_scope?).and_return(true)
      allow(intent).to receive(:sensitive_solution_articles?).and_return(true)

      expect(ServiceBot::A3CallbackHandlers::Msteams::KnowledgeSourceIntent::V1DmHandler).to receive(:new)
        .with(params: params).and_return(handler)

      intent.call
    end
  end
end
