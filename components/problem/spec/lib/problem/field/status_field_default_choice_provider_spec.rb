# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Problem::Field::StatusFieldDefaultChoiceProvider, type: :feature do
  subject(:provider) { described_class.new }

  let(:config) { double('FormservModuleConfiguration') }
  let(:account) { double('Account', features_included?: false, id: 1) }

  before do
    allow(account).to receive(:formserv_module_configuration_from_cache)
      .with('Itil::ProblemField')
      .and_return(config)
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#choices' do
    context 'when formserv writes only is enabled' do
      before { allow(config).to receive(:write_mode_formserv_only?).and_return(true) }

      it 'returns choices from DEFAULT_STATUSES' do
        choices = provider.choices
        expected_names = Itil::ProblemConstants::DEFAULT_STATUSES.values.map do |status_name|
          I18n.t("itil.problem.status.#{status_name}")
        end
        expect(choices.map(&:value)).to eq(expected_names)
      end

      it 'returns choices with correct ids' do
        choices = provider.choices
        expect(choices.map(&:display_id)).to eq(Itil::ProblemConstants::DEFAULT_STATUSES.keys)
      end

      it 'returns choices with positions starting at 1' do
        choices = provider.choices
        expect(choices.map(&:position)).to eq((1..choices.length).to_a)
      end

      it 'marks all choices as not deleted and default' do
        choices = provider.choices
        expect(choices).to all(have_attributes(deleted: false, custom: false))
      end

      it 'includes sla_timer from DEFAULT_SLA_TIMER' do
        choices = provider.choices
        choices.each do |choice|
          expected_timer = Itil::ProblemConstants::DEFAULT_SLA_TIMER[choice.display_id]
          expect(choice.choice_options[:sla_timer]).to eq(expected_timer)
        end
      end

      it 'returns FormService::FieldChoices::StatusChoiceTemplate instances' do
        choices = provider.choices
        expect(choices).to all(be_a(::FormService::FieldChoices::StatusChoiceTemplate))
      end
    end

    context 'when formserv writes only is disabled' do
      before { allow(config).to receive(:write_mode_formserv_only?).and_return(false) }

      it 'returns choices from Itil::Status.problem_statuses' do
        status1 = double('Status', id: 1, status_id: 10, name: 'Open', position: 1, deleted: false,
                                   is_default: true, api_name: 'open', sla_timer: :on)
        status2 = double('Status', id: 2, status_id: 20, name: 'Closed', position: 2, deleted: false,
                                   is_default: true, api_name: 'closed', sla_timer: :off)
        allow(Itil::Status).to receive(:problem_statuses).and_return([status1, status2])

        choices = provider.choices
        expect(choices.map(&:value)).to eq(%w[Open Closed])
        expect(choices.map(&:id)).to eq([1, 2])
      end

      it 'preserves status_id in choice_options' do
        status = double('Status', id: 1, status_id: 10, name: 'Open', position: 1, deleted: false,
                                  is_default: true, api_name: 'open', sla_timer: :on)
        allow(Itil::Status).to receive(:problem_statuses).and_return([status])

        choices = provider.choices
        expect(choices.first.choice_options[:display_id]).to eq(10)
      end
    end

    context 'when config is nil' do
      before do
        allow(account).to receive(:formserv_module_configuration_from_cache)
          .with('Itil::ProblemField')
          .and_return(nil)
      end

      it 'falls back to override_choices' do
        allow(Itil::Status).to receive(:problem_statuses).and_return([])
        expect(provider.choices).to eq([])
      end
    end
  end
end
