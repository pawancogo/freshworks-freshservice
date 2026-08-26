# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe XlaScore::XlaScoreLevelValidation, type: :model do
  let(:valid_levels) do
    {
      poor: { lower_bound: 0, upper_bound: 25 },
      average: { lower_bound: 26, upper_bound: 50 },
      good: { lower_bound: 51, upper_bound: 75 },
      excellent: { lower_bound: 76, upper_bound: 100 }
    }
  end

  def build_validator(levels)
    described_class.new(xla_score_levels: levels)
  end

  describe 'valid input' do
    it 'passes with default levels' do
      expect(build_validator(valid_levels)).to be_valid
    end

    it 'passes with custom ranges covering 0-100' do
      custom = {
        poor: { lower_bound: 0, upper_bound: 20 },
        average: { lower_bound: 21, upper_bound: 50 },
        good: { lower_bound: 51, upper_bound: 80 },
        excellent: { lower_bound: 81, upper_bound: 100 }
      }
      expect(build_validator(custom)).to be_valid
    end
  end

  describe 'band configuration presence' do
    it 'rejects nil input' do
      validator = build_validator(nil)
      expect(validator).not_to be_valid
      expect(validator.errors[:xla_score_levels]).to include('Band configuration must be provided')
    end

    it 'rejects empty hash' do
      validator = build_validator({})
      expect(validator).not_to be_valid
      expect(validator.errors[:xla_score_levels]).to include('Band configuration must be provided')
    end

    it 'rejects fewer than 4 levels' do
      incomplete = valid_levels.except(:excellent)
      validator = build_validator(incomplete)
      expect(validator).not_to be_valid
      expect(validator.errors[:xla_score_levels].join).to include('exactly 4 levels')
    end

    it 'rejects more than 4 levels' do
      extra = valid_levels.merge(extra: { lower_bound: 101, upper_bound: 200 })
      validator = build_validator(extra)
      expect(validator).not_to be_valid
      expect(validator.errors[:xla_score_levels].join).to include('exactly 4 levels')
    end
  end

  describe 'level key validation' do
    it 'rejects invalid level keys' do
      invalid = valid_levels.except(:poor).merge(bad: { lower_bound: 0, upper_bound: 25 })
      validator = build_validator(invalid)
      expect(validator).not_to be_valid
      expect(validator.errors[:xla_score_levels].join).to include('poor, average, good, excellent')
    end

    it 'rejects incorrect key order' do
      wrong_order = {
        average: { lower_bound: 26, upper_bound: 50 },
        poor: { lower_bound: 0, upper_bound: 25 },
        good: { lower_bound: 51, upper_bound: 75 },
        excellent: { lower_bound: 76, upper_bound: 100 }
      }
      validator = build_validator(wrong_order)
      expect(validator).not_to be_valid
      expect(validator.errors[:xla_score_levels].join).to include('exact order')
    end
  end

  describe 'numeric range validation' do
    it 'rejects non-integer lower_bound' do
      bad = valid_levels.merge(poor: { lower_bound: 'abc', upper_bound: 25 })
      validator = build_validator(bad)
      expect(validator).not_to be_valid
      expect(validator.errors[:xla_score_levels]).to include('Please enter valid numeric ranges for each band.')
    end

    it 'rejects non-integer upper_bound' do
      bad = valid_levels.merge(average: { lower_bound: 26, upper_bound: nil })
      validator = build_validator(bad)
      expect(validator).not_to be_valid
      expect(validator.errors[:xla_score_levels]).to include('Please enter valid numeric ranges for each band.')
    end

    it 'rejects negative lower_bound' do
      bad = valid_levels.merge(poor: { lower_bound: -5, upper_bound: 25 })
      validator = build_validator(bad)
      expect(validator).not_to be_valid
      expect(validator.errors[:xla_score_levels]).to include('Please enter valid numeric ranges for each band.')
    end

    it 'rejects upper_bound exceeding 100' do
      bad = valid_levels.merge(excellent: { lower_bound: 76, upper_bound: 150 })
      validator = build_validator(bad)
      expect(validator).not_to be_valid
      expect(validator.errors[:xla_score_levels]).to include('Please enter valid numeric ranges for each band.')
    end

    it 'rejects lower_bound > upper_bound' do
      bad = valid_levels.merge(poor: { lower_bound: 30, upper_bound: 10 })
      validator = build_validator(bad)
      expect(validator).not_to be_valid
      expect(validator.errors[:xla_score_levels]).to include('Please enter valid numeric ranges for each band.')
    end

    it 'rejects lower_bound == upper_bound' do
      bad = valid_levels.merge(good: { lower_bound: 53, upper_bound: 53 })
      validator = build_validator(bad)
      expect(validator).not_to be_valid
      expect(validator.errors[:xla_score_levels]).to include('Please enter valid numeric ranges for each band.')
    end
  end

  describe 'coverage validation' do
    it 'rejects overlapping ranges' do
      overlapping = {
        poor: { lower_bound: 0, upper_bound: 60 },
        average: { lower_bound: 55, upper_bound: 75 },
        good: { lower_bound: 76, upper_bound: 90 },
        excellent: { lower_bound: 91, upper_bound: 100 }
      }
      validator = build_validator(overlapping)
      expect(validator).not_to be_valid
      expect(validator.errors[:xla_score_levels]).to include('Score ranges cannot overlap between bands.')
    end

    it 'rejects gaps in ranges' do
      gapped = {
        poor: { lower_bound: 0, upper_bound: 20 },
        average: { lower_bound: 30, upper_bound: 50 },
        good: { lower_bound: 51, upper_bound: 75 },
        excellent: { lower_bound: 76, upper_bound: 100 }
      }
      validator = build_validator(gapped)
      expect(validator).not_to be_valid
      expect(validator.errors[:xla_score_levels]).to include('Score range must cover 0-100 without gaps.')
    end

    it 'rejects incomplete coverage not starting at 0' do
      no_zero = {
        poor: { lower_bound: 1, upper_bound: 25 },
        average: { lower_bound: 26, upper_bound: 50 },
        good: { lower_bound: 51, upper_bound: 75 },
        excellent: { lower_bound: 76, upper_bound: 100 }
      }
      validator = build_validator(no_zero)
      expect(validator).not_to be_valid
      expect(validator.errors[:xla_score_levels]).to include('Score range must cover 0-100 without gaps.')
    end

    it 'rejects incomplete coverage not ending at 100' do
      no_hundred = {
        poor: { lower_bound: 0, upper_bound: 25 },
        average: { lower_bound: 26, upper_bound: 50 },
        good: { lower_bound: 51, upper_bound: 75 },
        excellent: { lower_bound: 76, upper_bound: 90 }
      }
      validator = build_validator(no_hundred)
      expect(validator).not_to be_valid
      expect(validator.errors[:xla_score_levels]).to include('Score range must cover 0-100 without gaps.')
    end
  end

  describe 'early exit behavior' do
    it 'stops at level key errors without running range validation' do
      bad_keys = {
        bad: { lower_bound: 200, upper_bound: 300 },
        worse: { lower_bound: 400, upper_bound: 500 },
        terrible: { lower_bound: 600, upper_bound: 700 },
        awful: { lower_bound: 800, upper_bound: 900 }
      }
      validator = build_validator(bad_keys)
      expect(validator).not_to be_valid
      errors_text = validator.errors[:xla_score_levels].join
      expect(errors_text).to include('poor, average, good, excellent')
      expect(errors_text).not_to include('numeric ranges')
      expect(errors_text).not_to include('overlap')
    end

    it 'stops at numeric errors without running coverage validation' do
      bad_numeric = {
        poor: { lower_bound: -1, upper_bound: 25 },
        average: { lower_bound: 26, upper_bound: 50 },
        good: { lower_bound: 51, upper_bound: 75 },
        excellent: { lower_bound: 76, upper_bound: 100 }
      }
      validator = build_validator(bad_numeric)
      expect(validator).not_to be_valid
      errors_text = validator.errors[:xla_score_levels].join
      expect(errors_text).to include('valid numeric ranges')
      expect(errors_text).not_to include('overlap')
      expect(errors_text).not_to include('gaps')
    end

    it 'detects overlap in single pass' do
      overlapping = {
        poor: { lower_bound: 0, upper_bound: 30 },
        average: { lower_bound: 30, upper_bound: 50 },
        good: { lower_bound: 51, upper_bound: 75 },
        excellent: { lower_bound: 76, upper_bound: 100 }
      }
      validator = build_validator(overlapping)
      expect(validator).not_to be_valid
      expect(validator.errors[:xla_score_levels]).to include('Score ranges cannot overlap between bands.')
    end

    it 'detects gap in single pass' do
      gapped = {
        poor: { lower_bound: 0, upper_bound: 20 },
        average: { lower_bound: 22, upper_bound: 50 },
        good: { lower_bound: 51, upper_bound: 75 },
        excellent: { lower_bound: 76, upper_bound: 100 }
      }
      validator = build_validator(gapped)
      expect(validator).not_to be_valid
      expect(validator.errors[:xla_score_levels]).to include('Score range must cover 0-100 without gaps.')
    end
  end
end
