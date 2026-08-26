# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe SkillCore::Skillsets::SkillsetDelegator, type: :validation do
  let(:account) { Account.current }
  let(:workspace) { Workspace.current }
  let(:workspace_id) { workspace.display_id }

  let(:counting_scope) { workspace.skillsets.latest.non_deleted.non_default }

  let(:meta) { { keywords: ['test'], sample_ticket_ids: sample_ticket_ids } }
  let(:sample_ticket_ids) { [] }

  let(:skillset) { FactoryBot.build(:skillset, account_id: account.id, workspace_id: workspace_id, name: name, meta: meta) }

  let(:name) { "Test Skillset #{SecureRandom.hex(4)}" }

  subject(:delegator) do
    described_class.new(skillset, workspace: workspace, action: action, override: override)
  end

  let(:action) { :create }
  let(:override) { false }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(::Config).to receive(:ws_skillset_config).and_return({ published_exists: false })
    allow(SkillCore::Skillsets::OperationTracker).to receive(:publish_in_progress?).with(workspace).and_return(false)
    allow(SkillCore::Skillsets::OperationTracker).to receive(:discard_in_progress?).with(workspace).and_return(false)
    allow(SkillCore::Skillsets::ConflictValidator).to receive(:new).and_return(
      instance_double(SkillCore::Skillsets::ConflictValidator, valid?: true, conflicts: {})
    )
  end

  describe '#validations' do
    context 'when publish migration is in progress' do
      before do
        allow(SkillCore::Skillsets::OperationTracker).to receive(:publish_in_progress?).with(workspace).and_return(true)
      end

      it 'is invalid with publish_migration_in_progress', testID: %w[61807338 61807331] do
        expect(delegator).not_to be_valid
        expect(delegator.errors[:base]).to include(I18n.t('activerecord.errors.models.skillset.publish_migration_in_progress'))
        expect(delegator.errors.details[:base].map { |e| e[:code] }).to include(:publish_migration_in_progress)
      end
    end

    context 'when discard is in progress' do
      before do
        allow(SkillCore::Skillsets::OperationTracker).to receive(:discard_in_progress?).with(workspace).and_return(true)
      end

      it 'adds discard_in_progress error to base with translated message and code' do
        expect(delegator).not_to be_valid
        expect(delegator.errors[:base]).to include(I18n.t('activerecord.errors.models.skillset.discard_in_progress'))
        expect(delegator.errors.details[:base].map { |e| e[:code] }).to include(:discard_in_progress)
      end
    end

    context '#validate_name_uniqueness' do
      context 'when a duplicate name exists' do
        before do
          FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: name.strip)
        end

        it 'rejects the record' do
          expect(delegator).not_to be_valid
          expect(delegator.errors[:name]).to be_present
        end

        it 'allows a different name' do
          skillset.name = "Unique Name #{SecureRandom.hex(4)}"
          expect(delegator).to be_valid
        end
      end

      context 'when the name is the reserved default skillset name (Others)' do
        let(:name) { SkillCore::Skillsets::Constants::DEFAULT_SKILLSET_NAME }

        it 'rejects create' do
          expect(delegator).not_to be_valid
          expect(delegator.errors[:name]).to be_present
        end

        it 'rejects case variants' do
          skillset.name = 'OTHERS'
          expect(delegator).not_to be_valid
        end
      end

      context 'when a deleted skillset has the same name' do
        before do
          FactoryBot.create(
            :skillset,
            :deleted,
            account_id: account.id,
            workspace_id: workspace_id,
            name: name.strip,
            status: SkillCore::Skillsets::Constants::STATUS[:published]
          )
        end

        it 'rejects reuse of the name' do
          expect(delegator).not_to be_valid
          expect(delegator.errors[:name]).to be_present
        end
      end

      context 'when an unrelated draft uses the same name as an existing published skillset' do
        let(:taken_name) { "Taken #{SecureRandom.hex(4)}" }

        before do
          FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: taken_name)
        end

        let(:skillset) do
          FactoryBot.build(
            :skillset,
            :draft,
            account_id: account.id,
            workspace_id: workspace_id,
            name: taken_name
          )
        end

        it 'rejects the draft' do
          expect(delegator).not_to be_valid
          expect(delegator.errors[:name]).to be_present
        end
      end

      context 'when a draft under one published record is renamed to another published skillset name' do
        it 'rejects the rename', testID: %w[61807017] do
          network_pub_name = "Network-#{SecureRandom.hex(4)}"
          hardware_pub_name = "Hardware-#{SecureRandom.hex(4)}"
          network_draft_name = "Network Updated-#{SecureRandom.hex(4)}"
          hardware_draft_name = "Hardware Updated-#{SecureRandom.hex(4)}"

          network_published = FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: network_pub_name)
          hardware_published = FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: hardware_pub_name)

          network_draft = FactoryBot.create(
            :skillset,
            :draft,
            account_id: account.id,
            workspace_id: workspace_id,
            name: network_draft_name,
            parent_id: network_published.id
          )
          hardware_draft = FactoryBot.create(
            :skillset,
            :draft,
            account_id: account.id,
            workspace_id: workspace_id,
            name: hardware_draft_name,
            parent_id: hardware_published.id
          )

          expect(described_class.new(network_draft, workspace: workspace, action: :update, override: false)).to be_valid
          expect(described_class.new(hardware_draft, workspace: workspace, action: :update, override: false)).to be_valid

          network_draft.name = hardware_pub_name
          rename_delegator = described_class.new(network_draft, workspace: workspace, action: :update, override: false)
          expect(rename_delegator).not_to be_valid
          expect(rename_delegator.errors[:name]).to be_present
        end
      end

      context 'when draft has the same name as its parent' do
        let(:shared_name) { "Shared parent name #{SecureRandom.hex(4)}" }
        let!(:parent_skillset) do
          FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: shared_name)
        end

        it 'allows create' do
          draft = FactoryBot.build(
            :skillset,
            :draft,
            account_id: account.id,
            workspace_id: workspace_id,
            name: shared_name,
            parent_id: parent_skillset.id
          )
          expect(described_class.new(draft, workspace: workspace, action: :create, override: false)).to be_valid
        end

        it 'allows update' do
          draft = FactoryBot.create(
            :skillset,
            :draft,
            account_id: account.id,
            workspace_id: workspace_id,
            name: shared_name,
            parent_id: parent_skillset.id
          )
          expect(described_class.new(draft, workspace: workspace, action: :update, override: false)).to be_valid
        end
      end

      context 'when updating without changing the name' do
        let(:action) { :update }
        let(:skillset) do
          FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: name, meta: meta)
        end

        it 'is valid' do
          expect(delegator).to be_valid
        end
      end
    end

    context '#validate_default_skillset_name_on_day0' do
      let(:default_name) { SkillCore::Skillsets::Constants::DEFAULT_SKILLSET_NAME }
      let(:skillset) { FactoryBot.build(:skillset, account_id: account.id, workspace_id: workspace_id, name: default_name, meta: meta) }

      context 'when published_exists is false (day 0 – before first publish)' do
        before do
          allow(::Config).to receive(:ws_skillset_config).and_return({ published_exists: false })
        end

        it 'rejects the reserved default name with the correct error code' do
          expect(delegator).not_to be_valid
          expect(delegator.errors[:name]).to include(I18n.t('activerecord.errors.models.skillset.default_name_reserved'))
          expect(delegator.errors.details[:name].map { |e| e[:code] }).to include(:default_name_reserved)
        end

        it 'rejects case variants of the default name' do
          skillset.name = default_name.upcase
          expect(delegator).not_to be_valid
          expect(delegator.errors.details[:name].map { |e| e[:code] }).to include(:default_name_reserved)
        end

        it 'allows a non-reserved name' do
          skillset.name = "Regular Skillset #{SecureRandom.hex(4)}"
          expect(delegator).to be_valid
        end
      end

      context 'when published_exists is true (after first-publish)' do
        before do
          allow(::Config).to receive(:ws_skillset_config).and_return({ published_exists: true })
        end

        it 'skips this validation – default_name_reserved error is not added (validate_name_uniqueness handles it)' do
          delegator.valid?
          error_codes = delegator.errors.details[:name].map { |e| e[:code] }
          expect(error_codes).not_to include(:default_name_reserved)
          expect(delegator.errors[:name]).to be_present
        end
      end
    end

    context '#validate_sample_tickets_exist' do
      let(:sample_ticket_ids) { [1, 2, 3] }

      before do
        allow(skillset).to receive(:meta_was).and_return({})
        allow(SkillCore::EntityFetchService).to receive(:fetch_permissible_tickets) do |display_ids:|
          rel = instance_double('PermissibleTicketsScope')
          allow(rel).to receive(:pluck).with(:display_id).and_return(Array(display_ids))
          rel
        end
      end

      context 'when all tickets exist' do
        let(:valid_ids) { [1, 2, 3] }

        before do
          tickets_scope = instance_double('TicketsScope')
          allow(tickets_scope).to receive(:pluck).with(:display_id).and_return(valid_ids)
          allow(SkillCore::EntityFetchService).to receive(:fetch_tickets).and_return(tickets_scope)
        end

        it 'is valid' do
          expect(delegator).to be_valid
        end
      end

      context 'when some tickets are invalid' do
        let(:valid_ids) { [1] }

        before do
          tickets_scope = instance_double('TicketsScope')
          allow(tickets_scope).to receive(:pluck).with(:display_id).and_return(valid_ids)
          allow(SkillCore::EntityFetchService).to receive(:fetch_tickets).and_return(tickets_scope)
        end

        it 'adds error with invalid ids' do
          expect(delegator).not_to be_valid
          expect(delegator.errors[:base].join).to include('2, 3')
        end
      end

      context 'when no sample_ticket_ids' do
        let(:sample_ticket_ids) { [] }

        it 'skips validation' do
          expect(delegator).to be_valid
        end
      end
    end

    context '#validate_accessible_tickets' do
      let(:sample_ticket_ids) { [10, 20, 30] }

      before do
        allow(skillset).to receive(:meta_was).and_return({})
        tickets_scope = instance_double('TicketsScope')
        allow(tickets_scope).to receive(:pluck).with(:display_id).and_return([10, 20, 30])
        allow(SkillCore::EntityFetchService).to receive(:fetch_tickets).and_return(tickets_scope)
      end

      context 'on create when all sample tickets are permissible' do
        before do
          rel = instance_double('PermissibleTicketsScope')
          allow(rel).to receive(:pluck).with(:display_id).and_return([10, 20, 30])
          allow(SkillCore::EntityFetchService).to receive(:fetch_permissible_tickets).and_return(rel)
        end

        it 'is valid' do
          expect(delegator).to be_valid
        end
      end

      context 'on create when some sample tickets are not permissible' do
        before do
          rel = instance_double('PermissibleTicketsScope')
          allow(rel).to receive(:pluck).with(:display_id).and_return([10])
          allow(SkillCore::EntityFetchService).to receive(:fetch_permissible_tickets).and_return(rel)
        end

        it 'adds error for inaccessible ids' do
          expect(delegator).not_to be_valid
          expect(delegator.errors[:base].join).to include('20, 30')
        end
      end
    end

    context '#validate_skillsets_limit' do
      context 'when enforcing max skillsets per workspace' do
        let(:limit_max) { 5 }

        before do
          SkillCore::Skillset.where(account_id: account.id, workspace_id: workspace_id).delete_all
          stub_const('SkillCore::Skillsets::Constants::MAX_SKILL_SETS_PER_WORKSPACE', limit_max)
        end

        context 'when total skillsets exceed the limit' do
          before do
            (limit_max + 1).times do |i|
              FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: "Published Active #{i} #{SecureRandom.hex(4)}")
            end
          end

          it 'fails validation with skillset_limit error' do
            expect(counting_scope.count).to be > limit_max
            expect(delegator).not_to be_valid
            expect(delegator.errors[:skillset_limit]).to be_present
            expect(delegator.errors.details[:skillset_limit].first).to include(code: :max_skillset_limit_exceed)
          end
        end

        context 'when the workspace already has the maximum number of skillsets' do
          before do
            limit_max.times do |i|
              FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: "Published Active #{i} #{SecureRandom.hex(4)}")
            end
          end

          it 'does not allow creating another skillset' do
            expect(counting_scope.count).to eq(limit_max)
            expect(delegator).not_to be_valid
            expect(delegator.errors[:skillset_limit]).to be_present
            expect(delegator.errors.details[:skillset_limit].first).to include(code: :max_skillset_limit_exceed)
          end
        end

        context 'when total skillsets are below the limit' do
          before do
            (limit_max - 1).times do |i|
              FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: "Published Active #{i} #{SecureRandom.hex(4)}")
            end
          end

          it 'passes validation' do
            expect(counting_scope.count).to be < limit_max
            expect(delegator).to be_valid
          end
        end

        context 'when both draft and published skillsets are counted' do
          before do
            3.times do |i|
              FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: "Published Active #{i} #{SecureRandom.hex(4)}")
            end
            3.times do |i|
              FactoryBot.create(:skillset, :draft, account_id: account.id, workspace_id: workspace_id, name: "Draft #{i} #{SecureRandom.hex(4)}")
            end
          end

          it 'fails validation if combined count exceeds limit' do
            expect(counting_scope.count).to eq(6)
            expect(counting_scope.count).to be > limit_max
            expect(delegator).not_to be_valid
            expect(delegator.errors[:skillset_limit]).to be_present
          end
        end

        context 'when deleted skillsets are present' do
          before do
            limit_max.times do |i|
              FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: "Published Active #{i} #{SecureRandom.hex(4)}")
            end
            FactoryBot.create(:skillset, :deleted, account_id: account.id, workspace_id: workspace_id, name: "Published Deleted #{SecureRandom.hex(4)}", status: SkillCore::Skillsets::Constants::STATUS[:published])
          end

          it 'ignores deleted skillsets while validating limit' do
            expect(counting_scope.count).to eq(limit_max)
            expect(delegator).not_to be_valid
            expect(delegator.errors[:skillset_limit]).to be_present
          end
        end

        context 'when default skillsets are present' do
          before do
            limit_max.times do |i|
              FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: "Published Active #{i} #{SecureRandom.hex(4)}")
            end
            FactoryBot.create(:skillset, :default, account_id: account.id, workspace_id: workspace_id, name: "Default Published #{SecureRandom.hex(4)}")
          end

          it 'ignores default skillsets while validating limit' do
            expect(counting_scope.count).to eq(limit_max)
            expect(delegator).not_to be_valid
            expect(delegator.errors[:skillset_limit]).to be_present
          end
        end

        context 'when non-latest versions exist' do
          before do
            limit_max.times do |i|
              FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: "Published Active #{i} #{SecureRandom.hex(4)}")
            end
            FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: "Old version #{SecureRandom.hex(4)}", is_latest_version: false)
          end

          it 'ignores non-latest versions while validating limit' do
            expect(counting_scope.count).to eq(limit_max)
            expect(delegator).not_to be_valid
            expect(delegator.errors[:skillset_limit]).to be_present
          end
        end

        context 'when updating an existing skillset' do
          let(:action) { :update }
          let(:skillset) { FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: "Existing #{SecureRandom.hex(4)}") }

          before do
            (limit_max + 1).times do |i|
              FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: "Extra #{i} #{SecureRandom.hex(4)}")
            end
          end

          it 'does not enforce skillset limit validation' do
            expect(counting_scope.count).to be > limit_max
            expect(delegator).to be_valid
          end
        end
      end
    end

    context '#validate_conflicts' do
      let(:validator) { instance_double(SkillCore::Skillsets::ConflictValidator) }

      before do
        allow(SkillCore::Skillsets::ConflictValidator).to receive(:new).and_return(validator)
      end

      context 'when no conflicts' do
        before { allow(validator).to receive(:valid?).and_return(true) }

        it 'is valid' do
          expect(delegator).to be_valid
        end
      end

      context 'when conflicts exist' do
        before do
          allow(validator).to receive(:valid?).and_return(false)
          allow(validator).to receive(:conflicts).and_return({ keywords: [{
                        keyword: 'keyboard',
                        skillset_name: 'Hardware'
                    }] })
        end

        it 'adds conflict error', testID: %w[61808646 61808648] do
          expect(delegator).not_to be_valid
          expect(delegator.errors[:base]).to be_present
        end
      end

      context 'when override is true' do
        let(:override) { true }

        before { allow(validator).to receive(:valid?).and_return(false) }

        it 'skips conflict validation', testID: %w[61808661] do
          expect(validator).not_to receive(:valid?)
          expect(delegator).to be_valid
        end
      end
    end

    context '#validate_latest_version' do
      context 'when updating a published skillset that is not the latest version' do
        let(:published_name) { "Published #{SecureRandom.hex(4)}" }
        let!(:published) { FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: published_name, description: 'Published', status: SkillCore::Skillsets::Constants::STATUS[:published], is_latest_version: true) }
        let!(:_draft) { FactoryBot.create(:skillset, :draft, account_id: account.id, workspace_id: workspace_id, parent_id: published.id, name: published_name, description: 'Draft copy', is_latest_version: true) }

        before { published.update_column(:is_latest_version, false) }

        let(:skillset) { published.reload }
        let(:action) { :update }

        it 'does not allow update when a newer draft exists (item not in sync)' do
          expect(delegator).not_to be_valid
          expect(delegator.errors[:base]).to include(I18n.t('activerecord.errors.models.skillset.item_not_in_sync'))
        end
      end

      context 'when archiving a skillset that is not the latest version' do
        let(:published_name) { "Published #{SecureRandom.hex(4)}" }
        let!(:published) { FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: published_name, description: 'Published', status: SkillCore::Skillsets::Constants::STATUS[:published], is_latest_version: true) }
        let!(:_draft) { FactoryBot.create(:skillset, :draft, account_id: account.id, workspace_id: workspace_id, parent_id: published.id, name: published_name, description: 'Draft copy', is_latest_version: true) }

        before { published.update_column(:is_latest_version, false) }

        let(:skillset) { published.reload }
        let(:action) { :archive }

        it 'does not allow archive when the row is not the latest version' do
          expect(delegator).not_to be_valid
          expect(delegator.errors[:base]).to include(I18n.t('activerecord.errors.models.skillset.item_not_in_sync'))
        end
      end

      context 'when restoring a skillset that is not the latest version' do
        let(:skillset) { FactoryBot.create(:skillset, :draft, :archived, account_id: account.id, workspace_id: workspace_id, name: "Stale archived #{SecureRandom.hex(4)}", description: 'Body', is_latest_version: false) }
        let(:action) { :restore }

        it 'does not allow restore when the row is not the latest version' do
          expect(delegator).not_to be_valid
          expect(delegator.errors[:base]).to include(I18n.t('activerecord.errors.models.skillset.item_not_in_sync'))
        end
      end
    end

    context '#validate_skillset_is_active' do
      context 'when updating an active latest skillset' do
        let(:action) { :update }
        let(:skillset) { FactoryBot.create(:skillset, :draft, account_id: account.id, workspace_id: workspace_id, name: "Draft #{SecureRandom.hex(4)}", description: 'Body', is_latest_version: true, meta: meta) }

        it 'allows update when the skillset is active' do
          expect(delegator).to be_valid
        end
      end

      context 'when updating an archived skillset' do
        let(:action) { :update }
        let(:skillset) { FactoryBot.create(:skillset, :draft, :archived, account_id: account.id, workspace_id: workspace_id, name: "Archived #{SecureRandom.hex(4)}", description: 'Body', is_latest_version: true, meta: meta) }

        it 'does not allow update on an archived (inactive) skillset' do
          expect(delegator).not_to be_valid
          expect(delegator.errors[:base]).to include(I18n.t('activerecord.errors.models.skillset.cannot_edit_inactive'))
        end
      end

      context 'when archiving an active latest skillset' do
        let(:action) { :archive }
        let(:skillset) { FactoryBot.create(:skillset, :draft, account_id: account.id, workspace_id: workspace_id, name: "Draft #{SecureRandom.hex(4)}", description: 'Body', is_latest_version: true) }

        it 'allows archive when the skillset is active' do
          expect(delegator).to be_valid
        end
      end

      context 'when archiving an already archived skillset' do
        let(:skillset) { FactoryBot.create(:skillset, :draft, :archived, account_id: account.id, workspace_id: workspace_id, name: "Archived #{SecureRandom.hex(4)}", description: 'Body', is_latest_version: true) }
        let(:action) { :archive }

        it 'does not allow archive when the skillset is already archived' do
          expect(delegator).not_to be_valid
          expect(delegator.errors[:base]).to include(I18n.t('activerecord.errors.models.skillset.cannot_edit_inactive'))
        end
      end
    end

    context '#validate_skillset_is_archived' do
      context 'when restoring an archived latest skillset' do
        let(:action) { :restore }
        let(:skillset) { FactoryBot.create(:skillset, :draft, :archived, account_id: account.id, workspace_id: workspace_id, name: "Archived #{SecureRandom.hex(4)}", description: 'Body', is_latest_version: true) }

        it 'allows restore when the skillset is archived' do
          expect(delegator).to be_valid
        end
      end

      context 'when restoring a non-archived skillset' do
        let(:skillset) { FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: "Active #{SecureRandom.hex(4)}", description: 'Body', is_latest_version: true) }
        let(:action) { :restore }

        it 'does not allow restore when the skillset is not archived' do
          expect(delegator).not_to be_valid
          expect(delegator.errors[:base]).to include(I18n.t('activerecord.errors.models.skillset.cannot_restore_unless_archived'))
        end
      end
    end

    context '#validate_skillset_is_published_archived' do
      context 'when deleting a published skillset that is not archived' do
        let(:skillset) { FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: "Published #{SecureRandom.hex(4)}", description: 'Body', status: SkillCore::Skillsets::Constants::STATUS[:published], is_latest_version: true) }
        let(:action) { :destroy }

        it 'does not allow destroy on published active skillset until it is archived', testID: %w[61807160 61807177] do
          expect(delegator).not_to be_valid
          expect(delegator.errors[:base]).to include(I18n.t('activerecord.errors.models.skillset.cannot_delete_published_unless_archived'))
        end
      end
    end

    it 'skips further validations if name uniqueness fails' do
      FactoryBot.create(:skillset, account_id: account.id, workspace_id: workspace_id, name: name)

      expect(SkillCore::EntityFetchService).not_to receive(:fetch_tickets)

      delegator.valid?
    end
  end

  describe '#ignore_conflicts?' do
    it 'returns false by default' do
      expect(delegator.send(:ignore_conflicts?)).to eq(false)
    end

    it 'returns true when override is true' do
      delegator_with_override = described_class.new(skillset, workspace: workspace, action: :create, override: true)

      expect(delegator_with_override.send(:ignore_conflicts?)).to eq(true)
    end
  end
end
