# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Seeds::Account::Msp::ContactGroups, type: :model do
  describe '#call', account_mode: :msp do
    before(:each) { @account.requester_groups.destroy_all }

    it 'seeds MSP contact groups' do
      expect { described_class.call }.to change { ::Itil::RequesterGroup.count }.by(1)
      seeded_group = ::Itil::RequesterGroup.last
      expect(seeded_group.name).to eq('Managers')
    end

    it 'does not seed if account is cloned' do
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      expect { described_class.call }.not_to change { ::Itil::RequesterGroup.count }
    end
  end
end
