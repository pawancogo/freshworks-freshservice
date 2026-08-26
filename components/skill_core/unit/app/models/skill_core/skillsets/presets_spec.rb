# frozen_string_literal: true

Hash.class_eval { def deep_freeze; each_value { |v| v.each(&:freeze); v.freeze }; freeze; end } unless Hash.method_defined?(:deep_freeze)

unless Object.method_defined?(:present?)
  class Object
    def blank?
      respond_to?(:empty?) ? !!empty? : !self
    end
    def present?
      !strip.empty?;
    end
  end
end

require "#{ROOT}/components/skill_core/lib/skill_core/skillsets/presets"

RSpec.describe SkillCore::Skillsets::Presets, type: :unit do

  before do
    stub_const('::Workspace::Constants::TEMPLATE_TYPE_BY_ID', {
      0 => :global,
      1 => :it,
      2 => :hr,
      3 => :facilities,
      4 => :finance,
      5 => :legal,
      6 => :all_purpose,
      7 => :blank_template
    })
  end

  describe '.presets_for' do
    context 'when workspace has template_type for IT' do
      let(:workspace) { double('Workspace', template_type: 1, preferences: nil) }

      it 'returns IT presets', testID: %w[61808691] do
        result = described_class.presets_for(workspace)

        expect(result).to eq(described_class::PRESETS[:it])
        expect(result).to be_an(Array)
        expect(result.first).to include(:id, :name, :description, :keywords)
      end

      it 'returns 10 IT presets', testID: %w[61808694] do
        result = described_class.presets_for(workspace)

        expect(result.size).to eq(10)
        expect(result.map { |p| p[:name] }).to include('Endpoint Support', 'Network Support')
      end

      it 'returns IT presets with non-empty descriptions', testID: %w[61808695] do
        result = described_class.presets_for(workspace)
        result.each do |preset|
          expect(preset[:description]).to be_present
        end
        expect(result.first[:description]).to eq('Device-level troubleshooting for laptops, desktops, and peripherals.')
      end

      it 'returns IT presets with keywords array per category', testID: %w[61808697] do
        result = described_class.presets_for(workspace)
        result.each do |preset|
          expect(preset[:keywords]).to be_an(Array)
          expect(preset[:keywords]).not_to be_empty
        end
        expect(result.first[:keywords]).to match_array(%w[laptop desktop printer hardware])
      end
    end

    context 'when workspace has template_type for HR' do
      let(:workspace) { double('Workspace', template_type: 2, preferences: nil) }

      it 'returns HR presets', testID: %w[61808701] do
        result = described_class.presets_for(workspace)

        expect(result).to eq(described_class::PRESETS[:hr])
        expect(result.map { |p| p[:name] }).to include('Employee Onboarding', 'Payroll Support')
      end

      it 'returns HR presets with name, description and keywords per category', testID: %w[61808701] do
        result = described_class.presets_for(workspace)
        result.each do |preset|
          expect(preset[:name]).to be_present
          expect(preset[:description]).to be_present
          expect(preset[:keywords]).to be_an(Array)
          expect(preset[:keywords]).not_to be_empty
        end
        onboarding = result.find { |p| p[:name] == 'Employee Onboarding' }
        expect(onboarding[:keywords]).to include('onboarding', 'new joiner', 'induction', 'documents')
      end
    end

    context 'when workspace has template_type for facilities' do
      let(:workspace) { double('Workspace', template_type: 3, preferences: nil) }

      it 'returns facilities presets' do
        result = described_class.presets_for(workspace)

        expect(result).to eq(described_class::PRESETS[:facilities])
        expect(result.map { |p| p[:name] }).to include('Workspace Access', 'Maintenance Requests')
      end
    end

    context 'when workspace has template_type for finance' do
      let(:workspace) { double('Workspace', template_type: 4, preferences: nil) }

      it 'returns finance presets' do
        result = described_class.presets_for(workspace)

        expect(result).to eq(described_class::PRESETS[:finance])
        expect(result.map { |p| p[:name] }).to include('Accounts Payable', 'Taxation')
      end
    end

    context 'when workspace has template_type for legal' do
      let(:workspace) { double('Workspace', template_type: 5, preferences: nil) }

      it 'returns legal presets' do
        result = described_class.presets_for(workspace)

        expect(result).to eq(described_class::PRESETS[:legal])
        expect(result.map { |p| p[:name] }).to include('Contract Drafting', 'NDA & Confidentiality')
      end
    end

    context 'when workspace template_type maps to unknown preset key (all_purpose)' do
      let(:workspace) { double('Workspace', template_type: 6, preferences: nil) }

      it 'returns empty presets' do
        result = described_class.presets_for(workspace)

        expect(result).to eq([])
      end
    end

    context 'when preset_key is nil when there is no maping template or business_function)' do
      let(:workspace) { double('Workspace', template_type: 99, preferences: {}) }

      it 'returns empty presets' do
        expect(described_class.presets_for(workspace)).to eq([])
      end
    end

    context 'when workspace template_type is global' do
      let(:workspace) { double('Workspace', template_type: 0, preferences: nil) }

      it 'returns empty presets' do
        result = described_class.presets_for(workspace)

        expect(result).to eq([])
      end
    end

    context 'when workspace has preferences with business_function' do
      let(:workspace) do
        double('Workspace', template_type: 1, preferences: { 'business_function' => 'hr' })
      end

      it 'uses business_function over template_type and returns HR presets' do
        result = described_class.presets_for(workspace)

        expect(result).to eq(described_class::PRESETS[:hr])
      end
    end

    context 'when workspace has preferences with business_function (string key)' do
      let(:workspace) do
        double('Workspace', template_type: 1, preferences: { 'business_function' => 'facilities' })
      end

      it 'uses business_function and returns facilities presets' do
        result = described_class.presets_for(workspace)

        expect(result).to eq(described_class::PRESETS[:facilities])
      end
    end

    context 'when workspace preferences is nil' do
      let(:workspace) { double('Workspace', template_type: 1, preferences: nil) }

      it 'safely uses template_type without error' do
        expect { described_class.presets_for(workspace) }.not_to raise_error
      end
    end

    context 'all five workspace presets' do
      it 'returns distinct presets for IT, HR, facilities, finance, and legal', testID: %w[61808692] do
        it_ws = double('Workspace', template_type: 1, preferences: nil)
        hr_ws = double('Workspace', template_type: 2, preferences: nil)
        facilities_ws = double('Workspace', template_type: 3, preferences: nil)
        finance_ws = double('Workspace', template_type: 4, preferences: nil)
        legal_ws = double('Workspace', template_type: 5, preferences: nil)

        expect(described_class.presets_for(it_ws)).to eq(described_class::PRESETS[:it])
        expect(described_class.presets_for(hr_ws)).to eq(described_class::PRESETS[:hr])
        expect(described_class.presets_for(facilities_ws)).to eq(described_class::PRESETS[:facilities])
        expect(described_class.presets_for(finance_ws)).to eq(described_class::PRESETS[:finance])
        expect(described_class.presets_for(legal_ws)).to eq(described_class::PRESETS[:legal])
      end
    end

    context 'preset structure' do
      let(:workspace) { double('Workspace', template_type: 1, preferences: nil) }

      it 'each preset has id, name, description, keywords' do
        result = described_class.presets_for(workspace)

        result.each do |preset|
          expect(preset).to have_key(:id)
          expect(preset).to have_key(:name)
          expect(preset).to have_key(:description)
          expect(preset).to have_key(:keywords)
          expect(preset[:keywords]).to be_an(Array)
        end
      end
    end
  end
end
