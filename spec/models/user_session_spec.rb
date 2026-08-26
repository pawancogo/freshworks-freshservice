# frozen_string_literal: true

require 'rails_helper'

RSpec.describe UserSession, type: :model do
  setup :activate_authlogic

  describe '#active_status' do
    context 'when attempted_record is nil' do
      it 'returns true without validating active state' do
        session = described_class.new
        allow(session).to receive(:attempted_record).and_return(nil)

        expect(session.send(:active_status)).to be true
        expect(session.errors[:base]).to be_empty
      end
    end

    context 'when Account.current indicates Aloha signup is complete' do
      it 'returns true without validating user active state' do
        account = instance_double(Account, id: 1, aloha_signup?: true)
        allow(Account).to receive(:current).and_return(account)

        inactive_user = instance_double(User, id: 2, active?: false)
        session = described_class.new
        allow(session).to receive(:attempted_record).and_return(inactive_user)

        expect(session.send(:active_status)).to be true
        expect(session.errors[:base]).to be_empty
      end
    end
  end
end
