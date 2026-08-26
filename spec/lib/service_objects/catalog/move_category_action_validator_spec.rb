# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceObjects::Catalog::MoveCategoryActionValidator, type: :helper do
  include Catalog::ItemHelper

  before_all do
    @account.make_current
  end

  after(:all) { Account.reset_current_account }

  let(:workspace) { Workspace.current }
  let(:user) { add_test_agent(@account) }
  let(:category) { create_service_category }
  let(:new_category) { create_service_category }
  let(:children_count) { 0 }
  let(:children_max_relative_depth) { 0 }

  before do
    allow(User).to receive(:current).and_return(user)
    allow(Workspace).to receive(:current).and_return(workspace)
    allow(::Account).to receive(:current).and_return(@account)
  end

  describe '#call' do
    subject { described_class.new(category, new_category, children_count, children_max_relative_depth).call }

    context 'when trying to move category within itself (same ID)' do
      let(:new_category) { category }

      it 'returns invalid result with move_within_self message' do
        # This covers line 16
        result = subject
        expect(result.valid?).to be false
        expect(result.message).to eq(I18n.t('catalog.category.move_within_self'))
      end
    end

    context 'when new_category is nil and category has same ID' do
      let(:new_category) { nil }

      before do
        # Mock the safe navigation operator behavior
        allow(category).to receive(:id).and_return(123)
      end

      it 'does not trigger move_within_self validation' do
        # This ensures line 16 handles nil new_category correctly with safe navigation
        result = subject
        expect(result.valid?).to be true
        expect(result.message).to eq('Valid move operation')
      end
    end

    context 'when circular ancestry exists' do
      before do
        # Mock circular ancestry scenario
        allow_any_instance_of(described_class).to receive(:circular_ancestry?).and_return(true)
        allow(new_category).to receive(:name).and_return('Child Category')
        allow(category).to receive(:name).and_return('Parent Category')
      end

      it 'returns invalid result with circular_ancestry message' do
        # This covers line 17
        result = subject
        expect(result.valid?).to be false
        expect(result.message).to eq(I18n.t('catalog.category.circular_ancestry',
                                           child_category: 'Child Category',
                                           parent_category: 'Parent Category'))
      end
    end

    context 'when hierarchy depth is exceeded' do
      before do
        # Mock hierarchy depth exceeded scenario
        allow_any_instance_of(described_class).to receive(:hierarchy_depth_exceeded?).and_return(true)
        allow_any_instance_of(described_class).to receive(:max_allowed_depth).and_return(2)
      end

      it 'returns invalid result with move_depth_exceeded message' do
        # This covers line 18
        result = subject
        expect(result.valid?).to be false
        expect(result.message).to eq(I18n.t('catalog.category.move_depth_exceeded', max_depth: 3))
      end
    end

    context 'when all validations pass' do
      before do
        # Ensure different categories
        allow(category).to receive(:id).and_return(1)
        allow(new_category).to receive(:id).and_return(2)

        # Mock all validations to pass
        allow_any_instance_of(described_class).to receive(:circular_ancestry?).and_return(false)
        allow_any_instance_of(described_class).to receive(:hierarchy_depth_exceeded?).and_return(false)
      end

      it 'returns valid result' do
        result = subject
        expect(result.valid?).to be true
        expect(result.message).to eq('Valid move operation')
      end
    end
  end

  describe '#hierarchy_depth_exceeded?' do
    let(:validator) { described_class.new(category, new_category, children_count, children_max_relative_depth) }

    context 'when new_category is nil (moving to root)' do
      let(:new_category) { nil }
      let(:children_max_relative_depth) { 1 }

      before do
        allow(validator).to receive(:max_allowed_depth).and_return(2)
      end

      it 'calculates depth correctly for root level move' do
        # possible_new_depth = 0 (root level)
        # total_depth = 0 + 1 = 1
        # 1 <= 2, so should not exceed
        expect(validator.send(:hierarchy_depth_exceeded?)).to be false
      end
    end

    context 'when new_category has depth and would exceed limit' do
      let(:children_max_relative_depth) { 2 }

      before do
        allow(new_category).to receive(:depth).and_return(1)
        allow(validator).to receive(:max_allowed_depth).and_return(2)
      end

      it 'detects depth exceeded' do
        # possible_new_depth = 1 + 1 = 2
        # total_depth = 2 + 2 = 4
        # 4 > 2, so should exceed
        expect(validator.send(:hierarchy_depth_exceeded?)).to be true
      end
    end
  end

  describe '#circular_ancestry?' do
    let(:validator) { described_class.new(category, new_category, children_count, children_max_relative_depth) }

    context 'when new_category is nil' do
      let(:new_category) { nil }

      it 'returns false' do
        expect(validator.send(:circular_ancestry?)).to be false
      end
    end

    context 'when new_category path_ids includes category id' do
      before do
        allow(category).to receive(:id).and_return(123)
        allow(new_category).to receive(:path_ids).and_return([456, 123, 789])
      end

      it 'detects circular ancestry' do
        expect(validator.send(:circular_ancestry?)).to be true
      end
    end

    context 'when new_category path_ids does not include category id' do
      before do
        allow(category).to receive(:id).and_return(123)
        allow(new_category).to receive(:path_ids).and_return([456, 789])
      end

      it 'does not detect circular ancestry' do
        expect(validator.send(:circular_ancestry?)).to be false
      end
    end
  end

  describe '#max_allowed_depth' do
    let(:validator) { described_class.new(category, new_category, children_count, children_max_relative_depth) }

    it 'returns CATEGORY_HIERARCHY_MAX_LEVEL - 1' do
      expect(validator.send(:max_allowed_depth)).to eq(::Catalog::Category::CATEGORY_HIERARCHY_MAX_LEVEL - 1)
      expect(validator.send(:max_allowed_depth)).to eq(2) # Since CATEGORY_HIERARCHY_MAX_LEVEL is 3
    end
  end
end
