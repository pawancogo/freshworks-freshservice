# frozen_string_literal: true

require 'rails_helper'
require_relative '../../../../../helpers/a3_static_action_params_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Portal::StaticActions::ShowMyApprovals, type: :unit do
  include A3StaticActionParamsHelper

  describe '#call' do
    it 'posts message to RTS' do
      params = params_with_approvals([sample_approval_data])

      expect_any_instance_of(ServiceBot::Rts::PushToRts).to receive(:call).once
      described_class.new(params: params).call
    end

    it 'posts message to RTS when no approvals' do
      params = params_without_approvals

      expect_any_instance_of(ServiceBot::Rts::PushToRts).to receive(:call).once
      described_class.new(params: params).call
    end
  end

  describe '#message_payload' do
    context 'when approvals are present' do
      let(:params) { params_with_approvals([sample_approval_data]) }
      let(:intent) { described_class.new(params: params) }

      it 'has mime_type card/approvals' do
        payload = intent.send(:message_payload)
        expect(payload[:mime_type]).to eq('card/approvals')
      end

      it 'includes approval items in content' do
        payload = intent.send(:message_payload)
        content = JSON.parse(payload[:content])

        expect(content['type']).to eq('approvals')
        expect(content['items'].length).to eq(1)
        expect(content['items'].first['title']).to eq('VPN not working')
        expect(content['items'].first['actions'].map { |action| action['id'] }).to contain_exactly(
          'FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_APPROVE',
          'FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_REJECT'
        )
      end

      it 'includes action_buttons in metadata actions' do
        payload = intent.send(:message_payload)
        actions = payload[:metadata][:actions]

        expect(actions.length).to eq(1)
        expect(actions.first[:id]).to eq('FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_APPROVALS')
        expect(actions.first[:type]).to eq('button')
      end

      it 'includes summary_text from approvals_found_text' do
        payload = intent.send(:message_payload)
        content = JSON.parse(payload[:content])

        user_name = User.current&.first_name(strip: true).to_s
        expected = I18n.t('answer_bot.approvals_show_message', user_name: user_name)
        expect(content['summary_text']).to eq(expected)
      end

      context 'when User.current is nil' do
        it 'uses an empty string as user_name in approvals_found_text' do
          allow(User).to receive(:current).and_return(nil)
          intent = described_class.new(params: params)

          payload = intent.send(:message_payload)
          content = JSON.parse(payload[:content])

          expected = I18n.t('answer_bot.approvals_show_message', user_name: '')
          expect(content['summary_text']).to eq(expected)
        end
      end
    end

    context 'when no approvals' do
      let(:params) { params_without_approvals }
      let(:intent) { described_class.new(params: params) }

      it 'has mime_type text/md' do
        payload = intent.send(:message_payload)
        expect(payload[:mime_type]).to eq('text/md')
      end

      it 'includes no_approvals summary_text' do
        payload = intent.send(:message_payload)
        content = JSON.parse(payload[:content])

        expect(content['summary_text']).to eq(I18n.t('answer_bot.all_caught_up'))
        expect(content['type']).to eq('message')
        expect(content['items']).to eq([])
      end

      it 'does not include actions in metadata' do
        payload = intent.send(:message_payload)
        expect(payload[:metadata]).not_to have_key(:actions)
      end
    end
  end

  describe '#action_buttons' do
    it 'returns the all-approvals button' do
      params = params_with_approvals([sample_approval_data])
      intent = described_class.new(params: params)

      buttons = intent.send(:action_buttons)

      expect(buttons.length).to eq(1)
      expect(buttons.first).to eq(
        id: 'FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_APPROVALS',
        type: 'button',
        text: I18n.t('integrations.portal_template.all_approvals'),
        data: {}
      )
    end
  end

  describe 'end-to-end payload structure' do
    let(:approvals) { [sample_approval_data, sample_approval_data(id: 502, approvable: { id: 102, subject: 'Email issue', human_display_id: '#SR-102', type: 'Helpdesk::Ticket' })] }
    let(:params) { params_with_approvals(approvals) }
    let(:intent) { described_class.new(params: params) }

    it 'builds a complete valid RTS payload with multiple approvals' do
      payload = intent.send(:message_payload)

      expect(payload[:mime_type]).to eq('card/approvals')
      expect(payload[:message_id]).to eq('req-456')

      content = JSON.parse(payload[:content])
      expect(content['items'].length).to eq(2)
      expect(content['items'].map { |i| i['id'] }).to contain_exactly(501, 502)

      meta = payload[:metadata]
      expect(meta[:trace_id]).to eq('req-456')
      expect(meta[:conversation_id]).to eq('conv-123')
      expect(meta[:actions].length).to eq(1)
      expect(meta[:annotations].length).to eq(1)
    end
  end
end
