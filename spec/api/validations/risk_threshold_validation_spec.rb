# frozen_string_literal: true

require 'spec_helper'

RSpec.describe RiskThresholdValidation, type: :helper do
  let(:valid_mapping) do
    { 1 => [0, 25], 2 => [26, 50], 3 => [51, 75], 4 => [76, 100] }
  end

  def errors_on(mapping)
    v = RiskThresholdValidation.new(change_risk_mapping: mapping)
    v.valid?
    v.errors[:change_risk_mapping]
  end

  it 'passes with a valid continuous mapping' do
    v = RiskThresholdValidation.new(change_risk_mapping: valid_mapping)
    expect(v.valid?).to eq(true)
  end

  it 'passes with valid asymmetric ranges' do
    v = RiskThresholdValidation.new(change_risk_mapping: { 1 => [0, 10], 2 => [11, 30], 3 => [31, 80], 4 => [81, 100] })
    expect(v.valid?).to eq(true)
  end

  it 'passes with string-integer keys' do
    v = RiskThresholdValidation.new(change_risk_mapping: { '1' => [0, 25], '2' => [26, 50], '3' => [51, 75], '4' => [76, 100] })
    expect(v.valid?).to eq(true)
  end

  it 'errors when mapping is nil' do
    msgs = errors_on(nil)
    expect(msgs).to include('is required')
  end

  it 'errors when mapping is empty string' do
    msgs = errors_on('')
    expect(msgs).to include('is required')
  end

  it 'errors when mapping is not a hash' do
    msgs = errors_on([1, 2, 3])
    expect(msgs).to include('must be a hash')
  end

  it 'errors on non-integer keys' do
    mapping = { 'abc' => [0, 25], 2 => [26, 50], 3 => [51, 75], 4 => [76, 100] }
    msgs = errors_on(mapping)
    expect(msgs.first).to match(/keys must be integers.*abc/)
  end

  it 'errors on float keys' do
    mapping = { 1.5 => [0, 25], 2 => [26, 50], 3 => [51, 75], 4 => [76, 100] }
    msgs = errors_on(mapping)
    expect(msgs.first).to match(/keys must be integers/)
  end

  it 'errors when required keys are missing' do
    mapping = { 1 => [0, 25], 2 => [26, 100] }
    msgs = errors_on(mapping)
    expect(msgs.first).to match(/missing required keys.*3.*4/)
  end

  it 'errors when value is not a 2-element array' do
    mapping = valid_mapping.merge(2 => [26])
    msgs = errors_on(mapping)
    expect(msgs.first).to match(/value for key 2 must be an array of 2 integers/)
  end

  it 'errors when value is a scalar' do
    mapping = valid_mapping.merge(3 => 50)
    msgs = errors_on(mapping)
    expect(msgs.first).to match(/value for key 3 must be an array of 2 integers/)
  end

  it 'errors when range values are not integers' do
    mapping = valid_mapping.merge(1 => ['a', 25])
    msgs = errors_on(mapping)
    expect(msgs.first).to match(/values for key 1 must be integers/)
  end

  it 'errors when range values are floats' do
    mapping = valid_mapping.merge(1 => [0.5, 25])
    msgs = errors_on(mapping)
    expect(msgs.first).to match(/values for key 1 must be integers/)
  end

  it 'errors when values exceed score range' do
    mapping = { 1 => [0, 25], 2 => [26, 50], 3 => [51, 75], 4 => [76, 150] }
    msgs = errors_on(mapping)
    expect(msgs.first).to match(/values for key 4 must be within 0-100/)
  end

  it 'errors when values are negative' do
    mapping = { 1 => [-5, 25], 2 => [26, 50], 3 => [51, 75], 4 => [76, 100] }
    msgs = errors_on(mapping)
    expect(msgs.first).to match(/values for key 1 must be within 0-100/)
  end

  it 'errors when start equals end' do
    mapping = valid_mapping.merge(2 => [50, 50])
    msgs = errors_on(mapping)
    expect(msgs.first).to match(/empty or invalid range for key 2/)
  end

  it 'errors when start exceeds end' do
    mapping = valid_mapping.merge(3 => [75, 51])
    msgs = errors_on(mapping)
    expect(msgs.first).to match(/empty or invalid range for key 3/)
  end

  it 'errors when Low does not start at 0' do
    mapping = { 1 => [5, 25], 2 => [26, 50], 3 => [51, 75], 4 => [76, 100] }
    msgs = errors_on(mapping)
    expect(msgs).to include('Low must start at 0')
  end

  it 'errors when Very High does not end at 100' do
    mapping = { 1 => [0, 25], 2 => [26, 50], 3 => [51, 75], 4 => [76, 99] }
    msgs = errors_on(mapping)
    expect(msgs).to include('Very High must end at 100')
  end

  it 'errors when there is a gap between ranges' do
    mapping = { 1 => [0, 25], 2 => [28, 50], 3 => [51, 75], 4 => [76, 100] }
    msgs = errors_on(mapping)
    expect(msgs.first).to match(/Medium must start at Low end \+ 1/)
  end

  it 'errors when ranges overlap' do
    mapping = { 1 => [0, 30], 2 => [26, 50], 3 => [51, 75], 4 => [76, 100] }
    msgs = errors_on(mapping)
    expect(msgs.first).to match(/Medium must start at Low end \+ 1/)
  end

  it 'errors on duplicate boundary points' do
    mapping = { 1 => [0, 25], 2 => [25, 50], 3 => [51, 75], 4 => [76, 100] }
    msgs = errors_on(mapping)
    expect(msgs).to include('end points must be in ascending order with no repeated values')
  end

  context 'build_ranges branch: extra key not in REQUIRED_KEYS' do
    it 'errors when an extra integer key beyond 1-4 is present' do
      mapping = { 1 => [0, 25], 2 => [26, 50], 3 => [51, 75], 4 => [76, 100], 5 => [76, 100] }
      msgs = errors_on(mapping)
      expect(msgs.first).to match(/invalid key: 5/)
    end

    it 'stops processing and returns nil from build_ranges on the first invalid key' do
      mapping = { 1 => [0, 25], 2 => [26, 50], 3 => [51, 75], 4 => [76, 100], 99 => [0, 10] }
      v = RiskThresholdValidation.new(change_risk_mapping: mapping)
      expect(v.valid?).to eq(false)
      expect(v.errors[:change_risk_mapping]).to include(match(/invalid key: 99/))
    end

    it 'errors with multiple extra keys, reporting the first encountered' do
      mapping = { 1 => [0, 25], 2 => [26, 50], 3 => [51, 75], 4 => [76, 100], 5 => [80, 90], 6 => [91, 100] }
      msgs = errors_on(mapping)
      expect(msgs.first).to match(/invalid key: [56]/)
    end
  end

  it 'returns human-readable mapping of risk levels from keys_description' do
    expect(RiskThresholdValidation.keys_description).to eq('1=Low, 2=Medium, 3=High, 4=Very High')
  end
end
