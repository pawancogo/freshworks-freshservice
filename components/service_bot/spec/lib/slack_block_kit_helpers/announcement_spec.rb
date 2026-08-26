# frozen_string_literal: true

require 'spec_helper'
RSpec.describe SlackBlockKitHelpers::Announcement do
  describe '#self.posted_by' do
    it 'returns the posted by markdown' do
      announcement = double('announcement',
        user: double('user',  name: 'Support'),
        planned_start_date: Time.zone.now
      )
      expect(SlackBlockKitHelpers::Announcement.posted_by(announcement)).to eq("*Posted by:* Support")
    end
  end
end
