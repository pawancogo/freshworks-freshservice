# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Change::RiskManagement::FieldStrategies::Base, type: :unit do
  let(:account) { instance_double(Account) }
  let(:workspace) { instance_double(Workspace) }
  let(:service) do
    instance_double(Change::RiskManagement::FilterComponentSourceData).tap do |s|
      allow(s).to receive(:account).and_return(account)
      allow(s).to receive(:workspace).and_return(workspace)
    end
  end

  let(:strategy_class) do
    Class.new(described_class) do
      def included_categories
        [Change::RiskManagement::Constants::CATEGORY_PROPERTIES]
      end

      def include_risk_assessment_fields?
        false
      end

      def context_type
        'test'
      end
    end
  end

  let(:strategy) { strategy_class.new(service: service) }

  it 'stores service' do
    expect(strategy.service).to eq(service)
  end

  it 'raises for unimplemented included_categories on raw Base' do
    expect { described_class.new(service: service).included_categories }.to raise_error(NotImplementedError, /included_categories/)
  end

  it 'raises for unimplemented include_risk_assessment_fields? on raw Base' do
    expect { described_class.new(service: service).include_risk_assessment_fields? }.to raise_error(NotImplementedError, /include_risk_assessment_fields/)
  end

  it 'raises for unimplemented context_type on raw Base' do
    expect { described_class.new(service: service).context_type }.to raise_error(NotImplementedError, /context_type/)
  end

  describe '#include_field?' do
    it 'allows fields with blank category' do
      expect(strategy.include_field?({ category: '' })).to be(true)
    end

    it 'allows fields whose category is listed' do
      expect(strategy.include_field?({ category: Change::RiskManagement::Constants::CATEGORY_PROPERTIES })).to be(true)
    end

    it 'rejects fields whose category is not listed' do
      expect(strategy.include_field?({ category: Change::RiskManagement::Constants::CATEGORY_DEVOPS })).to be(false)
    end
  end

  it 'no-ops before_populate' do
    expect { strategy.before_populate }.not_to raise_error
  end

  it 'returns response unchanged from default after_populate' do
    resp = [{ name: 'change', choices: [] }]
    expect(strategy.after_populate(resp)).to eq(resp)
  end

  it 'delegates account and workspace to the service' do
    expect(strategy.send(:account)).to eq(account)
    expect(strategy.send(:workspace)).to eq(workspace)
  end
end
