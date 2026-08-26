# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Seeds::Account::Msp::Solutions, type: :model do
  include SolutionsHelper
  include WorkspaceHelper

  describe '#call', account_mode: :msp do
    before(:each) do
      delete_all_solutions
      create_workspace_with_admin
    end

    it 'seeds MSP solutions' do
      expected_applicable_to_workspace_ids = {
        I18n.t('default_folder', locale: @account.language) => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID],
        'IT Policies' => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID],
        'Internal Policies' => [Client::MSP_CLIENT_DISPLAY_ID]
      }
      @account.account_managers.first.make_current
      expect { described_class.call }.to change { Solution::Category.count }.by(2)
                                                                            .and change { Solution::Folder.count }.by(3)
                                                                                                                  .and change { Solution::Article.count }.by(2)

      seeded_categories = Solution::Category.all
      expect(seeded_categories.pluck(:name)).to match_array([I18n.t('default_category', locale: @account.language), I18n.t('general_category', locale: @account.language)])
      expect(seeded_categories.pluck(:workspace_id)).to match_array([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])

      seeded_folders = Solution::Folder.where(category_id: seeded_categories.ids)
      expect(seeded_folders.pluck(:name)).to match_array([I18n.t('default_folder', locale: @account.language), 'IT Policies', 'Internal Policies'])
      expect(seeded_folders.pluck(:workspace_id)).to match_array([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
      seeded_folders.each do |folder|
        expect(folder.applicable_to_workspace_ids).to match_array(expected_applicable_to_workspace_ids[folder.name])
      end

      seeded_articles = Solution::Article.all
      expect(seeded_articles.pluck(:title)).to match_array(['Password Management Policy (Sample)', 'Employee Code of Conduct (Sample)'])
      expect(seeded_articles.pluck(:art_type)).to match_array([Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent], Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent]])
      expect(seeded_articles.pluck(:workspace_id)).to match_array([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
    end

    it 'set current_user if not present' do
      allow_any_instance_of(::User).to receive(:current).and_return(nil)
      @account.account_managers.first.make_current
      described_class.call
      expect(::User.current).to eq(@account.account_managers.first)
    end
  end
end
