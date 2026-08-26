# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Change::RiskManagement::FieldStrategies::PolicyStrategy, type: :unit do
  let(:service) { instance_double(Change::RiskManagement::FilterComponentSourceData) }
  let(:strategy) { described_class.new(service: service) }

  it 'uses policy categories and context' do
    expect(strategy.included_categories).to eq(Change::RiskManagement::Constants::POLICY_CATEGORIES)
    expect(strategy.include_risk_assessment_fields?).to be(false)
    expect(strategy.context_type).to eq(Change::RiskManagement::Constants::CONTEXT_TYPE_POLICY)
  end

  it 'applies narrow policy filter after populate' do
    resp = [{ name: 'change', choices: [] }]
    filtered = [{ name: 'change', choices: [{ name: 'subject' }] }]
    expect(service).to receive(:apply_narrow_policy_filter!).with(resp).and_return(filtered)
    expect(strategy.after_populate(resp)).to eq(filtered)
  end
end
