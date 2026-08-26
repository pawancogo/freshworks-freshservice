# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Solution::CategoryFilterValidation, type: :validation do
  include SolutionsHelper

  before do
    @account.make_current
    @agent.make_current
  end

  describe 'filter validation' do
    # Happy Scenario
    it 'is valid with filter=trash' do
      validation = described_class.new(filter: 'trash')
      expect(validation.valid?).to be true
    end

    # Edge Case
    it 'is invalid with unsupported filter value' do
      validation = described_class.new(filter: 'invalid')
      validation.valid?
      expect(validation.errors[:filter]).to be_present
    end

    # Happy Scenario
    it 'is valid without filter param' do
      validation = described_class.new({})
      expect(validation.valid?).to be true
    end
  end

  describe 'dir validation' do
    # Classification: Medium | Type: Happy Path | Scenario: dir=asc is accepted
    # Impact: validates trash sort dir param passes validation
    it 'is valid with dir=asc' do
      validation = described_class.new(dir: 'asc')
      expect(validation.valid?).to be true
    end

    # Classification: Medium | Type: Happy Path | Scenario: dir=desc is accepted
    # Impact: validates trash sort dir param passes validation
    it 'is valid with dir=desc' do
      validation = described_class.new(dir: 'desc')
      expect(validation.valid?).to be true
    end

    # Classification: Medium | Type: Edge Case | Scenario: invalid dir value is rejected
    # Impact: validates dir inclusion guard rejects bad values
    it 'is invalid with unsupported dir value' do
      validation = described_class.new(dir: 'invalid')
      validation.valid?
      expect(validation.errors[:dir]).to be_present
    end

    # Classification: Low | Type: Happy Path | Scenario: absent dir is accepted
    # Impact: validates dir validation is skipped when not present
    it 'is valid without dir param' do
      validation = described_class.new({})
      expect(validation.valid?).to be true
    end
  end

  describe 'combined filter, dir and sort_by validation' do
    # Classification: Medium | Type: Happy Path | Scenario: trash with sort params
    # Impact: validates full trash sort param combination passes validation
    it 'is valid with filter=trash, dir=asc and sort_by=updated_at' do
      validation = described_class.new(filter: 'trash', dir: 'asc', sort_by: 'updated_at')
      expect(validation.valid?).to be true
    end

    # Classification: Medium | Type: Happy Path | Scenario: trash with dir only
    # Impact: validates sort_by is optional alongside dir
    it 'is valid with filter=trash and dir=desc without sort_by' do
      validation = described_class.new(filter: 'trash', dir: 'desc')
      expect(validation.valid?).to be true
    end
  end
end
