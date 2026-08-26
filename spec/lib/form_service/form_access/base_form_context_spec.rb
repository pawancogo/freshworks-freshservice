# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FormService::FormAccess::BaseFormContext, type: :feature do
  let(:subclass) do
    Class.new(described_class).tap do |klass|
      klass.const_set(:FORM_NAME, 'test_form')
      klass.const_set(:MODULE_ID, 42)
    end
  end

  subject(:context) { subclass.new }

  describe '#form_name' do
    it 'returns the FORM_NAME constant from the subclass' do
      expect(context.form_name).to eq('test_form')
    end
  end

  describe '#module_id' do
    it 'returns the MODULE_ID constant from the subclass' do
      expect(context.module_id).to eq(42)
    end
  end

  describe '#override_create_global?' do
    it 'returns false by default' do
      expect(context.override_create_global?).to eq(false)
    end
  end

  context 'when called directly without subclass constants' do
    subject(:base_context) { described_class.new }

    it 'raises NameError for form_name when FORM_NAME is not defined' do
      expect { base_context.form_name }.to raise_error(NameError)
    end

    it 'raises NameError for module_id when MODULE_ID is not defined' do
      expect { base_context.module_id }.to raise_error(NameError)
    end

    it 'still returns false for override_create_global?' do
      expect(base_context.override_create_global?).to eq(false)
    end
  end
end
