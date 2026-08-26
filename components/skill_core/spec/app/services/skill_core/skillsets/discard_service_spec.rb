# frozen_string_literal: true

require 'spec_helper'

RSpec.describe SkillCore::Skillsets::DiscardService, type: :service do
  setup :activate_authlogic

  let(:account) { @account }
  let(:workspace) { Workspace.current }
  let(:workspace_id) { workspace.display_id }

  before do
    @account = Account.fetch_by_id(@account.id).make_current
    login_admin
    @account.workspaces.primary_workspace.make_current
    allow(SkillCore::Skillsets::OperationTracker).to receive(:mutation_in_progress?).with(workspace).and_return(false)
  end

  describe '#initialize' do
    it 'remembers the workspace' do
      service = described_class.new(workspace: workspace)
      expect(service.workspace).to eq(workspace)
    end
  end

  describe '#call' do
    subject(:discard_service) { described_class.new(workspace: workspace) }

    context 'when a skillset publish or discard is already in progress' do
      before do
        allow(SkillCore::Skillsets::OperationTracker).to receive(:mutation_in_progress?).with(workspace).and_return(true)
      end

      it 'returns false and exposes a mutation-in-progress error', testID: 'TC-61808759' do
        expect(discard_service.call).to be false
        expect(discard_service.error).to eq(:discard_or_publish_in_progress)
      end
    end

    context 'when the workspace has no draft skillsets' do
      let!(:published_skillset) do
        FactoryBot.create(
          :skillset,
          account_id: account.id,
          workspace_id: workspace_id,
          name: "Published only #{SecureRandom.hex(4)}",
          status: SkillCore::Skillsets::Constants::STATUS[:published],
          state: SkillCore::Skillsets::Constants::STATE[:active],
          is_latest_version: true,
          default: false
        )
      end

      it 'returns true without deleting or altering published rows',
         testID: %w[TC-61808801 TC-61808740] do
        result = nil
        expect { result = discard_service.call }.not_to(change { SkillCore::Skillset.count })
        expect(result).to be true
        expect(published_skillset.reload.is_latest_version).to be true
      end
    end

    context 'when drafts and stale published rows exist' do
      let!(:stale_published) do
        FactoryBot.create(
          :skillset,
          account_id: account.id,
          workspace_id: workspace_id,
          name: "Stale published #{SecureRandom.hex(4)}",
          description: 'Was behind a draft',
          status: SkillCore::Skillsets::Constants::STATUS[:published],
          state: SkillCore::Skillsets::Constants::STATE[:active],
          is_latest_version: false,
          default: false
        )
      end

      let!(:draft_one) do
        FactoryBot.create(
          :skillset,
          :draft,
          account_id: account.id,
          workspace_id: workspace_id,
          parent_id: nil,
          name: "Draft one #{SecureRandom.hex(4)}",
          default: false
        )
      end

      let!(:draft_two) do
        FactoryBot.create(
          :skillset,
          :draft,
          account_id: account.id,
          workspace_id: workspace_id,
          parent_id: nil,
          name: "Draft two #{SecureRandom.hex(4)}",
          default: false
        )
      end

      it 'marks every non-latest published row as latest and hard-deletes all drafts',
         testID: %w[
           TC-61808740 TC-61808738 TC-61808736 TC-61808728 TC-61808727 TC-61808731 TC-61808706 TC-61808704
           TC-61808702 TC-61808700 TC-61808772
         ] do
        expect(discard_service.call).to be true

        expect(stale_published.reload.is_latest_version).to be true
        expect(SkillCore::Skillset.exists?(draft_one.id)).to be false
        expect(SkillCore::Skillset.exists?(draft_two.id)).to be false
      end
    end

    context 'when only drafts exist (no published rows need is_latest flip)' do
      let!(:draft_only) do
        FactoryBot.create(
          :skillset,
          :draft,
          account_id: account.id,
          workspace_id: workspace_id,
          parent_id: nil,
          name: "Only draft #{SecureRandom.hex(4)}",
          default: false
        )
      end

      it 'destroys drafts and returns true', testID: 'TC-61808700' do
        expect(discard_service.call).to be true
        expect(SkillCore::Skillset.exists?(draft_only.id)).to be false
      end
    end

    context 'when destroy! raises ActiveRecord::StaleObjectError' do
      let!(:draft_skillset) do
        FactoryBot.create(
          :skillset,
          :draft,
          account_id: account.id,
          workspace_id: workspace_id,
          parent_id: nil,
          name: "Stale draft #{SecureRandom.hex(4)}",
          default: false
        )
      end

      context 'when destroy succeeds on a later attempt' do
        it 'retries the transaction and returns true' do
          attempts = 0

          allow(draft_skillset).to receive(:destroy!).and_wrap_original do |orig, *args|
            attempts += 1
            raise ActiveRecord::StaleObjectError.new(draft_skillset, 'destroy') if attempts < 2
            orig.call(*args)
          end

          skillsets_assoc = double('workspace_skillsets')
          published_scope = double('published_non_latest_scope')
          allow(skillsets_assoc).to receive(:draft).and_return([draft_skillset])
          allow(skillsets_assoc).to receive(:published).and_return(published_scope)
          allow(published_scope).to receive(:where).with(is_latest_version: false).and_return(SkillCore::Skillset.none)
          allow(workspace).to receive(:skillsets).and_return(skillsets_assoc)

          expect(discard_service.call).to be true
          expect(SkillCore::Skillset.exists?(draft_skillset.id)).to be false
          expect(attempts).to eq(2)
        end
      end

      context 'when destroy! keeps raising until MAX_RETRIES is exhausted' do
        it 're-raises StaleObjectError' do
          allow_any_instance_of(SkillCore::Skillset).to receive(:destroy!).and_wrap_original do |orig, *_args|
            raise ActiveRecord::StaleObjectError.new(orig.receiver, 'destroy')
          end

          expect { discard_service.call }.to raise_error(ActiveRecord::StaleObjectError)
        end
      end
    end
  end
end
