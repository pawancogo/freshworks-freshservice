# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::GlobalProblemFormContext, type: :model do
  subject(:context) { described_class.new }

  describe 'class hierarchy' do
    it 'inherits from FormService::FormAccess::BaseFormContext' do
      expect(described_class.superclass).to eq(FormService::FormAccess::BaseFormContext)
    end
  end

  describe 'constants' do
    it 'sets FORM_NAME to global_problem_form' do
      expect(described_class::FORM_NAME).to eq('global_problem_form')
    end

    it 'sets MODULE_ID to global_problem' do
      expect(described_class::MODULE_ID).to eq('global_problem')
    end
  end

  describe '#form_name (inherited from BaseFormContext)' do
    it 'returns the FORM_NAME constant' do
      expect(context.form_name).to eq('global_problem_form')
    end
  end

  describe '#module_id (inherited from BaseFormContext)' do
    it 'returns the MODULE_ID constant' do
      expect(context.module_id).to eq('global_problem')
    end
  end

  describe '#form_class' do
    it 'returns Itil::GlobalProblemForm' do
      expect(context.form_class).to eq(Itil::GlobalProblemForm)
    end
  end

  describe '#get_form' do
    it 'returns the global_problem_form from the account' do
      form = double('GlobalProblemForm')
      account = double('Account', global_problem_form: form)
      expect(context.get_form(account)).to eq(form)
    end
  end

  describe '#build_form' do
    it 'builds a global_problem_form on the account' do
      form = double('GlobalProblemForm')
      account = double('Account')
      allow(account).to receive(:build_global_problem_form).with({ name: 'test' }).and_return(form)

      expect(context.build_form({ name: 'test' }, account)).to eq(form)
    end
  end

  describe '#form_module_key' do
    it 'returns :global_problem_form' do
      expect(context.form_module_key).to eq(:global_problem_form)
    end
  end

  describe '#workspace_id' do
    it 'returns the global workspace display id' do
      expect(context.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end
  end

  describe '#override_create_global? (inherited from BaseFormContext)' do
    it 'returns false' do
      expect(context.override_create_global?).to be false
    end
  end
end
