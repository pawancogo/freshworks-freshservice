# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Seeds::Account::Msp::EmailNotifications, type: :model do

  context 'when current account is not a cloned account' do
    it 'seeds EmailNotification' do
      expect(Itil::EmailNotification).to receive(:seed_many).exactly(4).times
      described_class.call
    end
  end
end
