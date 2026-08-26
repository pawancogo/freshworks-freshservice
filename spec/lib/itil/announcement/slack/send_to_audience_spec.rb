# frozen_string_literal: true

require 'spec_helper'

describe Itil::Announcement::Slack::SendToAudience do
  let(:announcement) { double('announcement', audience: [user1, user2], slack_configs: { channel_ids: ["12345"], send_as: nil }) }
  let(:user1) { double('user1', email: 'user1@example.com') }
  let(:user2) { double('user2', email: 'user2@example.com') }
  let(:post_message) { double('post_message', call: nil) }

  subject { described_class.new(announcement: announcement) }

  before do
    allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message)
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(double('payload_factory', dm_payload: {}))
  end

  describe '#call' do
    it 'calls PostMessage for each user in the announcement audience' do
      expect(ServiceBot::Actions::PostMessage).to receive(:new).twice
      subject.call
    end

    it 'calls MessagePayloadFactory with the correct template params' do
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        context: { user_email: user1.email, channel_type: 'slack' },
        template: :send_announcement,
        template_params: { announcement: announcement }
      ).ordered
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        context: { user_email: user2.email, channel_type: 'slack' },
        template: :send_announcement,
        template_params: { announcement: announcement }
      ).ordered

      subject.call
    end

    it 'calls PostMessage with the correct payload for each user' do
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(double('payload_factory', dm_payload: { foo: 'bar' }))
      allow(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { foo: 'bar' }).and_return(post_message)
      expect(post_message).to receive(:call).twice
      subject.call
    end
    it 'delays the request when max requests count is reached' do
      stub_const('Itil::Announcement::Slack::SendToAudience::DELAY', 1.second)
      stub_const('Itil::Announcement::Slack::SendToAudience::MAX_REQUESTS', 1)
      announcement = instance_double(Itil::Announcement, audience: [user1, user2], slack_configs: { channel_ids: ["12345"], send_as: nil })
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(double('payload_factory', dm_payload: { foo: 'bar' })).at_least(:once)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { foo: 'bar' }).and_return(post_message).at_least(:once)
      allow(Object).to receive(:sleep).with(Itil::Announcement::Slack::SendToAudience::DELAY)
      Itil::Announcement::Slack::SendToAudience.new(announcement: announcement).call
    end
  end
end
