# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Problem::Field::ImpactFieldDefaultChoiceProvider, type: :feature do
  let(:overriden_field) { nil }
  subject(:provider) { described_class.new(overriden_field: overriden_field) }

  let(:config) { double('FormservModuleConfiguration') }

  before do
    allow(Account).to receive_message_chain(:current, :formserv_module_configuration_from_cache)
      .with('Itil::ProblemField')
      .and_return(config)
  end

  describe '#choices' do
    context 'when formserv writes only is enabled' do
      before { allow(config).to receive(:write_mode_formserv_only?).and_return(true) }

      it 'returns default choices from ProblemConstants::IMPACT_KEYS_BY_NAME' do
        choices = provider.choices
        impact_names = Itil::ProblemConstants::IMPACT_KEYS_BY_NAME.keys
        expect(choices.map(&:value)).to eq(impact_names)
      end

      it 'returns choices with correct ids' do
        choices = provider.choices
        impact_ids = Itil::ProblemConstants::IMPACT_KEYS_BY_NAME.values
        expect(choices.map(&:id)).to eq(impact_ids)
      end

      it 'returns choices with positions starting at 1' do
        choices = provider.choices
        expect(choices.map(&:position)).to eq((1..choices.length).to_a)
      end

      it 'marks all choices as not deleted and default' do
        choices = provider.choices
        expect(choices).to all(have_attributes(deleted: false, custom: false))
      end

      it 'generates api_name by parameterizing the name' do
        choices = provider.choices
        choices.each do |choice|
          expect(choice.api_name).to eq(choice.value.parameterize(separator: '_'))
        end
      end

      it 'returns FormService::FieldChoices::Template instances' do
        choices = provider.choices
        expect(choices).to all(be_a(::FormService::FieldChoices::Template))
      end
    end

    context 'when formserv writes only is disabled' do
      before { allow(config).to receive(:write_mode_formserv_only?).and_return(false) }

      context 'when overriden_field has choices' do
        let(:overriden_field) { double('OverridenField', choices: { 'Custom Low' => 10, 'Custom High' => 20 }) }

        it 'returns choices from the overriden field' do
          choices = provider.choices
          expect(choices.map(&:value)).to eq(['Custom Low', 'Custom High'])
        end

        it 'returns choices with ids from the overriden field' do
          choices = provider.choices
          expect(choices.map(&:id)).to eq([10, 20])
        end

        it 'returns choices with positions starting at 2' do
          choices = provider.choices
          expect(choices.first.position).to eq(2)
        end
      end

      context 'when overriden_field is nil' do
        let(:overriden_field) { nil }

        it 'returns an empty array' do
          expect(provider.choices).to eq([])
        end
      end

      context 'when overriden_field has no choices' do
        let(:overriden_field) { double('OverridenField', choices: nil) }

        it 'returns an empty array' do
          expect(provider.choices).to eq([])
        end
      end
    end

    context 'when config is nil' do
      before do
        allow(Account).to receive_message_chain(:current, :formserv_module_configuration_from_cache)
          .with('Itil::ProblemField')
          .and_return(nil)
      end

      it 'falls back to override_choices' do
        expect(provider.choices).to eq([])
      end
    end
  end
end
