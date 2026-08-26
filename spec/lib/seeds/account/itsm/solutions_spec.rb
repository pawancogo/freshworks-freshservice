# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Seeds::Account::Itsm::Solutions, type: :model do
  include SolutionsHelper
  include WorkspaceHelper

  describe '#call' do
    before(:each) do
      delete_all_solutions
      create_workspace_with_admin
    end

    it 'seeds solutions' do
      @account.account_managers.first.make_current
      expect { described_class.call }.to change { Solution::Category.count }.by(1)
                                                                            .and change { Solution::Folder.count }.by(1)

      seeded_category = Solution::Category.last
      expect(seeded_category.name).to eq(I18n.t('default_category', locale: @account.language))

      seeded_folders = Solution::Folder.where(category_id: seeded_category.id)
      expect(seeded_folders.pluck(:name)).to match_array([I18n.t('default_folder', locale: @account.language)])
    end

    context 'when default_category is blank' do
      before do
        allow(Solution::Category).to receive(:find_by).and_return(nil)
      end

      it 'creates a default category and folder' do
        @account.account_managers.first.make_current
        expect { described_class.call }.to change { Solution::Category.count }.by(1)
                                                                              .and change { Solution::Folder.count }.by(1)

        seeded_category = Solution::Category.last
        expect(seeded_category.name).to eq(I18n.t('default_category', locale: @account.language))

        seeded_folders = Solution::Folder.where(category_id: seeded_category.id)
        expect(seeded_folders.pluck(:name)).to match_array([I18n.t('default_folder', locale: @account.language)])
      end
    end

    context 'when default_category exists' do
      before do
        @account.account_managers.first.make_current
        Solution::Category.create!(
          account_id: @account.id,
          name: I18n.t('default_category', locale: @account.language),
          description: 'Existing category description',
          is_default: true,
          workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        )
      end

      it 'does not create a new default category but creates a folder' do
        expect { described_class.call }.to change { Solution::Category.count }.by(0)
                                        .and change { Solution::Folder.count }.by(1)

        existing_category = Solution::Category.find_by(name: I18n.t('default_category', locale: @account.language))
        expect(existing_category).not_to be_nil

        seeded_folders = Solution::Folder.where(category_id: existing_category.id)
        expect(seeded_folders.pluck(:name)).to match_array([I18n.t('default_folder', locale: @account.language)])
      end
    end
  end
end
