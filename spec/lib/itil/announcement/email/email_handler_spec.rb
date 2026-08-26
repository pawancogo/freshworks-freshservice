# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Itil::Announcement::EmailHandler do
  include Itil::AnnouncementHelper
  describe '#call' do
    context 'when announcement is not found' do
      it 'logs info and returns' do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info)
          .with("uuid=#{Thread.current[:message_uuid]}, class=Itil::Announcement::EmailHandler, params=#{{announcement_id: 'x'}.to_json}")
          .at_least(:once)
        Itil::Announcement::EmailHandler.new(params: {announcement_id: 'x'}).call
      end

      it 'returns without calling send to audience' do
        Itil::Announcement::EmailHandler.new(params: { announcement_id: 'x'})
        expect_any_instance_of(Itil::Announcement::Email::SendToAudience).to_not receive(:call)
      end
    end
    context 'when send email is true' do
      it 'sends email to audience' do
        announcement = generate_announcements(1, 1)
        announcement.send_email = true
        announcement.save
        expect_any_instance_of(Itil::Announcement::Email::SendToAudience).to receive(:call).once
        Itil::Announcement::EmailHandler.new(params: { announcement_id: announcement.id}).call
      end
    end
    context 'when send email is false' do
      it 'returns without calling send to audience' do
        announcement = generate_announcements(1, 1)
        announcement.send_email = false
        announcement.save
        expect_any_instance_of(Itil::Announcement::Email::SendToAudience).to_not receive(:call)
        Itil::Announcement::EmailHandler.new(params: { announcement_id: announcement.id})
      end
    end
  end
end
