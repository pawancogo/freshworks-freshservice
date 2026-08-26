# frozen_string_literal: true

require 'spec_helper'

# Simple profile preference fields on User (e.g. time zone, theme) — not account or app settings.
RSpec.describe User, type: :model do
  before do
    @account.make_current
  end

  describe 'profile preferences' do
    describe '#iana_time_zone' do
      let!(:user) { add_agent(@account) }

      it 'returns nil when time_zone is blank' do
        [nil, '', '   '].each do |tz|
          user.update_column(:time_zone, tz)
          expect(user.reload.iana_time_zone).to be_nil
        end
      end

      it 'maps Rails zone name Chennai to Asia/Kolkata' do
        user.update_column(:time_zone, 'Chennai')
        expect(user.reload.iana_time_zone).to eq('Asia/Kolkata')
      end

      it 'returns the stored string when not a known Rails zone name' do
        user.update_column(:time_zone, 'NotARealZone')
        expect(user.reload.iana_time_zone).to eq('NotARealZone')
      end

      it 'returns Asia/Kolkata when time_zone is already IANA Asia/Kolkata' do
        user.update_column(:time_zone, 'Asia/Kolkata')
        expect(user.reload.iana_time_zone).to eq('Asia/Kolkata')
      end
    end
  end
end
