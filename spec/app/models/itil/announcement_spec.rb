# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::Announcement, type: :model do
  include AnnouncementTestHelper

  let(:start_date) { Time.zone.now }
  let(:end_date) { Time.zone.now + 2.days }

  describe '#set_workspace_id' do
    let(:announcement) do
      FactoryBot.create(:announcement, planned_start_date_date: start_date.to_date, planned_start_date_time: start_date.strftime('%H:%M'),
        planned_end_date_date: end_date.to_date, planned_end_date_time: end_date.strftime('%H:%M'), visibility: Itil::Announcement::VISIBILITY_BY_SYMBOL[:everyone])
    end

    context 'when workspace_id is not provided' do
      it 'sets the workspace_id to the primary workspace' do
        expect(announcement.workspace_id).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      end
    end

    context 'when the account mode is msp', account_mode: :msp do
      it 'sets the workspace_id to the global workspace' do
        expect(announcement.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      end
    end
  end
end
