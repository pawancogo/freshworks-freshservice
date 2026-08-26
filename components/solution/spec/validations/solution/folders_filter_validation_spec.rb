# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Solution::FoldersFilterValidation, type: :validation do
  include SolutionsHelper

  before do
    @account.make_current
    @agent.make_current
  end

  describe 'filter validation' do
    # Happy Scenario
    it 'is valid with filter=trash' do
      validation = described_class.new({ filter: 'trash' }, nil, true)
      expect(validation.valid?).to be true
    end

    # Happy Scenario
    it 'is valid with filter=public' do
      validation = described_class.new({ filter: 'public' }, nil, true)
      expect(validation.valid?).to be true
    end

    # Happy Scenario
    it 'is valid with filter=all' do
      validation = described_class.new({ filter: 'all' }, nil, true)
      expect(validation.valid?).to be true
    end

    # Edge Case
    it 'is invalid with unsupported filter value' do
      validation = described_class.new({ filter: 'invalid' }, nil, true)
      validation.valid?
      expect(validation.errors[:filter]).to be_present
    end

    # Happy Scenario
    it 'is valid without filter param' do
      validation = described_class.new({}, nil, true)
      expect(validation.valid?).to be true
    end
  end

  describe 'dir validation' do
    # Classification: Medium | Type: Happy Path | Scenario: dir=asc is accepted
    # Impact: validates trash sort dir param passes validation
    it 'is valid with dir=asc' do
      validation = described_class.new({ dir: 'asc' }, nil, true)
      expect(validation.valid?).to be true
    end

    # Classification: Medium | Type: Happy Path | Scenario: dir=desc is accepted
    # Impact: validates trash sort dir param passes validation
    it 'is valid with dir=desc' do
      validation = described_class.new({ dir: 'desc' }, nil, true)
      expect(validation.valid?).to be true
    end

    # Classification: Medium | Type: Edge Case | Scenario: invalid dir value is rejected
    # Impact: validates dir inclusion guard rejects bad values
    it 'is invalid with unsupported dir value' do
      validation = described_class.new({ dir: 'invalid' }, nil, true)
      validation.valid?
      expect(validation.errors[:dir]).to be_present
    end

    # Classification: Low | Type: Happy Path | Scenario: absent dir is accepted
    # Impact: validates dir validation is skipped when not present
    it 'is valid without dir param' do
      validation = described_class.new({}, nil, true)
      expect(validation.valid?).to be true
    end
  end

  describe 'combined filter, dir and sort_by validation' do
    # Classification: Medium | Type: Happy Path | Scenario: trash with sort params
    # Impact: validates full trash sort param combination passes validation
    it 'is valid with filter=trash, dir=asc and sort_by=updated_at' do
      validation = described_class.new({ filter: 'trash', dir: 'asc', sort_by: 'updated_at' }, nil, true)
      expect(validation.valid?).to be true
    end

    # Classification: Medium | Type: Happy Path | Scenario: trash with dir only
    # Impact: validates sort_by is optional alongside dir
    it 'is valid with filter=trash and dir=desc without sort_by' do
      validation = described_class.new({ filter: 'trash', dir: 'desc' }, nil, true)
      expect(validation.valid?).to be true
    end
  end

  describe 'category_id validation with trash filter' do
    # Classification: Medium | Type: Happy Path | Scenario: validates deleted category_id with trash filter
    # Impact: ensures trash view accepts soft-deleted category IDs in filter validation
    it 'validates category_id with deleted categories when filter=trash and soft delete enabled' do
      @account.enable_er_solution_soft_delete!
      category = create_category(
        name: unique_solution_category_name('folders_filter_validation'),
        description: Faker::Lorem.sentence(word_count: 3),
        is_default: false
      )
      category.soft_delete!(@agent)

      validation = described_class.new({ filter: 'trash', category_id: category.id.to_s }, nil, true)
      expect(validation.valid?).to be true
    ensure
      @account.clear_er_solution_soft_delete!
    end

    # Classification: Medium | Type: Edge Case | Scenario: rejects non-existent category_id
    # Impact: validates proper error for invalid category reference
    it 'fails validation for non-existent category_id' do
      validation = described_class.new({ category_id: '999999' }, nil, true)
      validation.valid?
      expect(validation.errors[:category_id]).to be_present
    end
  end
end
