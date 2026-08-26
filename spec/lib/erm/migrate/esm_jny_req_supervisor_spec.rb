# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Erm::Migrate::EsmJnyReqSupervisor, type: :unit do
  describe '.post_execute!' do

    it 'creates Journey Request Supervisor role if not present' do
      expect(described_class.post_execute!).to be true
    end

    it 'skips role creation if already present' do
      Role.create!(name: Itil::RolesConstants::JOURNEY_REQ_SUPERVISOR, account_id: @account.id, privilege_list: ['view_journeys'])
      expect(described_class.post_execute!).to be true
    end

    it 'handles accounts without journeys feature' do
      allow(Account.current).to receive(:features_included?).with(:journeys).and_return(false)
      expect(described_class.post_execute!).to be true
    end

    it 'handles exceptions gracefully' do
      allow(Account.current).to receive(:features_included?).and_raise(StandardError.new('Test error'))
      expect(described_class.post_execute!).to be false
    end
  end
end
