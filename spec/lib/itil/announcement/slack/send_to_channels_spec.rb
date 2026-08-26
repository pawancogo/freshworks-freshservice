# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Itil::Announcement::Slack::SendToChannels do
  describe "#call" do
    def announcement_double(double_params = {})
      default_double_params = {
        slack_configs: { channel_ids: ["12345"], send_as: nil },
        title: 'Sample Announcement',
        first_post: double('post', body_html: '<div>Sample Announcement</div>'),
        user: double("User", name: 'Sample User'),
        planned_start_date: Time.zone.now
      }
      double("Announcement", default_double_params.deep_merge(double_params))
    end
    def message_payload_double(double_params = {})
      default_double_params = {
        channel_payload: {
          is_markdown: false,
          body: {},
          realm: "slack",
          realm_thread_id: nil,
          group_id: "12345",
          act_as: "bot"
        }
      }
      double('MessagePayloadFactory', default_double_params.deep_merge(double_params))
    end
    def post_message_double
      double('PostMessage', call: nil)
    end
    it "sends the announcement to each Slack channel in the list" do
      announcement = announcement_double
      expected_message_factory_payload = {
        context: {
          group_id: "12345",
          channel_type: "slack",
          act_as: :bot,
        },
        template: :send_announcement,
        template_params: {
          announcement: announcement,
          act_as: :bot
        }
      }
      message_payload = message_payload_double
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(expected_message_factory_payload).and_return(message_payload)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: message_payload.channel_payload, send_as: nil).and_return(post_message_double)
      Itil::Announcement::Slack::SendToChannels.new(announcement: announcement).call
    end

    context "when send_as is set to user" do
      it "sends the announcement as a user" do
        announcement = announcement_double(slack_configs: {send_as: 'dummy@dummy.com'})
        expected_message_factory_payload = {
          context: {
            group_id: "12345",
            channel_type: "slack",
            act_as: :user,
          },
          template: :send_announcement,
          template_params: {
            announcement: announcement,
            act_as: :user
          }
        }
        message_payload = message_payload_double(channel_payload: { act_as: :user })
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(expected_message_factory_payload).and_return(message_payload)
        allow(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: message_payload.channel_payload, send_as: 'dummy@dummy.com').and_return(post_message_double)
        Itil::Announcement::Slack::SendToChannels.new(announcement: announcement).call
      end
    end
  end
end
