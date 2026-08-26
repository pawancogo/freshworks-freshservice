# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe SkillCore::Skillset, type: :model do
  setup :activate_authlogic

  let(:account) { @account }
  let(:workspace) { account.workspaces.primary_workspace }
  let(:workspace_id) { workspace.display_id }

  before { login_admin }

  describe '#meta' do
    it 'returns an empty indifferent-access hash when the column is nil' do
      skillset = FactoryBot.create(
        :skillset,
        account_id: account.id,
        workspace_id: workspace_id,
        name: "Nil meta #{SecureRandom.hex(4)}",
        meta: nil
      )

      expect(skillset.meta).to be_a(ActiveSupport::HashWithIndifferentAccess)
      expect(skillset.meta).to be_empty
      expect(skillset.meta[:keywords]).to be_nil
      expect(skillset.meta['keywords']).to be_nil
    end

    it 'returns an empty indifferent-access hash when the column is an empty hash' do
      skillset = FactoryBot.create(
        :skillset,
        account_id: account.id,
        workspace_id: workspace_id,
        name: "Empty meta #{SecureRandom.hex(4)}",
        meta: {}
      )

      expect(skillset.meta).to be_a(ActiveSupport::HashWithIndifferentAccess)
      expect(skillset.meta).to be_empty
    end

    it 'wraps stored meta with indifferent access so symbol and string keys both work' do
      skillset = FactoryBot.create(
        :skillset,
        account_id: account.id,
        workspace_id: workspace_id,
        name: "Meta ia #{SecureRandom.hex(4)}",
        meta: { keywords: %w[a b], sample_ticket_ids: [9] }
      )

      expect(skillset.meta[:keywords]).to eq(%w[a b])
      expect(skillset.meta['keywords']).to eq(%w[a b])
      expect(skillset.meta[:sample_ticket_ids]).to eq([9])
      expect(skillset.meta['sample_ticket_ids']).to eq([9])
    end
  end

  describe '#display_name' do
    it 'strips __account_id_workspace_id from the end of the persisted name' do
      stored = "#{SkillCore::Skillsets::Constants::DEFAULT_SKILLSET_NAME}__#{account.id}_#{workspace_id}"
      skillset = FactoryBot.create(
        :skillset,
        :default,
        account_id: account.id,
        workspace_id: workspace_id,
        name: stored
      )

      expect(skillset.display_name).to eq(SkillCore::Skillsets::Constants::DEFAULT_SKILLSET_NAME)
    end

    it 'returns the full name when the suffix is absent' do
      name = "Others #{SecureRandom.hex(4)}"
      skillset = FactoryBot.create(
        :skillset,
        account_id: account.id,
        workspace_id: workspace_id,
        name: name
      )

      expect(skillset.display_name).to eq(name)
    end

    it 'does not alter names that only use underscores as word separators' do
      name = "custom_skillset_#{SecureRandom.hex(4)}"
      skillset = FactoryBot.create(
        :skillset,
        account_id: account.id,
        workspace_id: workspace_id,
        name: name
      )

      expect(skillset.display_name).to eq(name)
    end

    it 'does not strip names like test__1 when that is not the full __account_id_workspace_id suffix' do
      name = 'test__1'
      skillset = FactoryBot.create(
        :skillset,
        account_id: account.id,
        workspace_id: workspace_id,
        name: name
      )

      expected_suffix = "__#{account.id}_#{workspace_id}"
      expect(name).not_to end_with(expected_suffix)
      expect(skillset.display_name).to eq(name)
    end
  end

  describe '.conflicting_meta' do
    def conflicting_scope(**kwargs)
      described_class.where(account_id: account.id, workspace_id: workspace_id).conflicting_meta(**kwargs)
    end

    let!(:skillset1) do
      FactoryBot.create(
        :skillset,
        account_id: account.id,
        workspace_id: workspace_id,
        name: "Skillset one #{SecureRandom.hex(4)}",
        meta: {
          keywords: %w[refund payment],
          sample_ticket_ids: [1, 2]
        }
      )
    end

    let!(:skillset2) do
      FactoryBot.create(
        :skillset,
        account_id: account.id,
        workspace_id: workspace_id,
        name: "Skillset two #{SecureRandom.hex(4)}",
        meta: {
          keywords: ['login'],
          sample_ticket_ids: [3]
        }
      )
    end

    let!(:skillset3) do
      FactoryBot.create(
        :skillset,
        account_id: account.id,
        workspace_id: workspace_id,
        name: "Skillset three #{SecureRandom.hex(4)}",
        meta: {
          keywords: ['shipping'],
          sample_ticket_ids: [4]
        }
      )
    end

    let!(:skillset_without_meta) do
      FactoryBot.create(
        :skillset,
        account_id: account.id,
        workspace_id: workspace_id,
        name: "Skillset no meta #{SecureRandom.hex(4)}",
        meta: nil
      )
    end

    context 'when both inputs are blank' do
      it 'returns none' do
        expect(conflicting_scope(keywords: [], sample_ticket_ids: [])).to be_empty
        expect(conflicting_scope).to be_empty
      end
    end

    context 'when only keywords are provided' do
      it 'returns matching skillsets' do
        result = conflicting_scope(keywords: ['refund'])

        expect(result).to contain_exactly(skillset1)
      end

      it 'returns empty when no match' do
        result = conflicting_scope(keywords: ['nonexistent'])

        expect(result).to be_empty
      end
    end

    context 'when only sample_ticket_ids are provided' do
      it 'returns matching skillsets' do
        result = conflicting_scope(sample_ticket_ids: [3])

        expect(result).to contain_exactly(skillset2)
      end

      it 'returns empty when no match' do
        result = conflicting_scope(sample_ticket_ids: [999])

        expect(result).to be_empty
      end
    end

    context 'when both keywords and sample_ticket_ids are provided' do
      it 'uses OR logic (matches either condition)' do
        result = conflicting_scope(
          keywords: ['login'],
          sample_ticket_ids: [4]
        )

        expect(result).to contain_exactly(skillset2, skillset3)
      end
    end

    context 'when meta fields are missing or null' do
      it 'does not break and ignores those records' do
        result = conflicting_scope(keywords: ['refund'])

        expect(result).to include(skillset1)
        expect(result).not_to include(skillset_without_meta)
      end
    end

    context 'when multiple overlaps exist' do
      it 'returns records with partial overlaps' do
        result = conflicting_scope(keywords: %w[refund login])

        expect(result).to contain_exactly(skillset1, skillset2)
      end
    end
  end

  describe '.search_by_name' do
    let(:base_scope) { described_class.where(account_id: account.id, workspace_id: workspace_id) }

    let!(:refund_skillset) do
      FactoryBot.create(
        :skillset,
        account_id: account.id,
        workspace_id: workspace_id,
        name: "Refund flow #{SecureRandom.hex(4)}",
        meta: {}
      )
    end

    let!(:billing_skillset) do
      FactoryBot.create(
        :skillset,
        account_id: account.id,
        workspace_id: workspace_id,
        name: "Billing other #{SecureRandom.hex(4)}",
        meta: {}
      )
    end

    it 'returns the relation unchanged when query is blank', testID: %w[61805724] do
      without_search = base_scope.ids.sort
      expect(base_scope.search_by_name(nil).ids.sort).to eq(without_search)
      expect(base_scope.search_by_name('').ids.sort).to eq(without_search)
      expect(base_scope.search_by_name("  \t  ").ids.sort).to eq(without_search)
    end

    it 'finds a skillset when the query is the exact full name', testID: %w[61805757] do
      expect(base_scope.search_by_name(refund_skillset.name).ids).to eq([refund_skillset.id])
    end

    it 'finds a skillset when the query matches part of the name', testID: %w[61805758] do
      expect(base_scope.search_by_name('Refund')).to include(refund_skillset)
      expect(base_scope.search_by_name('Refund')).not_to include(billing_skillset)
    end

    it 'filters by name with LIKE when query is present', testID: %w[61805712 61805713 61805714] do
      result = base_scope.search_by_name('Refund flow')

      expect(result).to include(refund_skillset)
      expect(result).not_to include(billing_skillset)

      expect(base_scope.search_by_name('refund flow')).to include(refund_skillset)
    end

    it 'returns no records when query matches no name', testID: %w[61805721] do
      result = base_scope.search_by_name("nomatch_#{SecureRandom.hex(8)}")

      expect(result).to be_empty
    end

    it 'escapes % and _ in the query so they match literally in names', testID: %w[61805723] do
      token = "p%_#{SecureRandom.hex(2)}_literal"
      matching = FactoryBot.create(
        :skillset,
        account_id: account.id,
        workspace_id: workspace_id,
        name: "Name #{token} suffix",
        meta: {}
      )

      result = base_scope.search_by_name(token)

      expect(result).to include(matching)
      expect(result).not_to include(billing_skillset, refund_skillset)
    end
  end
end
