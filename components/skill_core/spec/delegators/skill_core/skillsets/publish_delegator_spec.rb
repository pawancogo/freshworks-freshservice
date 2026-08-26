# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe SkillCore::Skillsets::PublishDelegator, type: :validation do
  let(:account) { Account.current }
  let(:workspace) { Workspace.current }
  let(:workspace_id) { workspace.display_id }

  subject(:delegator) { described_class.new(workspace: workspace) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(SkillCore::Skillsets::OperationTracker).to receive(:publish_in_progress?).with(workspace).and_return(false)
    allow(SkillCore::Skillsets::OperationTracker).to receive(:discard_in_progress?).with(workspace).and_return(false)
    allow(FreddyConfigs).to receive(:skillset_training_completed?).and_return(true)
  end

  describe 'validations' do
    context 'when publish migration is in progress' do
      before do
        allow(SkillCore::Skillsets::OperationTracker).to receive(:publish_in_progress?).with(workspace).and_return(true)
        FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: "Active #{SecureRandom.hex(4)}")
      end

      it 'adds publish_migration_in_progress error to base with translated message and code', testID: '61807294' do
        expect(delegator).not_to be_valid
        expect(delegator.errors[:base]).to include(I18n.t('activerecord.errors.models.skillset.publish_migration_in_progress'))
        expect(delegator.errors.details[:base].map { |e| e[:code] }).to include(:publish_migration_in_progress)
      end
    end

    context 'when discard is in progress' do
      before do
        allow(SkillCore::Skillsets::OperationTracker).to receive(:discard_in_progress?).with(workspace).and_return(true)
        FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: "Active #{SecureRandom.hex(4)}")
      end

      it 'adds discard_in_progress error to base with translated message and code' do
        expect(delegator).not_to be_valid
        expect(delegator.errors[:base]).to include(I18n.t('activerecord.errors.models.skillset.discard_in_progress'))
        expect(delegator.errors.details[:base].map { |e| e[:code] }).to include(:discard_in_progress)
      end
    end

    context 'when skillset training is not completed' do
      before do
        allow(FreddyConfigs).to receive(:skillset_training_completed?).and_return(false)
        FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: "Active #{SecureRandom.hex(4)}")
      end

      it 'adds publish_requires_training error to base with translated message and code', testID: '61807311' do
        expect(delegator).not_to be_valid
        expect(delegator.errors[:base]).to include(I18n.t('activerecord.errors.models.skillset.publish_requires_training'))
        expect(delegator.errors.details[:base].map { |e| e[:code] }).to include(:publish_requires_training)
      end
    end

    context 'when no active non-default latest skillset exists' do
      before do
        SkillCore::Skillset.where(account_id: account.id, workspace_id: workspace_id).delete_all
      end

      context 'when the workspace has no skillsets' do
        it 'adds publish_requires_active_skillset error to base with translated message and code', testID: %w[61810119 61810123] do
          expect(delegator).not_to be_valid
          expect(delegator.errors[:base]).to include(I18n.t('activerecord.errors.models.skillset.publish_requires_active_skillset'))
          expect(delegator.errors.details[:base].map { |e| e[:code] }).to include(:publish_requires_active_skillset)
        end
      end

      context 'when only the default skillset exists' do
        before do
          FactoryBot.create(
            :skillset,
            :default,
            account_id: account.id,
            workspace_id: workspace_id,
            name: "Default #{SecureRandom.hex(4)}"
          )
        end

        it 'adds publish_requires_active_skillset error to base with translated message and code', testID: %w[61810119 61810123] do
          expect(delegator).not_to be_valid
          expect(delegator.errors[:base]).to include(I18n.t('activerecord.errors.models.skillset.publish_requires_active_skillset'))
          expect(delegator.errors.details[:base].map { |e| e[:code] }).to include(:publish_requires_active_skillset)
        end
      end

      context 'when only archived non-default skillsets exist' do
        before do
          FactoryBot.create(
            :skillset,
            :archived,
            account_id: account.id,
            workspace_id: workspace_id,
            name: "Archived #{SecureRandom.hex(4)}"
          )
        end

        it 'adds publish_requires_active_skillset error to base with translated message and code', testID: %w[61810119 61810123] do
          expect(delegator).not_to be_valid
          expect(delegator.errors[:base]).to include(I18n.t('activerecord.errors.models.skillset.publish_requires_active_skillset'))
          expect(delegator.errors.details[:base].map { |e| e[:code] }).to include(:publish_requires_active_skillset)
        end
      end

      context 'when a non-default skillset exists but is not the latest version' do
        before do
          FactoryBot.create(
            :skillset,
            account_id: account.id,
            workspace_id: workspace_id,
            name: "Stale #{SecureRandom.hex(4)}",
            is_latest_version: false
          )
        end

        it 'adds publish_requires_active_skillset error to base with translated message and code', testID: %w[61810119 61810123] do
          expect(delegator).not_to be_valid
          expect(delegator.errors[:base]).to include(I18n.t('activerecord.errors.models.skillset.publish_requires_active_skillset'))
          expect(delegator.errors.details[:base].map { |e| e[:code] }).to include(:publish_requires_active_skillset)
        end
      end
    end

    context 'when migration is idle, training is done, and an active non-default latest skillset exists' do
      before do
        SkillCore::Skillset.where(account_id: account.id, workspace_id: workspace_id).delete_all
        FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: "Active #{SecureRandom.hex(4)}")
      end

      it 'is valid', testID: '61807299' do
        expect(delegator).to be_valid
      end
    end
  end
end
