# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Change::RiskManagement::FieldStrategies::ProfileStrategy, type: :unit do
  let(:service) { instance_double(Change::RiskManagement::FilterComponentSourceData) }
  let(:strategy) { described_class.new(service: service) }

  it 'uses profile context and includes risk assessment fields' do
    expect(strategy.context_type).to eq(Change::RiskManagement::Constants::CONTEXT_TYPE_PROFILE)
    expect(strategy.include_risk_assessment_fields?).to be(true)
  end

  it 'inherits policy categories from PolicyStrategy' do
    expect(strategy.included_categories).to eq(Change::RiskManagement::Constants::POLICY_CATEGORIES)
  end

  it 'returns response unchanged from after_populate (no narrow filter)' do
    resp = [{ name: 'change', choices: [] }]
    expect(service).not_to receive(:apply_narrow_policy_filter!)
    expect(strategy.after_populate(resp)).to eq(resp)
  end
end
