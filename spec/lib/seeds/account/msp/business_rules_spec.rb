# frozen_string_literal: true

require 'rails_helper'

RSpec::describe Seeds::Account::Msp::BusinessRules, type: :model do

  before_all do
    @account = @account.make_current
  end

  let(:account) { @account  }
  let(:seeder) { described_class.new }

  describe '#seed' do
    subject(:seed) { seeder.seed }

    context 'when the account is a cloned account' do
      before do
        allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      end

      it 'does not create any business rule' do
        expect { seed }.not_to change(BusinessRule, :count)
      end
    end

    context 'when the account is not a cloned account' do
      before do
        allow_any_instance_of(Account).to receive(:cloned_account?).and_return(false)
        allow_any_instance_of(Account).to receive(:br_system_action_enabled?).and_return(true)
      end

      it 'creates the business rule with the correct attributes' do
        seed
        rule = BusinessRule.find_by(name: 'Mandate resolution note on resolving tickets', account_id: account.id)

        expect(rule).to have_attributes(
                          account_id: account.id,
                          module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
                          user_type: BusinessRules::Constants::USER_TYPE[:agent],
                          form_type: BusinessRules::Constants::FORM_TYPE[:edit_form],
                          rule_type: BusinessRules::Constants::RULE_TYPE[:both],
                          state: BusinessRules::Constants::STATE[:inactive],
                          position: 1,
                          flags: BusinessRules::Constants::FLAGS[:is_reversible] | BusinessRules::Constants::FLAGS[:has_default_form_action],
                          workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        )
      end
    end

    context 'when br_system_action_enabled? is false' do
      before do
        allow_any_instance_of(Account).to receive(:cloned_account?).and_return(false)
        allow_any_instance_of(Account).to receive(:br_system_action_enabled?).and_return(false)
      end

      it 'does not create any business rule' do
        expect { seeder.seed }.not_to change(BusinessRule, :count)
      end
    end

    context 'when cloned_account? is false and br_system_action_enabled? is true' do
      before do
        allow_any_instance_of(Account).to receive(:cloned_account?).and_return(false)
        allow_any_instance_of(Account).to receive(:br_system_action_enabled?).and_return(true)
      end

      it 'creates the business rule with the correct attributes' do
        seeder.seed
        rule = BusinessRule.find_by(name: 'Mandate resolution note on resolving tickets', account_id: account.id)

        expect(rule).to have_attributes(
                          account_id: account.id,
                          module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
                          user_type: BusinessRules::Constants::USER_TYPE[:agent],
                          form_type: BusinessRules::Constants::FORM_TYPE[:edit_form],
                          rule_type: BusinessRules::Constants::RULE_TYPE[:both],
                          state: BusinessRules::Constants::STATE[:inactive],
                          position: 1,
                          flags: BusinessRules::Constants::FLAGS[:is_reversible] | BusinessRules::Constants::FLAGS[:has_default_form_action],
                          workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                        )
      end
    end
  end
end
