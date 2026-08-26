# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Itil::Announcement::SlackHandler do
  include Itil::AnnouncementHelper
  describe '#call' do
    context 'when announcement is not found' do
      it "logs info and returns" do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info)
          .with("uuid=#{Thread.current[:message_uuid]}, class=Itil::Announcement::SlackHandler, params=#{{announcement_id: 'x'}.to_json}")
          .at_least(:once)
        Itil::Announcement::SlackHandler.new(params: {announcement_id: 'x'}).call
      end

      it "doesn't call SendToAudience, SendToChannels" do
        expect(Itil::Announcement::Slack::SendToAudience).not_to receive(:new)
        expect(Itil::Announcement::Slack::SendToChannels).not_to receive(:new)
        Itil::Announcement::SlackHandler.new(params: {announcement_id: 'x'}).call
      end
    end

    context 'when slack_notify is enabled' do
      it 'sends to audience and channels' do
        announcement = generate_announcements(1, 1, additional_config: { slack: { send_as: @agent.email, channel_ids: [12, 12], enabled: true }})
        announcement.save
        expect_any_instance_of(Itil::Announcement::Slack::SendToAudience).to receive(:call).once
        expect_any_instance_of(Itil::Announcement::Slack::SendToChannels).to receive(:call).once
        Itil::Announcement::SlackHandler.new(params: { announcement_id: announcement.id}).call
      end
    end
    context 'when slack_notify is not enabled' do
      it "doesn't call SendToAudience, SendToChannels" do
        announcement = generate_announcements(1, 1)
        announcement.save
        expect_any_instance_of(Itil::Announcement::Slack::SendToAudience).to_not receive(:call)
        expect_any_instance_of(Itil::Announcement::Slack::SendToChannels).to_not receive(:call)
        handler = Itil::Announcement::SlackHandler.new(params: { announcement_id: announcement.id})
        handler.call
      end
    end
  end
end
