# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::ExperienceHandler::Portal::Feedback, type: :unit do
  def payload(action_id, data: { uuid: '0c3fef31-a534-4751-a169-133bcb77f0cb' })
    {
      channel_type: 'support_portal',
      data: data,
      action_id: action_id,
      metadata: {
        conversation_id: '3bba5d96-fa28-4158-a63f-9157b7b246d1',
        trace_id: 'aghsfgdhgg3bba5d96-fa28-4158-a63f-9157b7b'
      },
      user_context: { scope: 'DM' }
    }.with_indifferent_access
  end

  def output_response(action_id)
    {
      response_code: 200,
      response_data: {
        success: true,
      actionId: action_id,
        context: {},
      data: {},
      metadata: {
      conversation_id: '3bba5d96-fa28-4158-a63f-9157b7b246d1',
      trace_id: 'aghsfgdhgg3bba5d96-fa28-4158-a63f-9157b7b',
      version: 'v1'
      }
      }
    }
  end

  let(:account) { double('Account', id: 100, full_domain: 'test.freshservice.com', chat_ai_agent_studio_enabled?: false) }
  let(:current_user) { double('User', id: 1, email: 'test@example.com', time_zone: 'UTC') }
  let(:portal) { double('Portal', id: 1) }

  before do
    allow(Portal).to receive(:current).and_return(portal)
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(current_user)
  end

  def stub_agent_deployed_on_portal(deployed:)
    allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(deployed)
    allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
      .with(account.id, 'support_portal')
      .and_return(deployed)
  end

  context 'when chat_ai_agent_studio is not enabled' do
    before do
      stub_agent_deployed_on_portal(deployed: false)
      allow(ServiceBot::Freddy::Feedback).to receive(:new).and_return(double(call: true))
    end

    it 'returns a success response' do
      subject = described_class.new(params: payload('FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_YES'))
      expect(subject.call).to eq(output_response('FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_YES'))
    end

    it 'sends feedback to freddy for thumbs up' do
      described_class.new(params: payload('FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_YES')).call
      expect(ServiceBot::Freddy::Feedback).to have_received(:new).with(
        trace_id: 'aghsfgdhgg3bba5d96-fa28-4158-a63f-9157b7b',
        params: hash_including(is_helpful: true),
        property: :solution_suggestions_feedback
      )
    end

    it 'sends feedback to freddy for thumbs down' do
      described_class.new(params: payload('FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_NO')).call
      expect(ServiceBot::Freddy::Feedback).to have_received(:new).with(
        trace_id: 'aghsfgdhgg3bba5d96-fa28-4158-a63f-9157b7b',
        params: hash_including(is_helpful: false),
        property: :solution_suggestions_feedback
      )
    end
  end

  context 'when agent is not deployed on support portal' do
    before do
      stub_agent_deployed_on_portal(deployed: false)
      allow(ServiceBot::Freddy::Feedback).to receive(:new).and_return(double(call: true))
    end

    it 'sends feedback to freddy' do
      described_class.new(params: payload('FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_YES')).call
      expect(ServiceBot::Freddy::Feedback).to have_received(:new)
    end
  end

  context 'when agent is deployed on support portal at account level' do
    let(:a3_feedback_api) { instance_double(ServiceBot::A3::FeedbackApi, call: true) }
    let(:payload_double) { double(build: {}) }

    before do
      stub_agent_deployed_on_portal(deployed: true)
      allow(ServiceBot::A3::FeedbackApi).to receive(:new).and_return(a3_feedback_api)
      allow(BaseRedis).to receive(:key_exists?).and_return(false)
      allow(BaseRedis).to receive(:set_key_and_expiry)
    end

    it 'sends HELPFUL feedback to A3 for thumbs up' do
      described_class.new(params: payload('FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_YES')).call
      expect(ServiceBot::A3::FeedbackApi).to have_received(:new).with(
        payload: hash_including(
          product_ticket_id: '3bba5d96-fa28-4158-a63f-9157b7b246d1',
          feedback_type: 'HELPFUL'
        )
      )
    end

    it 'sends UNHELPFUL feedback to A3 for thumbs down' do
      described_class.new(params: payload('FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_NO')).call
      expect(ServiceBot::A3::FeedbackApi).to have_received(:new).with(
        payload: hash_including(
          product_ticket_id: '3bba5d96-fa28-4158-a63f-9157b7b246d1',
          feedback_type: 'UNHELPFUL'
        )
      )
    end

    it 'does not send feedback to freddy' do
      allow(ServiceBot::Freddy::Feedback).to receive(:new).and_return(double(call: true))
      described_class.new(params: payload('FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_YES')).call
      expect(ServiceBot::Freddy::Feedback).not_to have_received(:new)
    end

    it 'blocks duplicate feedback for the same conversation and user' do
      allow(BaseRedis).to receive(:key_exists?).and_return(true)
      described_class.new(params: payload('FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_YES')).call
      expect(ServiceBot::A3::FeedbackApi).not_to have_received(:new)
    end

    context 'dedup and Redis marking' do
      before do
        allow(ServiceBot::A3::FeedbackPayloadBuilder).to receive(:new).and_return(payload_double)
      end

      it 'marks feedback as sent in Redis after first submission' do
        allow(BaseRedis).to receive(:key_exists?).and_return(false)
        allow(BaseRedis).to receive(:set_key_and_expiry)
        described_class.new(params: payload('FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_YES')).call
        expected_key = "A3_FEEDBACK_SENT:#{account.id}:3bba5d96-fa28-4158-a63f-9157b7b246d1:#{User.current.id}:support_portal:0c3fef31-a534-4751-a169-133bcb77f0cb"
        expect(BaseRedis).to have_received(:set_key_and_expiry).with(expected_key, 1, 1.day.to_i)
      end

      it 'uses none as uuid fallback when data has no uuid' do
        allow(BaseRedis).to receive(:key_exists?).and_return(false)
        allow(BaseRedis).to receive(:set_key_and_expiry)
        described_class.new(params: payload('FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_YES', data: {})).call
        expected_key = "A3_FEEDBACK_SENT:#{account.id}:3bba5d96-fa28-4158-a63f-9157b7b246d1:#{User.current.id}:support_portal:none"
        expect(BaseRedis).to have_received(:set_key_and_expiry).with(expected_key, 1, 1.day.to_i)
      end
    end
  end
end
