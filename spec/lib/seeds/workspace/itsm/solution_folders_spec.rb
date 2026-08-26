# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Seeds::Workspace::Itsm::SolutionFolders, type: :model do
  include SolutionsHelper
  include WorkspaceHelper

  describe '#call' do
    before(:each) do
      delete_all_solutions
      create_workspace_with_admin
      ::Account.current.account_managers.first.make_current
    end

    it 'seeds IT solution folders' do
      Current.workspace_creation_seeding = { template_type: 'it', workspace_name: Faker::Company.name }
      expect { described_class.call }.to change { Solution::Folder.count }.by(1)
      seeded_folder = Solution::Folder.last
      expect(seeded_folder.name).to eq('IT policies')
      expect(seeded_folder.visibility).to eq(::Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone])
    end

    it 'seeds HR solution folders' do
      Current.workspace_creation_seeding = { template_type: 'hr', workspace_name: Faker::Company.name }
      expect { described_class.call }.to change { Solution::Folder.count }.by(1)
      seeded_folder = Solution::Folder.last
      expect(seeded_folder.name).to eq('HR policies')
      expect(seeded_folder.visibility).to eq(::Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone])
    end

    it 'seeds Facilities solution folders' do
      Current.workspace_creation_seeding = { template_type: 'facilities', workspace_name: Faker::Company.name }
      expect { described_class.call }.to change { Solution::Folder.count }.by(1)
      seeded_folder = Solution::Folder.last
      expect(seeded_folder.name).to eq('Facilities policies')
      expect(seeded_folder.visibility).to eq(::Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone])
    end

    it 'seeds Legal solution folders' do
      Current.workspace_creation_seeding = { template_type: 'legal', workspace_name: Faker::Company.name }
      expect { described_class.call }.to change { Solution::Folder.count }.by(1)
      seeded_folder = Solution::Folder.last
      expect(seeded_folder.name).to eq('Legal policies')
      expect(seeded_folder.visibility).to eq(::Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone])
    end

    it 'seeds Finance solution folders' do
      Current.workspace_creation_seeding = { template_type: 'finance', workspace_name: Faker::Company.name }
      expect { described_class.call }.to change { Solution::Folder.count }.by(1)
      seeded_folder = Solution::Folder.last
      expect(seeded_folder.name).to eq('Finance policies')
      expect(seeded_folder.visibility).to eq(::Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone])
    end

    it 'seeds Global solution folders' do
      Current.workspace_creation_seeding = { template_type: 'all_purpose', workspace_name: Faker::Company.name }
      expect { described_class.call }.to change { Solution::Folder.count }.by(1)
      seeded_folder = Solution::Folder.last
      expect(seeded_folder.name).to eq('Global policies')
      expect(seeded_folder.visibility).to eq(::Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone])
    end

    describe 'when category.blank? returns true' do
      before(:each) do
        delete_all_solutions
        ::Account.current.account_managers.first.make_current
        allow_any_instance_of(Solution::Category).to receive(:blank?).and_return(true)
      end

      it 'does not create HR solution folders' do
        Current.workspace_creation_seeding = { template_type: 'hr', workspace_name: Faker::Company.name }
        expect { described_class.call }.not_to change { Solution::Folder.count }
      end

      it 'does not create IT solution folders' do
        Current.workspace_creation_seeding = { template_type: 'it', workspace_name: Faker::Company.name }
        expect { described_class.call }.not_to change { Solution::Folder.count }
      end

      it 'does not create Facilities solution folders' do
        Current.workspace_creation_seeding = { template_type: 'facilities', workspace_name: Faker::Company.name }
        expect { described_class.call }.not_to change { Solution::Folder.count }
      end

      it 'does not create Legal solution folders' do
        Current.workspace_creation_seeding = { template_type: 'legal', workspace_name: Faker::Company.name }
        expect { described_class.call }.not_to change { Solution::Folder.count }
      end

      it 'does not create Finance solution folders' do
        Current.workspace_creation_seeding = { template_type: 'finance', workspace_name: Faker::Company.name }
        expect { described_class.call }.not_to change { Solution::Folder.count }
      end

      it 'does not create Global solution folders' do
        Current.workspace_creation_seeding = { template_type: 'all_purpose', workspace_name: Faker::Company.name }
        expect { described_class.call }.not_to change { Solution::Folder.count }
      end
    end
  end
end
