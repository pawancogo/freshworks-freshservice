# frozen_string_literal: true

require 'rails_helper'

RSpec::describe Seeds::Account::Itsm::OlaPolicy, type: :model do
  let(:ola_policy_class) { described_class.new }

  describe '#seed', account_mode: :itsm do
    it 'should seed the default ola policy in global workspace' do
      ola_policies = account.ola_policies.default
      # Check if the default OLA policies are created for all parent entities
      expect(ola_policies.size).to eq(OlaPolicy::Constants::PARENT_ENTITY_VALUE_TO_KEY_MAP.size)
      # check workspace id is primary workspace display id for ola polices
      ola_policies.each do |ola_policy|
        expect(ola_policy.workspace_id).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      end
    end

    it 'does not call seed_sla_policy if account is cloned' do
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      ola_policy_class.seed
      expect(ola_policy_class).not_to receive(:seed_sla_policy)
    end
  end
end
