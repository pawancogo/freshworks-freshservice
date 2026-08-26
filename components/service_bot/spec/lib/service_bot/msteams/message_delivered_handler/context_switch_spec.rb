# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Msteams::MessageDeliveredHandler::ContextSwitch, type: :unit do
  let(:account_id) { 42 }
  let(:user_id) { 99 }
  let(:conversation_uuid) { '26858be1-1c8a-4ef2' }
  let(:reference_id) { "VA_SCOPE_SWITCH:#{account_id}:#{conversation_uuid}" }
  let(:redis_payload) do
    { 'group_id' => 'g1', 'user_id' => user_id, 'query_text' => 'q' }.to_json
  end
  let(:params) do
    {
      channel_type: 'MS_TEAMS',
      item: {
        reference_id: reference_id,
        ext_ch_msg_id: 'ext-msg-1'
      }
    }
  end

  let(:account) { instance_double(Account, id: account_id) }
  let(:user) { instance_double(User, id: user_id, make_current: true) }
  let(:agent_deployed) { true }

  subject(:handler) { described_class.new(params: params) }

  def stub_agent_deployed_on_msteams(deployed:)
    allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(deployed)
    allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
      .with(account_id, 'MS_TEAMS')
      .and_return(deployed)
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    stub_agent_deployed_on_msteams(deployed: agent_deployed)
    users_relation = instance_double('ActiveRecord::Relation')
    allow(users_relation).to receive(:find_by).with(id: user_id).and_return(user)
    allow(account).to receive(:users).and_return(users_relation)
    allow(BaseRedis).to receive(:key_exists?).with(reference_id).and_return(redis_key_exists)
    allow(BaseRedis).to receive(:get_key).with(reference_id).and_return(redis_payload)
    allow(Helpdesk::Utils::LocaleMethods).to receive(:set_locale)
  end

  let(:redis_key_exists) { true }

  describe '#call' do
    context 'when the VA scope-switch key is missing from Redis' do
      let(:redis_key_exists) { false }

      it 'returns without invoking A3 or locale setup' do
        expect(IntegrationServices::Services::A3::ContextSwitch).not_to receive(:new)
        expect(Helpdesk::Utils::LocaleMethods).not_to receive(:set_locale)
        handler.call
      end
    end

    context 'when agent is not deployed on MS Teams at account level' do
      let(:agent_deployed) { false }

      it 'returns without invoking A3 ContextSwitch' do
        expect(IntegrationServices::Services::A3::ContextSwitch).not_to receive(:new)
        handler.call
      end
    end

    context 'when the key exists and agent is deployed on MS Teams' do
      it 'sets current user and locale, then calls A3 ContextSwitch with MS_TEAMS payload' do
        a3 = instance_double(IntegrationServices::Services::A3::ContextSwitch, call: true)
        expect(IntegrationServices::Services::A3::ContextSwitch).to receive(:new).with(
          payload: {
            parent_tenant_ticket_id: conversation_uuid,
            context_switch_tenant_ticket_id: "#{account_id}_#{user_id}",
            channel_product: 'MS_TEAMS',
            user_id: user_id
          }
        ).and_return(a3)
        expect(user).to receive(:make_current)
        expect(Helpdesk::Utils::LocaleMethods).to receive(:set_locale)
        expect(a3).to receive(:call)

        handler.call
      end
    end
  end
end
