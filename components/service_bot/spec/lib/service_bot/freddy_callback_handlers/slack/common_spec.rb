# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::Common do
  class CommonParamsPayload
    include ServiceBot::FreddyCallbackHandlers::Slack::Common
    def initialize(params:)
      @params = params
    end
  end

  describe '#template_common_values' do
    context 'when parent_query_text is present' do
      it 'returns truncated parent_query_text' do
        params = ActionController::Parameters.new(
          channel_context: {},
          query_text: 'b' * 600,
          parent_query_text: 'a' * 600,
          responses: [{ trace_id: '1234' }]
        )
        payload = CommonParamsPayload.new(params: params).template_common_values('DM')
        expect(payload[:parent_query_text]).to eq('a' * 501)
      end
    end

    context 'when parent_query_text is not present' do
      it 'returns nil' do
        params = ActionController::Parameters.new(
          channel_context: {},
          query_text: 'b' * 600,
          responses: [{ trace_id: '1234' }]
        )
        payload = CommonParamsPayload.new(params: params).template_common_values('DM')
        expect(payload[:parent_query_text]).to eq(nil)
      end
    end
  end

  describe '#get_video_call_link' do
    let(:channel_context) { { channel_type: 'slack' } }
    let(:params) { ActionController::Parameters.new(channel_context: channel_context) }
    let(:instance) { CommonParamsPayload.new(params: params) }

    context 'when mee_agent_live_handover? is false' do
      it 'returns nil early' do
        allow_any_instance_of(Account).to receive(:mee_agent_live_handover?).and_return(false)
        expect(instance.send(:get_common_video_call_link)).to be_nil
      end
    end

    context 'when mee_agent_live_handover? is true' do
      let(:config_double) { double('Config', config: { slack: { agent_live_link: 'https://video.link' } }) }

      it 'returns agent_live_link from config' do
        allow_any_instance_of(Account).to receive(:mee_agent_live_handover?).and_return(true)
        allow(Config).to receive(:agent_handover_links).and_return(config_double)

        result = instance.send(:get_common_video_call_link)
        expect(result).to eq('https://video.link')
      end

      it 'returns nil if config does not contain agent_live_link' do
        allow_any_instance_of(Account).to receive(:mee_agent_live_handover?).and_return(true)
        allow(Config).to receive(:agent_handover_links).and_return(double('Config', config: {}))

        result = instance.send(:get_common_video_call_link)
        expect(result).to be_nil
      end

      it 'returns nil when agent_handover_links is nil (covers else of || {})' do
        allow_any_instance_of(Account).to receive(:mee_agent_live_handover?).and_return(true)
        allow(Config).to receive(:agent_handover_links).and_return(nil)

        result = instance.send(:get_common_video_call_link)
        expect(result).to be_nil
      end
    end
  end

  describe '#slack_auto_ticket' do
    include TicketHelper

    let(:channel_context) { { channel_type: 'slack', channel_thread_id: '1234567.000100' } }
    let(:params) { ActionController::Parameters.new(channel_context: channel_context) }
    let(:instance) { CommonParamsPayload.new(params: params) }

    context 'when mee_agent_live_handover? is false' do
      it 'returns nil early' do
        allow_any_instance_of(Account).to receive(:mee_agent_live_handover?).and_return(false)
        expect(instance.send(:slack_auto_ticket)).to be_nil
      end
    end

    context 'when mee_slack_auto_ticket_creation? is false' do
      it 'returns nil early' do
        allow_any_instance_of(Account).to receive(:mee_agent_live_handover?).and_return(true)
        allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(false)
        expect(instance.send(:slack_auto_ticket)).to be_nil
      end
    end

    context 'when both feature flags are enabled' do
      before do
        allow_any_instance_of(Account).to receive(:mee_agent_live_handover?).and_return(true)
        allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(true)
      end

      it 'returns threadable when auto ticket thread exists' do
        ticket = create_ticket
        ServicebotThread.create!(
          user_id: @agent.id,
          threadable: ticket,
          thread_id: '1234567.000100',
          channel: :slack,
          scope: :group_scope,
          meta: { auto_ticket: true }
        )
        allow(ServicebotThread).to receive(:auto_ticket).and_call_original

        result = instance.send(:slack_auto_ticket)
        expect(result).to eq(ticket)
      end

      it 'returns nil when auto ticket thread does not exist' do
        allow(ServicebotThread).to receive(:auto_ticket).and_call_original
        result = instance.send(:slack_auto_ticket)
        expect(result).to be_nil
      end
    end
  end
end
