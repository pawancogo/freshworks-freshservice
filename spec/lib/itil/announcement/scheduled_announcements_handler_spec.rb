# frozen_string_literal: true

require 'spec_helper'

RSpec.describe  do
  let(:account) { double('Account') }
  describe '#call' do
    it 'schedules emails and slack notifications' do
      allow(Account).to receive(:current).and_return(account)
      params = { announcement_id: 1 }
      expect(SidekiqWorker).to receive(:enqueue).with(Itil::Announcement::EmailWorker, params)
      expect(SidekiqWorker).to receive(:enqueue).with(Itil::Announcement::SlackWorker, params)
      Itil::Announcement::ScheduledAnnouncementsHandler.new(params: params).call
    end
  end
end
