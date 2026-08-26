# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::EventHandlers::CommonMethods, type: :unit do
  let(:account) { Account.current }

  let(:handler_class) do
    Class.new do
      include ServiceBot::EventHandlers::CommonMethods

      attr_reader :params, :workspace_id, :account
      attr_accessor :group_source_flag

      def initialize(params:, workspace_id:, account:)
        @params = params.with_indifferent_access
        @workspace_id = workspace_id
        @account = account
        @group_source_flag = false
      end

      def group_source?
        @group_source_flag
      end

      def user_email
        'notify-target@example.com'
      end
    end
  end

  let(:handler) do
    handler_class.new(
      params: {
        channel_type: 'MS_TEAMS',
        channel_message_id: 'm1'
      },
      workspace_id: 'workspace-uuid',
      account: account
    )
  end

  before do
    account.make_current
    allow(I18n).to receive(:t).with(String).and_return('VA not configured message')
    allow(SidekiqWorker).to receive(:enqueue)
  end

  describe '#notify_va_not_configured' do
    it 'enqueues NotificationsWorker when group_source? is false (lines 40–41)' do
      handler.group_source_flag = false

      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::Message::NotificationsWorker,
        hash_including(
          handler: :va_not_configured,
          user_email: 'notify-target@example.com',
          message: 'VA not configured message'
        )
      )

      handler.send(:notify_va_not_configured)
    end

    it 'returns early when group_source? is true (line 38)' do
      handler.group_source_flag = true

      expect(SidekiqWorker).not_to receive(:enqueue)
      handler.send(:notify_va_not_configured)
    end
  end

  describe '#other_user_involved_in_thread?' do
    it 'returns false immediately when conversation_id is blank (line 71)' do
      blank_conv = handler_class.new(
        params: { channel_type: 'SLACK' },
        workspace_id: 'w',
        account: account
      )

      expect(BaseRedis).not_to receive(:key_exists?)
      expect(blank_conv.send(:other_user_involved_in_thread?)).to be(false)
    end

    it 'queries Redis when conversation_id is derived from channel_message_id' do
      allow(BaseRedis).to receive(:key_exists?).and_return(false)

      expect(handler.send(:other_user_involved_in_thread?)).to be(false)
      conv = handler.send(:conversation_id)
      expected_key = Itil::RedisKeys::THREAD_OTHER_USER_INVOLVED % {
        account_id: account.id,
        conversation_id: conv
      }
      expect(BaseRedis).to have_received(:key_exists?).with(expected_key)
    end
  end

  describe '#skip_agent_studio_advice_for_thread_or_scope_switch?' do
    let(:conv_id) { 'm1' }
    let(:thread_key) do
      Itil::RedisKeys::THREAD_OTHER_USER_INVOLVED % { account_id: account.id, conversation_id: conv_id }
    end
    let(:scope_key) do
      Redis::RedisKeys::VA_SCOPE_SWITCH % { account_id: Account.current, conversation_id: conv_id }
    end

    before do
      allow(Rails.logger).to receive(:info)
    end

    context 'when THREAD_OTHER_USER_INVOLVED is set for the conversation' do
      it 'logs reason=thread_other_user_involved and returns true (MS_TEAMS)' do
        allow(BaseRedis).to receive(:key_exists?).with(thread_key).and_return(true)

        expect(handler.send(:skip_agent_studio_advice_for_thread_or_scope_switch?)).to be(true)
        expect(Rails.logger).to have_received(:info).once.with(
          satisfy do |msg|
            msg.include?('reason=thread_other_user_involved') &&
              msg.include?('(MS_TEAMS)') &&
              msg.include?("account_id=#{account.id}") &&
              msg.include?('workspace_id=workspace-uuid') &&
              msg.include?(conv_id.inspect.to_s)
          end
        )
      end

      it 'includes SLACK channel_type in the log when params say SLACK' do
        slack_handler = handler_class.new(
          params: { channel_type: 'SLACK', channel_message_id: conv_id },
          workspace_id: 'ws-slack',
          account: account
        )
        allow(BaseRedis).to receive(:key_exists?).with(thread_key).and_return(true)

        expect(slack_handler.send(:skip_agent_studio_advice_for_thread_or_scope_switch?)).to be(true)
        expect(Rails.logger).to have_received(:info).with(/skipping Agent Studio advice \(SLACK\) reason=thread_other_user_involved/)
      end
    end

    context 'when only VA scope-switch metadata exists (VA_SCOPE_SWITCH Redis key)' do
      it 'logs reason=va_scope_switch_metadata_present and returns true' do
        allow(BaseRedis).to receive(:key_exists?) do |key|
          next false if key == thread_key

          key == scope_key
        end

        expect(handler.send(:skip_agent_studio_advice_for_thread_or_scope_switch?)).to be(true)
        expect(Rails.logger).to have_received(:info).once.with(
          satisfy do |msg|
            msg.include?('reason=va_scope_switch_metadata_present') &&
              msg.include?(conv_id.inspect.to_s)
          end
        )
      end
    end

    context 'when neither Redis guard is active' do
      it 'returns false and does not log the skip-agent-studio line' do
        allow(BaseRedis).to receive(:key_exists?).and_return(false)

        expect(handler.send(:skip_agent_studio_advice_for_thread_or_scope_switch?)).to be(false)
        expect(Rails.logger).not_to have_received(:info).with(/skipping Agent Studio advice/)
      end
    end
  end
end
