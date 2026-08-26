# frozen_string_literal: true
# spec/service_bot/experience_handler/slack/slack_emoji_helper_spec.rb
require 'rails_helper'

RSpec.describe ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper do
  let(:params) { { some_key: 'some_value' } }
  let(:emoji_name) { 'smile' }
  let(:helper) { described_class.new(params: params, emoji_name: emoji_name) }
  let(:post_emoji_action) { double('ServiceBot::Actions::PostEmoji') }

  describe '#initialize' do
    it 'initializes with params and emoji_name' do
      expect(helper.instance_variable_get(:@params)).to eq(params)
      expect(helper.instance_variable_get(:@emoji_name)).to eq(emoji_name)
    end
  end

  describe '#call' do
    context 'when post_emoji? returns true' do
      it 'calls ServiceBot::Actions::PostEmoji' do
        allow(helper).to receive(:post_emoji?).and_return(true)
        allow(helper).to receive(:emoji_thread_payload).and_return(
          body: {
            act_as: "bot",
            realm_emoji_identifier: "smile",
            realm: "slack",
            realm_channel_id: "A123"
          },
          thread_id: 123
        )

        allow(ServiceBot::Actions::PostEmoji).to receive(:new).with(
          payload: {
            body: {
              act_as: "bot",
              realm_emoji_identifier: "smile",
              realm: "slack",
              realm_channel_id: "A123"
            },
            thread_id: 123
          }
        ).and_return(post_emoji_action)

        allow(post_emoji_action).to receive(:call)
        expect(post_emoji_action).to receive(:call)
        helper.call
      end
    end

    context 'when post_emoji? returns false' do
      it 'does not call ServiceBot::Actions::PostEmoji' do
        allow(helper).to receive(:post_emoji?).and_return(false)
        allow(ServiceBot::Actions::PostEmoji).to receive(:new).and_return(post_emoji_action)
        expect(post_emoji_action).not_to receive(:call)
        helper.call
      end
    end
  end

  describe '#emoji_payload' do
    it 'returns the correct payload' do
      allow(helper).to receive(:slack_channel_id).and_return('channel_id')
      expected_payload = {
        act_as: 'bot',
        realm_emoji_identifier: emoji_name,
        realm: 'slack',
        realm_channel_id: 'channel_id',
        realm_workspace_id: nil
      }
      expect(helper.emoji_payload).to eq(expected_payload)
    end
  end

  describe '#emoji_thread_payload' do
    it 'returns the correct thread payload' do
      allow(helper).to receive(:parent_message_ts).and_return('thread_id')
      expected_payload = {
        body: helper.emoji_payload,
        thread_id: 'thread_id'
      }
      expect(helper.emoji_thread_payload).to eq(expected_payload)
    end
  end

  describe '#post_emoji?' do
    context 'when all conditions are met' do
      it 'returns true' do
        allow(Account).to receive_message_chain(:current, :mee_slack_reactions_write?).and_return(true)
        allow(Account).to receive_message_chain(:current, :va_summarize_enabled?).and_return(true)
        slack_app = double('Integrations::InstalledApplication', configs: {'inputs' => {'version' => 4}} )
        allow(Account).to receive_message_chain(:current, :slack_app).and_return(slack_app)
        expect(helper.post_emoji?).to be true
      end
    end

    context 'when any condition is not met' do
      it 'returns false' do
        allow(Account).to receive_message_chain(:current, :mee_slack_reactions_write?).and_return(false)
        expect(helper.post_emoji?).to be false
      end
    end
  end
end
