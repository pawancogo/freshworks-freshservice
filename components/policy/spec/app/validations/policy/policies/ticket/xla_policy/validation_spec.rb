# frozen_string_literal: true

require_relative '../../../../../../spec_helper'

# Classification: High
# Type: Happy Path / Edge Case
# Scenario: XLA policy validation (structure, theme weightages, conditions, score signs, negative scores).
# Impact: Ensures XLA action_data and escalations conform to schema and business rules.
RSpec.describe Policy::Policies::Ticket::XlaPolicy::Validation, type: :model do
  let(:valid_params) do
    {
      name: 'XLA Test Policy',
      module_type: 'ticket',
      condition_data: { all: [{ name: 'priority', value: '4', operator: 'is' }] },
      action_data: {
        theme_weightages: {
          'reliability' => 100,
          'quality' => 0,
          'effort' => 0
        },
        conditions: {
          all: [
            {
              'reliability' => {
                'due_by' => {
                  rewards: { any: [{ score: 10, operator: 'lesser_than' }] },
                  deductions: { any: [{ score: -5, operator: 'greater_than' }] }
                }
              }
            }
          ]
        }
      },
      escalations: { level_one: { time: 60, notify: ['agent'] } }
    }
  end

  def build_validator(overrides = {})
    described_class.new(valid_params.merge(overrides))
  end

  describe 'happy path' do
    it 'is valid with rewards/deductions format (Format A)' do
      validator = build_validator
      expect(validator.valid?(:create)).to be(true)
    end

    it 'is valid with multiple themes and mixed weights' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 60, 'quality' => 40, 'effort' => 0 },
        conditions: {
          all: [
            { 'reliability' => { 'due_by' => { rewards: { any: [{ score: 10, operator: 'lt' }] }, deductions: { any: [{ score: -5, operator: 'gt' }] } } } },
            { 'quality' => { 'fr_due_by' => { rewards: { any: [{ score: 5, operator: 'lt' }] }, deductions: { any: [{ score: -3 }] } } } }
          ]
        }
      })
      expect(validator.valid?(:create)).to be(true)
    end
  end

  describe 'escalations validations' do
    it 'is invalid when escalations is not a hash' do
      validator = build_validator(escalations: 'invalid')
      validator.valid?(:create)
      expect(validator.errors[:escalations]).to include('must be a hash')
    end
  end

  describe 'condition_data validations' do
    it 'is invalid when condition_data lacks :any or :all key' do
      validator = build_validator(condition_data: { something: [] })
      validator.valid?(:create)
      expect(validator.errors[:condition_data]).to include('must have :any or :all key')
    end

    it 'is invalid when :any is not an array' do
      validator = build_validator(condition_data: { any: 'not_array' })
      validator.valid?(:create)
      expect(validator.errors[:condition_data]).to include(':any must be an array')
    end

    it 'is invalid when :all is not an array' do
      validator = build_validator(condition_data: { all: 'not_array' })
      validator.valid?(:create)
      expect(validator.errors[:condition_data]).to include(':all must be an array')
    end

    it 'is valid with :any array' do
      validator = build_validator(condition_data: { any: [{ name: 'priority', value: '1' }] })
      expect(validator.valid?(:create)).to be(true)
    end
  end

  describe 'action_data validations' do
    it 'is invalid when action_data is blank' do
      validator = build_validator(action_data: nil)
      validator.valid?(:create)
      expect(validator.errors[:action_data]).to be_present
    end

    it 'is invalid when action_data is not a hash' do
      validator = build_validator(action_data: 'invalid')
      validator.valid?(:create)
      expect(validator.errors[:action_data]).to include('must be a hash')
    end

    it 'is invalid when theme_weightages is missing' do
      validator = build_validator(action_data: { conditions: {} })
      validator.valid?(:create)
      expect(validator.errors[:action_data]).to include('must include theme_weightages (hash)')
    end

    it 'is invalid when theme_weightages is not a hash' do
      validator = build_validator(action_data: { theme_weightages: 'bad' })
      validator.valid?(:create)
      expect(validator.errors[:action_data]).to include('must include theme_weightages (hash)')
    end

    it 'is invalid when conditions is not a hash' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: 'invalid'
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data]).to include('conditions payload must be a hash')
    end

    it 'is invalid when conditions is nil' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: nil
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data]).to include('conditions payload must be a hash')
    end

    it 'is invalid when conditions is an empty hash' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {}
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data]).to include('conditions payload must be a hash')
    end
  end

  describe 'theme_weightages sum validation' do
    it 'is invalid when theme_weightages do not sum to 100' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 50, 'quality' => 20, 'effort' => 10 },
        conditions: valid_params[:action_data][:conditions]
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data]).to include('theme_weightages total must equal 100')
    end

    it 'is valid when theme_weightages sum to 100 with integers' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 60, 'quality' => 30, 'effort' => 10 },
        conditions: valid_params[:action_data][:conditions]
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data]).not_to include('theme_weightages total must equal 100')
    end

    it 'is valid when theme_weightages sum to 100 with floats (33.3 + 33.3 + 33.4)' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 33.3, 'quality' => 33.3, 'effort' => 33.4 },
        conditions: valid_params[:action_data][:conditions]
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data]).not_to include('theme_weightages total must equal 100')
    end

    it 'is invalid when theme_weightages uses unsupported theme keys (e.g. service_reliability, service_quality, requester_effort)' do
      validator = build_validator(action_data: {
        theme_weightages: {
          'service_reliability' => 33,
          'service_quality' => 33,
          'requester_effort' => 34
        },
        conditions: valid_params[:action_data][:conditions]
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data].join).to include('Unsupported: service_reliability, service_quality, requester_effort')
      expect(validator.errors[:action_data].join).to include('reliability, quality, effort')
    end

    it 'is invalid when theme_weightages has nil or empty string for a required theme key' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 50, 'quality' => nil, 'effort' => '' },
        conditions: valid_params[:action_data][:conditions]
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data]).to include("theme_weightages must include a numeric value for 'quality'")
      expect(validator.errors[:action_data]).to include("theme_weightages must include a numeric value for 'effort'")
    end

    it 'is invalid when theme_weightages has a negative value' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 50, 'quality' => 50, 'effort' => -10 },
        conditions: valid_params[:action_data][:conditions]
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data].join).to include('theme_weightages cannot be negative')
      expect(validator.errors[:action_data].join).to include('effort')
    end
  end

  describe 'conditions top-level structure' do
    it 'is invalid when conditions uses "any" at the top level' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          any: [
            { 'reliability' => { 'due_by' => { rewards: { any: [] }, deductions: { any: [] } } } }
          ]
        }
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data]).to include('conditions must use "all" at the top level; "any" is not supported')
    end

    it 'is invalid when conditions is missing the "all" key' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: { something_else: [] }
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data]).to include('conditions must include "all" key')
    end

    it 'is invalid when conditions :all is not an array' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: { all: 'not_an_array' }
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data]).to include('conditions :all must be an array')
    end

    it 'is valid when conditions uses "all" at the top level' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [
            { 'reliability' => { 'due_by' => { rewards: { any: [{ score: 10, operator: 'lt' }] }, deductions: { any: [{ score: -5 }] } } } }
          ]
        }
      })
      expect(validator.valid?(:create)).to be(true)
    end

    it 'is invalid when conditions :all is empty array' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: { all: [] }
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data]).to include('conditions :all must be an array')
    end
  end

  describe 'rule-level conditions (only "any" allowed)' do
    it 'is invalid when rewards uses "all"' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [
            { 'reliability' => { 'due_by' => { rewards: { all: [] }, deductions: { any: [{ score: -5 }] } } } }
          ]
        }
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data].join).to include("cannot use 'all'; only 'any' is allowed")
    end

    it 'is invalid when deductions uses "all"' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [
            { 'reliability' => { 'due_by' => { rewards: { any: [{ score: 10 }] }, deductions: { all: [] } } } }
          ]
        }
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data]).to be_present
    end

    it 'is valid when rewards and deductions use only "any"' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [
            { 'reliability' => { 'due_by' => { rewards: { any: [{ score: 10, operator: 'lt' }] }, deductions: { any: [{ score: -5 }] } } } }
          ]
        }
      })
      expect(validator.valid?(:create)).to be(true)
    end

    it 'is invalid when flat format uses "all" at rule level' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [
            { 'reliability' => { 'due_by' => { all: [{ score: 10 }] } } }
          ]
        }
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data]).to be_present
    end

    it 'is valid when rewards and deductions both use "any" (standard format)' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [
            { 'reliability' => { 'due_by' => { rewards: { any: [{ score: 10 }] }, deductions: { any: [{ score: -5 }] } } } }
          ]
        }
      })
      expect(validator.valid?(:create)).to be(true)
    end
  end

  describe 'score sign validations' do
    it 'is invalid when rewards contain negative scores' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [
            {
              'reliability' => {
                'due_by' => {
                  rewards: { any: [{ score: -5, operator: 'lesser_than' }] },
                  deductions: { any: [{ score: -10 }] }
                }
              }
            }
          ]
        }
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data].join).to include('must contain only positive scores')
    end

    it 'is invalid when rewards contain zero scores' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [
            {
              'reliability' => {
                'due_by' => {
                  rewards: { any: [{ score: 0, operator: 'lesser_than' }] },
                  deductions: { any: [{ score: -10 }] }
                }
              }
            }
          ]
        }
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data].join).to include('must contain only positive scores')
    end

    it 'is invalid when deductions contain positive scores' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [
            {
              'reliability' => {
                'due_by' => {
                  rewards: { any: [] },
                  deductions: { any: [{ score: -10 }, { score: 5, operator: 'greater_than' }] }
                }
              }
            }
          ]
        }
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data].join).to include('must contain only negative scores')
    end

    it 'is invalid when deductions contain zero scores' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [
            {
              'reliability' => {
                'due_by' => {
                  rewards: { any: [] },
                  deductions: { any: [{ score: 0, operator: 'greater_than' }] }
                }
              }
            }
          ]
        }
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data].join).to include('must contain only negative scores')
    end

    it 'allows rewards.any to be blank when deductions has at least one condition' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [
            {
              'reliability' => {
                'due_by' => {
                  rewards: { any: [] },
                  deductions: { any: [{ score: -10, operator: 'greater_than' }] }
                }
              }
            }
          ]
        }
      })
      expect(validator.valid?(:create)).to be(true)
    end

    it 'is invalid when theme has no rule with deductions (theme-level check)' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [
            {
              'reliability' => {
                'due_by' => {
                  rewards: { any: [{ score: 10 }] },
                  deductions: { any: [] }
                }
              }
            }
          ]
        }
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data].join).to include("theme 'reliability' must have at least one rule with deductions")
    end

    it 'is valid with positive reward scores and negative deduction scores' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [
            {
              'reliability' => {
                'due_by' => {
                  rewards: { any: [{ score: 10, operator: 'lesser_than' }] },
                  deductions: { any: [{ score: -50, operator: 'greater_than' }] }
                }
              }
            }
          ]
        }
      })
      expect(validator.valid?(:create)).to be(true)
    end

    it 'is valid when theme has multiple rules and only one has deductions' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 0, 'quality' => 100, 'effort' => 0 },
        conditions: {
          all: [
            {
              'quality' => {
                'fr_due_by' => {
                  rewards: { any: [{ score: 10 }] },
                  deductions: { any: [] }
                },
                'reopen_rate' => {
                  rewards: { any: [] },
                  deductions: { any: [{ score: -5 }] }
                }
              }
            }
          ]
        }
      })
      expect(validator.valid?(:create)).to be(true)
    end
  end

  describe 'theme weightage and rules validation' do
    it 'is valid when weight=0 theme is absent from conditions' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [
            { 'reliability' => { 'due_by' => { rewards: { any: [{ score: 10, operator: 'gt' }] }, deductions: { any: [{ score: -5, operator: 'lt' }] } } } }
          ]
        }
      })
      expect(validator.valid?(:create)).to be(true)
    end

    it 'is valid when weight=0 theme is present as empty hash' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [
            { 'reliability' => { 'due_by' => { rewards: { any: [{ score: 10 }] }, deductions: { any: [{ score: -5 }] } } } },
            { 'effort' => {} }
          ]
        }
      })
      expect(validator.valid?(:create)).to be(true)
    end

    it 'is invalid when weight=0 theme contains rules' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [
            { 'reliability' => { 'due_by' => { rewards: { any: [{ score: 10 }] }, deductions: { any: [{ score: -5 }] } } } },
            { 'quality' => { 'fr_due_by' => { rewards: { any: [] }, deductions: { any: [] } } } }
          ]
        }
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data].join).to include("theme 'quality' has zero weightage and must not contain rules")
    end

    it 'is invalid when weight>0 theme has no rules (empty hash)' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 50, 'quality' => 50, 'effort' => 0 },
        conditions: {
          all: [
            { 'reliability' => { 'due_by' => { any: [{ score: 10, operator: 'lt' }] } } },
            { 'quality' => {} }
          ]
        }
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data].join).to include("theme 'quality' has positive weightage but no rules defined")
    end

    it 'is invalid when weight>0 rule has empty deductions and rewards' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [
            { 'reliability' => { 'due_by' => { rewards: { any: [] }, deductions: { any: [] } } } }
          ]
        }
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data].join).to include("theme 'reliability' must have at least one rule with deductions")
    end

    it 'is valid when weight>0 theme has at least one rule with deductions' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [
            { 'reliability' => { 'due_by' => { rewards: { any: [{ score: 10, operator: 'lt' }] }, deductions: { any: [{ score: -5, operator: 'gt' }] } } } }
          ]
        }
      })
      expect(validator.valid?(:create)).to be(true)
    end

    it 'is invalid when theme with positive weight has no rule with deductions' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [
            { 'reliability' => { 'due_by' => { rewards: { any: [{ score: 10, operator: 'lt' }] }, deductions: { any: [] } } } }
          ]
        }
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data].join).to include("theme 'reliability' must have at least one rule with deductions")
    end

    it 'skips theme weightage validation when conditions structure is malformed' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {}
      })
      validator.valid?(:create)
      errors_text = validator.errors[:action_data].join
      expect(errors_text).not_to include('weightage')
      expect(errors_text).not_to include('no rules defined')
    end
  end

  describe 'allowed themes and rules' do
    it 'is invalid with an unknown theme in conditions' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [{ 'fake_theme' => {} }]
        }
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data].join).to include('invalid theme in conditions: fake_theme')
    end

    it 'is invalid with an unknown rule for a known theme' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [
            {
              'reliability' => {
                'unknown_rule' => { rewards: { any: [] }, deductions: { any: [] } }
              }
            }
          ]
        }
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data].join).to include("invalid rule 'unknown_rule' for theme 'reliability'")
    end

    it 'is valid with allowed themes and rules' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 50, 'quality' => 50, 'effort' => 0 },
        conditions: {
          all: [
            { 'reliability' => { 'due_by' => { rewards: { any: [{ score: 10, operator: 'lt' }] }, deductions: { any: [{ score: -5 }] } } } },
            { 'quality' => { 'fr_due_by' => { rewards: { any: [{ score: 5, operator: 'lt' }] }, deductions: { any: [{ score: -10 }] } } } }
          ]
        }
      })
      expect(validator.valid?(:create)).to be(true)
    end
  end

  describe 'raw data guards (non-Hash items in conditions)' do
    it 'skips non-hash items in conditions[:all] without crashing' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: ['not_a_hash', 42, nil, { 'reliability' => { 'due_by' => { any: [{ score: -5 }, { score: 10 }] } } }]
        }
      })
      expect { validator.valid?(:create) }.not_to raise_error
    end

    it 'skips non-hash rules under a theme without crashing' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [{ 'reliability' => 'not_a_hash' }]
        }
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data].join).not_to include('NoMethodError')
    end

    it 'skips non-hash rules in negative score validation without crashing' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [{ 'reliability' => [1, 2, 3] }]
        }
      })
      expect { validator.valid?(:create) }.not_to raise_error
    end

    it 'rejects non-hash deductions with a meaningful error' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        conditions: {
          all: [{
            'reliability' => {
              'due_by' => {
                rewards: { any: [{ score: 10 }] },
                deductions: 'invalid'
              }
            }
          }]
        }
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data].join).to include("theme 'reliability' must have at least one rule with deductions")
    end
  end

  describe 'numeric_string? helper (via theme_weightages validation)' do
    it 'accepts valid integer strings' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => '100', 'quality' => '0', 'effort' => '0' },
        conditions: valid_params[:action_data][:conditions]
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data]).not_to include(match(/must include a numeric value/))
    end

    it 'accepts valid decimal strings' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => '33.3', 'quality' => '33.3', 'effort' => '33.4' },
        conditions: valid_params[:action_data][:conditions]
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data]).not_to include(match(/must include a numeric value/))
    end

    it 'rejects non-numeric strings' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => 'abc', 'quality' => 0, 'effort' => 0 },
        conditions: valid_params[:action_data][:conditions]
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data]).to include("theme_weightages must include a numeric value for 'reliability'")
    end

    it 'rejects blank strings' do
      validator = build_validator(action_data: {
        theme_weightages: { 'reliability' => '', 'quality' => 0, 'effort' => 0 },
        conditions: valid_params[:action_data][:conditions]
      })
      validator.valid?(:create)
      expect(validator.errors[:action_data]).to include("theme_weightages must include a numeric value for 'reliability'")
    end
  end

  describe 'inherited validations from BaseValidation' do
    it 'is invalid without a name' do
      validator = build_validator(name: nil)
      validator.valid?(:create)
      expect(validator.errors[:name]).to be_present
    end

    it 'is invalid when condition_data is not a hash' do
      validator = build_validator(condition_data: 'string')
      validator.valid?(:create)
      expect(validator.errors[:condition_data]).to include('must be a hash')
    end

    it 'is invalid when action_data is not a hash' do
      validator = build_validator(action_data: 123)
      validator.valid?(:create)
      expect(validator.errors[:action_data]).to include('must be a hash')
    end
  end
end
