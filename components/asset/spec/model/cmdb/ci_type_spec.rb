# frozen_string_literal: true
require_relative '../../spec_helper'

module Cmdb
  RSpec.describe Cmdb::CiType, type: :model do
    include Cmdb::CmdbTestHelper

    describe '#check_visible_ci_type_count' do
      let(:account) { @account }
      let(:ci_type) { create_ci_type }

      before do
        # Ensure ci_type is not default to avoid restrict_if_default callback interference
        ci_type.update_column(:is_default, false) if ci_type.is_default?
        # Ensure root is default to avoid restrict_custom_type callback interference
        # The root should already be default for created ci_types, but we ensure it
        root = ci_type.root
        root.update_column(:is_default, true) unless root.is_default? if root
      end

      context 'when ci_type is disabled' do
        before do
          # Set disabled directly and reload to avoid callback interference
          ci_type.update_column(:disabled, true)
          ci_type.reload
          ci_type.errors.clear
        end

        it 'does not add errors or throw abort' do
          expect { ci_type.send(:check_visible_ci_type_count) }.not_to throw_symbol(:abort)
          expect(ci_type.errors[:base]).to be_empty
        end
      end

      context 'when ci_type is not disabled' do
        before do
          # Set disabled directly and reload to avoid callback interference
          ci_type.update_column(:disabled, false)
          ci_type.reload
          ci_type.errors.clear
        end

        context 'when it is the only visible ci_type' do
          before do
            allow(ci_type).to receive(:only_visible_ci_type?).and_return(true)
            allow(Asset::CiTypeToAssetType).to receive(:ci_type_to_asset_type).with('cmdb.last_visible_ci_type_delete_error').and_return('cmdb.last_visible_ci_type_delete_error_assets')
            allow(I18n).to receive(:t).with('cmdb.last_visible_ci_type_delete_error_assets').and_return('Cannot delete the last visible CI type')
          end

          it 'adds an error and throws abort' do
            expect { ci_type.send(:check_visible_ci_type_count) }.to throw_symbol(:abort)
            expect(ci_type.errors[:base]).to include('Cannot delete the last visible CI type')
          end
        end

        context 'when it is not the only visible ci_type' do
          before do
            allow(ci_type).to receive(:only_visible_ci_type?).and_return(false)
          end

          it 'does not add errors or throw abort' do
            expect { ci_type.send(:check_visible_ci_type_count) }.not_to throw_symbol(:abort)
            expect(ci_type.errors[:base]).to be_empty
          end
        end
      end
    end

    describe '#check_parent_visibility' do
      let(:account) { @account }
      let(:parent_ci_type) { create_ci_type }
      let(:ci_type) do
        ci_type = FactoryBot.build(:ci_type, parent_ci_type: parent_ci_type.id, ancestry: parent_ci_type.id.to_s, ancestry_depth: 1, label: Faker::Lorem.characters(number: 30), account_id: account.id)
        ci_type.name = ci_type.label.strip().gsub(/\s/, '_').downcase + "_#{account.id}"
        ci_type
      end

      context 'when parent is disabled' do
        before do
          parent_ci_type.update_column(:disabled, true)
          parent_ci_type.reload
          ci_type.errors.clear
          allow(Asset::CiTypeToAssetType).to receive(:ci_type_to_asset_type).with('cmdb.add_ci_type_to_disabled_type_err').and_return('cmdb.add_ci_type_to_disabled_type_err_assets')
          allow(I18n).to receive(:t).with('cmdb.add_ci_type_to_disabled_type_err_assets').and_return('Cannot add CI type to disabled type')
        end

        it 'adds an error and throws abort' do
          expect { ci_type.send(:check_parent_visibility) }.to throw_symbol(:abort)
          expect(ci_type.errors[:base]).to include('Cannot add CI type to disabled type')
        end
      end
    end
  end
end
