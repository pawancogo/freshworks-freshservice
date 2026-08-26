# frozen_string_literal: true

require 'rails_helper'

RSpec::describe Seeds::Account::Itsm::ItilSlaPolicy, type: :model do
  let(:sla_policy_class) { described_class.new }

  describe '#seed', account_mode: :itsm do
    it 'should seed the default sla policy in pirmary workspace display id' do
      default_itil_policies = Account.current.sla_policies.default.where.not(parent_entity: [Sla::PolicyConstants::PARENT_ENTITY[:ticket]])
      expect(default_itil_policies.count).to eq(2)
      default_itil_policies.each do |policy|
        expect(policy.workspace_id).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      end
    end

    it 'does not call seed_sla_policy if account is cloned' do
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      sla_policy_class.seed
      expect(sla_policy_class).not_to receive(:seed_sla_policy)
    end
  end
end
