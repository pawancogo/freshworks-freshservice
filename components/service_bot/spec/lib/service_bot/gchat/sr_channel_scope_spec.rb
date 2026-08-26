# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::SrChannelScope, type: :unit do
  let(:channel_context_dm) do
    { scope: 'DM', channel_type: 'GCHAT', user_email: 'agent@example.com' }.with_indifferent_access
  end

  let(:channel_context_group) do
    { scope: 'GROUP', channel_type: 'GCHAT', user_email: 'agent@example.com' }.with_indifferent_access
  end

  let(:dm_params) { { channel_context: channel_context_dm }.with_indifferent_access }
  let(:group_params) { { channel_context: channel_context_group }.with_indifferent_access }

  let(:post_message_double) { instance_double(ServiceBot::Actions::PostMessage, call: true) }
  let(:payload_factory_double) do
    instance_double(ServiceBot::Actions::MessagePayloadFactory, channel_payload: { realm: 'gchat', body: {} })
  end

  before do
    allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message_double)
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(payload_factory_double)
    allow(I18n).to receive(:t).with('answer_bot.templates.conversational_sr_dm_message').and_return('Please check your DM')
  end

  describe '#initialize' do
    it 'assigns @params' do
      scope = described_class.new(params: dm_params)
      expect(scope.instance_variable_get(:@params)).to eq(dm_params)
    end

    it 'assigns @account to Account.current' do
      scope = described_class.new(params: dm_params)
      expect(scope.instance_variable_get(:@account)).to eq(Account.current)
    end
  end

  describe '#call' do
    context 'when scope is DM' do
      it 'returns nil without posting a message' do
        scope = described_class.new(params: dm_params)
        result = scope.call
        expect(result).to be_nil
        expect(ServiceBot::Actions::PostMessage).not_to have_received(:new)
      end
    end

    context 'when scope is GROUP' do
      it 'posts the channel message' do
        scope = described_class.new(params: group_params)
        scope.call
        expect(ServiceBot::Actions::PostMessage).to have_received(:new).with(payload: anything)
        expect(post_message_double).to have_received(:call)
      end
    end
  end

  describe '#group_scope? (private)' do
    it 'returns true when scope is GROUP' do
      scope = described_class.new(params: group_params)
      expect(scope.send(:group_scope?)).to be true
    end

    it 'returns false when scope is DM' do
      scope = described_class.new(params: dm_params)
      expect(scope.send(:group_scope?)).to be false
    end

    it 'returns false when scope is missing' do
      params = { channel_context: {} }.with_indifferent_access
      scope = described_class.new(params: params)
      expect(scope.send(:group_scope?)).to be false
    end
  end

  describe '#payload (private)' do
    it 'builds channel_payload via MessagePayloadFactory with gchat_simple_message template' do
      scope = described_class.new(params: group_params)
      scope.send(:payload)

      expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
        context: channel_context_group,
        template: :gchat_simple_message,
        template_params: { message: 'Please check your DM' }
      )
    end

    it 'returns the channel_payload from the factory' do
      scope = described_class.new(params: group_params)
      result = scope.send(:payload)
      expect(result).to eq({ realm: 'gchat', body: {} })
    end
  end

  describe '#post_ask_user_to_check_dm (private)' do
    it 'creates a PostMessage with the channel payload and calls it' do
      scope = described_class.new(params: group_params)
      scope.send(:post_ask_user_to_check_dm)

      expect(ServiceBot::Actions::PostMessage).to have_received(:new).with(payload: { realm: 'gchat', body: {} })
      expect(post_message_double).to have_received(:call)
    end
  end
end
