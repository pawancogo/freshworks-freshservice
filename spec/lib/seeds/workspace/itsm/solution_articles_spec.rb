# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Seeds::Workspace::Itsm::SolutionArticles, type: :model do
  include SolutionsHelper
  include WorkspaceHelper

  describe '#call' do
    before(:each) do
      delete_all_solutions
      create_workspace_with_admin
    end

    it 'seeds IT solution articles' do
      ::Account.current.account_managers.first.make_current
      Current.workspace_creation_seeding = { template_type: 'it', workspace_name: Faker::Company.name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
      Seeds::Workspace::Itsm::SolutionFolders.call
      expect { described_class.call }.to change { Solution::Article.count }.by(1)

      seeded_article = Solution::Article.last
      expect(seeded_article.title).to eq('Password Management Policy (Sample)')
      expect(seeded_article.status).to eq(::Solution::Article::STATUS_KEYS_BY_TOKEN[:draft])
    end

    it 'seeds HR solution articles' do
      Current.workspace_creation_seeding = { template_type: 'hr', workspace_name: Faker::Company.name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
      Seeds::Workspace::Itsm::SolutionFolders.call
      expect { described_class.call }.to change { Solution::Article.count }.by(1)

      seeded_article = Solution::Article.last
      expect(seeded_article.title).to eq('Employee Code of Conduct (Sample)')
      expect(seeded_article.status).to eq(::Solution::Article::STATUS_KEYS_BY_TOKEN[:draft])
    end

    it 'seeds Facilities solution articles' do
      Current.workspace_creation_seeding = { template_type: 'facilities', workspace_name: Faker::Company.name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
      Seeds::Workspace::Itsm::SolutionFolders.call
      expect { described_class.call }.to change { Solution::Article.count }.by(1)

      seeded_article = Solution::Article.last
      expect(seeded_article.title).to eq('Employee Office Travel Policy (Sample)')
      expect(seeded_article.status).to eq(::Solution::Article::STATUS_KEYS_BY_TOKEN[:draft])
    end

    it 'seeds Legal solution articles' do
      Current.workspace_creation_seeding = { template_type: 'legal', workspace_name: Faker::Company.name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
      Seeds::Workspace::Itsm::SolutionFolders.call
      expect { described_class.call }.to change { Solution::Article.count }.by(1)

      seeded_article = Solution::Article.last
      expect(seeded_article.title).to eq('Legal Policy on Giving/Receiving gifts (Sample)')
      expect(seeded_article.status).to eq(::Solution::Article::STATUS_KEYS_BY_TOKEN[:draft])
    end

    it 'seeds Finance solution articles' do
      Current.workspace_creation_seeding = { template_type: 'finance', workspace_name: Faker::Company.name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
      Seeds::Workspace::Itsm::SolutionFolders.call
      expect { described_class.call }.to change { Solution::Article.count }.by(1)

      seeded_article = Solution::Article.last
      expect(seeded_article.title).to eq('Expense Reimbursement Policy (Sample)')
      expect(seeded_article.status).to eq(::Solution::Article::STATUS_KEYS_BY_TOKEN[:draft])
    end

    it 'seeds All purpose solution articles' do
      Current.workspace_creation_seeding = { template_type: 'all_purpose', workspace_name: Faker::Company.name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
      Seeds::Workspace::Itsm::SolutionFolders.call
      expect { described_class.call }.to change { Solution::Article.count }.by(1)

      seeded_article = Solution::Article.last
      expect(seeded_article.title).to eq('Employee Office Travel Policy (Sample)')
      expect(seeded_article.status).to eq(::Solution::Article::STATUS_KEYS_BY_TOKEN[:draft])
    end

    it 'handles missing HR policies folder gracefully' do
      Current.workspace_creation_seeding = { template_type: 'hr', workspace_name: Faker::Company.name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
      allow_any_instance_of(Seeds::Workspace::Itsm::SolutionArticles).to receive(:ws_solution_category).and_return(nil)
      expect { described_class.call }.not_to raise_error
      expect(Solution::Article.count).to eq(0)
    end

    it 'handles missing IT policies folder gracefully' do
      Current.workspace_creation_seeding = { template_type: 'it', workspace_name: Faker::Company.name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
      allow_any_instance_of(Seeds::Workspace::Itsm::SolutionArticles).to receive(:ws_solution_category).and_return(nil)
      expect { described_class.call }.not_to raise_error
      expect(Solution::Article.count).to eq(0)
    end

    it 'handles missing Facilities policies folder gracefully' do
      Current.workspace_creation_seeding = { template_type: 'facilities', workspace_name: Faker::Company.name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
      allow_any_instance_of(Seeds::Workspace::Itsm::SolutionArticles).to receive(:ws_solution_category).and_return(nil)
      expect { described_class.call }.not_to raise_error
      expect(Solution::Article.count).to eq(0)
    end

    it 'handles missing Legal policies folder gracefully' do
      Current.workspace_creation_seeding = { template_type: 'legal', workspace_name: Faker::Company.name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
      allow_any_instance_of(Seeds::Workspace::Itsm::SolutionArticles).to receive(:ws_solution_category).and_return(nil)
      expect { described_class.call }.not_to raise_error
      expect(Solution::Article.count).to eq(0)
    end

    it 'handles missing Finance policies folder gracefully' do
      Current.workspace_creation_seeding = { template_type: 'finance', workspace_name: Faker::Company.name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
      allow_any_instance_of(Seeds::Workspace::Itsm::SolutionArticles).to receive(:ws_solution_category).and_return(nil)
      expect { described_class.call }.not_to raise_error
      expect(Solution::Article.count).to eq(0)
    end

    it 'handles missing all purpose policies folder gracefully' do
      Current.workspace_creation_seeding = { template_type: 'all_purpose', workspace_name: Faker::Company.name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
      allow_any_instance_of(Seeds::Workspace::Itsm::SolutionArticles).to receive(:ws_solution_category).and_return(nil)
      expect { described_class.call }.not_to raise_error
      expect(Solution::Article.count).to eq(0)
    end
  end
end
