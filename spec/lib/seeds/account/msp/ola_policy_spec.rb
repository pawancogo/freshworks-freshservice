# frozen_string_literal: true

require 'rails_helper'

RSpec::describe Seeds::Account::Msp::OlaPolicy, type: :model do
  let(:ola_policy_class) { described_class.new }

  describe '#seed', account_mode: :msp do
    it 'should seed the default ola policy in global workspace' do
      ticket_ola_policy = account.ola_policies.default.where(parent_entity: ::OlaPolicy::Constants::PARENT_ENTITY_VALUE_TO_KEY_MAP['ticket']).first
      expect(ticket_ola_policy.workspace_id).eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end

    it 'does not call seed_sla_policy if account is cloned' do
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      ola_policy_class.seed
      expect(ola_policy_class).not_to receive(:seed_sla_policy)
    end
  end
end
