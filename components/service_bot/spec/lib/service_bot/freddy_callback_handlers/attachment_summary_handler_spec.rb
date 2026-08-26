# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::AttachmentSummaryHandler do
  let(:dummy_class) do
    Class.new do
      include ServiceBot::FreddyCallbackHandlers::AttachmentSummaryHandler
      attr_accessor :freddy_response, :params, :group_scope

      def initialize(freddy_response, params = {}, group_scope: false)
        @freddy_response = freddy_response
        @params = params
        @group_scope = group_scope
      end

      def group_scope?
        @group_scope
      end
    end
  end

  let(:channel_context) { { channel_type: 'SLACK' } }
  let(:freddy_response) do
    { intent_meta: { attachment_processing_summary: { status: status, unprocessed_attachments: attachments } } }
  end
  let(:params) { { channel_context: channel_context } }
  let(:status) { 'PARTIAL' }
  let(:attachments) { [{ file_name: 'file1.pdf' }, { 'file_name' => 'file2.doc' }] }
  let(:handler) { dummy_class.new(freddy_response, params, group_scope: group_scope) }
  let(:group_scope) { false }

  describe '#attachment_processing_status' do
    it 'returns the processing status' do
      expect(handler.attachment_processing_status).to eq('PARTIAL')
    end
  end

  describe '#unprocessed_attachments' do
    it 'returns the unprocessed attachments' do
      expect(handler.unprocessed_attachments).to eq(attachments)
    end

    context 'when no unprocessed attachments' do
      let(:attachments) { nil }

      it 'returns an empty array' do
        expect(handler.unprocessed_attachments).to eq([])
      end
    end
  end

  describe '#all_attachments_processed?' do
    context 'when status is ALL' do
      let(:status) { 'ALL' }

      it 'returns true' do
        expect(handler.all_attachments_processed?).to be true
      end
    end

    context 'when status is PARTIAL' do
      let(:status) { 'PARTIAL' }

      it 'returns false' do
        expect(handler.all_attachments_processed?).to be false
      end
    end
  end

  describe '#handle_attachment_processing_status' do
    context 'when all attachments are processed' do
      let(:status) { 'ALL' }

      it 'does nothing' do
        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)
        handler.handle_attachment_processing_status
      end
    end

    context 'when there are no unprocessed attachments' do
      let(:attachments) { [] }

      it 'does nothing' do
        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)
        handler.handle_attachment_processing_status
      end
    end

    context 'when there are unprocessed attachments' do
      it 'calls PostMessage with the expected payload' do
        post_message = instance_double(ServiceBot::Actions::PostMessage, call: true)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(
          payload: handler.send(:teams_payload)
        ).and_return(post_message)
        expect(post_message).to receive(:call)
        handler.handle_attachment_processing_status
      end

      it 'calls post_or_update_message when slack streaming is enabled' do
        allow_any_instance_of(Account).to receive(:mee_slack_streaming?).and_return(true)
        allow(handler).to receive(:slack_streaming_enabled?).and_return(true)
        allow(handler).to receive(:dm_scope?).and_return(true)
        expect(handler).to receive(:post_or_update_message).with(
          handler.send(:payload)
        )
        handler.handle_attachment_processing_status
      end

      context 'when MS Teams streaming is enabled' do
        let(:channel_context) { { channel_type: 'MSTEAMS', scope: 'DM' } }
        let(:group_scope) { false }

        it 'uses teams_payload with dm_or_streaming_payload' do
          allow_any_instance_of(Account).to receive(:mee_msteams_streaming?).and_return(true)
          allow(handler).to receive(:dm_scope?).and_return(true)
          allow(handler).to receive(:teams_streaming_enabled?).and_return(true)
          allow(handler).to receive(:dm_or_streaming_payload).and_return({})
          post_message = instance_double(ServiceBot::Actions::PostMessage, call: true)
          expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message)
          handler.handle_attachment_processing_status
        end
      end
    end
  end

  describe '#payload' do
    let(:post_message) { instance_double(ServiceBot::Actions::MessagePayloadFactory) }

    before do
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(post_message)
      allow(post_message).to receive(:public_send).and_return('fake_payload')
      allow(handler).to receive(:dm_or_streaming_payload).and_call_original
    end

    context 'when channel is SLACK and group_scope' do
      let(:channel_context) { { channel_type: 'SLACK' } }
      let(:group_scope) { true }
      let(:status) { 'PARTIAL' }

      it 'uses simple_message template and dm_payload' do
        handler.send(:payload)
        expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
          context: channel_context,
          template: :simple_message,
          template_params: { message: I18n.t('answer_bot.templates.attachments_partially_processed') }
        )
        expect(post_message).to have_received(:public_send).with(:channel_payload)
      end
    end

    context 'when channel is SLACK and dm scope' do
      let(:channel_context) { { channel_type: 'SLACK' } }
      let(:group_scope) { false }
      let(:status) { 'PARTIAL' }

      it 'uses simple_message template and dm_payload' do
        handler.send(:payload)
        expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
          context: channel_context,
          template: :simple_message,
          template_params: { message: I18n.t('answer_bot.templates.attachments_partially_processed') }
        )
        expect(post_message).to have_received(:public_send).with(:dm_payload)
      end
    end

    context 'when channel is MS Teams and group_scope' do
      let(:channel_context) { { channel_type: 'MSTEAMS' } }
      let(:group_scope) { true }
      let(:status) { 'ERROR' }

      it 'uses simple_message_msteams template and channel_payload' do
        handler.send(:payload)
        expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
          context: channel_context,
          template: :simple_message_msteams,
          template_params: { message: I18n.t('answer_bot.templates.attachments_processing_error') }
        )
        expect(post_message).to have_received(:public_send).with(:teams_channel_payload)
      end
    end

    context 'when channel is MS Teams and dm scope' do
      let(:channel_context) { { channel_type: 'MSTEAMS', scope: 'DM' } }
      let(:status) { 'ERROR' }

      it 'uses simple_message_msteams template and teams_dm_payload' do
        handler.send(:payload)
        expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
          context: channel_context,
          template: :simple_message_msteams,
          template_params: { message: I18n.t('answer_bot.templates.attachments_processing_error') }
        )
        expect(post_message).to have_received(:public_send).with(:teams_dm_payload)
      end
    end
  end

  describe '#teams_payload' do
    let(:post_message) { instance_double(ServiceBot::Actions::MessagePayloadFactory) }
    let(:channel_context) { { channel_type: 'MSTEAMS', scope: 'DM' } }
    let(:group_scope) { false }
    let(:status) { 'ERROR' }
    let(:freddy_response) do
      { intent_meta: { attachment_processing_summary: { status: status, unprocessed_attachments: [{file_name: 'file1.pdf'}] } } }
    end
    let(:params) { { channel_context: channel_context } }
    let(:handler) { dummy_class.new(freddy_response, params, group_scope: group_scope) }

    before do
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(post_message)
      allow(post_message).to receive(:public_send).and_return('fake_payload')
      allow(handler).to receive(:dm_or_streaming_payload).and_call_original
    end

    context 'when teams streaming is enabled' do
      it 'uses dm_or_streaming_payload' do
        allow_any_instance_of(Account).to receive(:mee_msteams_streaming?).and_return(true)
        allow(handler).to receive(:dm_scope?).and_return(true)
        handler.send(:teams_payload)
        expect(handler).to have_received(:dm_or_streaming_payload).with(template: :simple_message_msteams, template_params: { message: I18n.t('answer_bot.templates.attachments_processing_error') })
      end

      it 'uses streaming payload when stream is open' do
        allow_any_instance_of(Account).to receive(:mee_msteams_streaming?).and_return(true)
        allow(handler).to receive(:dm_scope?).and_return(true)
        allow(BaseRedis).to receive(:get_key).and_return('stream-xyz')
        handler.send(:teams_payload)
        expect(handler).to have_received(:dm_or_streaming_payload).with(template: :simple_message_msteams, template_params: { message: I18n.t('answer_bot.templates.attachments_processing_error') })
      end
    end

    context 'when teams streaming is disabled' do
      it 'calls payload instead' do
        allow_any_instance_of(Account).to receive(:mee_msteams_streaming?).and_return(false)
        allow(handler).to receive(:payload).and_return('test_payload')
        result = handler.send(:teams_payload)
        expect(result).to eq('test_payload')
        expect(handler).to have_received(:payload)
      end
    end
  end
end
