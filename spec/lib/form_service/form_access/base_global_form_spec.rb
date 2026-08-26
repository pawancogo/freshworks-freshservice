# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FormService::FormAccess::BaseGlobalForm, type: :feature do
  describe 'WORKSPACE_SCOPE' do
    it 'is set to global' do
      expect(described_class::WORKSPACE_SCOPE).to eq('global')
    end

    it 'is frozen' do
      expect(described_class::WORKSPACE_SCOPE).to be_frozen
    end
  end

  describe 'included behavior', type: :model do
    let(:form_class) { Itil::GlobalProblemForm }
    subject(:form) { form_class.new }

    describe '#global_field?' do
      it 'returns true' do
        expect(form.global_field?).to eq(true)
      end
    end

    describe '#workspace_id' do
      it 'returns the global workspace display id' do
        expect(form.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      end
    end

    describe '#blueprint' do
      it 'returns Itil::CustomFormFieldBlueprint' do
        expect(form.blueprint).to eq(Itil::CustomFormFieldBlueprint)
      end
    end

    describe '#fields' do
      it 'accepts an exclude_fields keyword argument' do
        expect(form.method(:fields).parameters).to include([:key, :exclude_fields])
      end
    end
  end
end
