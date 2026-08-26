# frozen_string_literal: true

require "#{ROOT}/components/skill_core/lib/skill_core/skillsets/state_change_computer"

class Array
  def present?
    !empty?
  end
end

RSpec.describe SkillCore::Skillsets::StateChangeComputer, type: :unit do
  before do
    stub_const(
      'SkillCore::Skillsets::Constants::STATE_CHANGES',
      {
        new: 0,
        edited: 1,
        archived: 2,
        restored: 3,
        deleted: 4
      }.freeze
    )
  end

  let(:constants) { SkillCore::Skillsets::Constants::STATE_CHANGES }
  let(:child_parent_id) { double('parent_id', present?: true) }

  describe '.compute' do
    it 'returns new for a standalone draft skillset' do
      skillset = double(
        'SkillCore::Skillset',
        parent: nil,
        parent_id: nil,
        name: 'New draft',
        description: 'Desc',
        meta: {},
        draft?: true,
        published?: false,
        is_latest_version?: true,
        archived?: false,
        deleted?: false
      )

      expect(described_class.compute(skillset)).to eq([constants[:new]])
    end

    it 'returns empty for a published skillset that is the latest version' do
      skillset = double(
        'SkillCore::Skillset',
        parent: nil,
        parent_id: nil,
        name: 'Published',
        description: 'Desc',
        meta: {},
        draft?: false,
        published?: true,
        is_latest_version?: true,
        archived?: false,
        deleted?: false
      )

      expect(described_class.compute(skillset)).to eq([])
    end

    it 'returns edited when a draft differs from its parent by name', testID: %w[61807015 61811211 TC-61811856] do
      parent = double('Parent', name: 'Parent', description: 'Same', archived?: false, meta: {})
      skillset = double(
        'SkillCore::Skillset',
        parent: parent,
        parent_id: child_parent_id,
        name: 'Changed',
        description: 'Same',
        meta: {},
        draft?: true,
        published?: false,
        is_latest_version?: true,
        archived?: false,
        deleted?: false
      )

      expect(described_class.compute(skillset)).to eq([constants[:edited]])
    end

    it 'returns edited when keywords differ from parent', testID: %w[61807015 61811211] do
      parent = double('Parent', name: 'Same', description: 'Desc', archived?: false,
                                  meta: { keywords: %w[alpha], sample_ticket_ids: [] })
      skillset = double(
        'SkillCore::Skillset',
        parent: parent,
        parent_id: child_parent_id,
        name: 'Same',
        description: 'Desc',
        meta: { keywords: %w[beta], sample_ticket_ids: [] },
        draft?: true,
        published?: false,
        is_latest_version?: true,
        archived?: false,
        deleted?: false
      )

      expect(described_class.compute(skillset)).to eq([constants[:edited]])
    end

    it 'returns edited when draft adds keywords and parent meta is nil', testID: %w[61807015 61811211] do
      parent = double('Parent', name: 'Same', description: 'Desc', archived?: false, meta: nil)
      skillset = double(
        'SkillCore::Skillset',
        parent: parent,
        parent_id: child_parent_id,
        name: 'Same',
        description: 'Desc',
        meta: { keywords: %w[first], sample_ticket_ids: [] },
        draft?: true,
        published?: false,
        is_latest_version?: true,
        archived?: false,
        deleted?: false
      )

      expect(described_class.compute(skillset)).to eq([constants[:edited]])
    end

    it 'returns edited when parent had keywords and draft meta has none', testID: %w[61807015 61811211] do
      parent = double('Parent', name: 'Same', description: 'Desc', archived?: false,
                                  meta: { keywords: %w[removed], sample_ticket_ids: [] })
      skillset = double(
        'SkillCore::Skillset',
        parent: parent,
        parent_id: child_parent_id,
        name: 'Same',
        description: 'Desc',
        meta: {},
        draft?: true,
        published?: false,
        is_latest_version?: true,
        archived?: false,
        deleted?: false
      )

      expect(described_class.compute(skillset)).to eq([constants[:edited]])
    end

    it 'returns edited when description differs from parent', testID: %w[61807015 61811211] do
      parent = double('Parent', name: 'Same', description: 'Original', archived?: false, meta: {})
      skillset = double(
        'SkillCore::Skillset',
        parent: parent,
        parent_id: child_parent_id,
        name: 'Same',
        description: 'Updated',
        meta: {},
        draft?: true,
        published?: false,
        is_latest_version?: true,
        archived?: false,
        deleted?: false
      )

      expect(described_class.compute(skillset)).to eq([constants[:edited]])
    end

    it 'returns edited when sample_ticket_ids differ from parent', testID: %w[61807015 61811211] do
      parent = double('Parent', name: 'Same', description: 'Desc', archived?: false,
                                  meta: { keywords: [], sample_ticket_ids: [1, 2] })
      skillset = double(
        'SkillCore::Skillset',
        parent: parent,
        parent_id: child_parent_id,
        name: 'Same',
        description: 'Desc',
        meta: { keywords: [], sample_ticket_ids: [3] },
        draft?: true,
        published?: false,
        is_latest_version?: true,
        archived?: false,
        deleted?: false
      )

      expect(described_class.compute(skillset)).to eq([constants[:edited]])
    end

    it 'returns restored when parent is archived and draft is active', testID: %w[61811217] do
      parent = double('Parent', name: 'Parent', description: 'Same', archived?: true, meta: {})
      skillset = double(
        'SkillCore::Skillset',
        parent: parent,
        parent_id: child_parent_id,
        name: 'Parent',
        description: 'Same',
        meta: {},
        draft?: true,
        published?: false,
        is_latest_version?: true,
        archived?: false,
        deleted?: false,
        active?: true
      )

      expect(described_class.compute(skillset)).to eq([constants[:restored]])
    end

    it 'returns archived when parent is active and draft is archived', testID: %w[61807208 61811213 TC-61811855] do
      parent = double('Parent', name: 'Parent', description: 'Same', archived?: false, meta: {})
      skillset = double(
        'SkillCore::Skillset',
        parent: parent,
        parent_id: child_parent_id,
        name: 'Parent',
        description: 'Same',
        meta: {},
        draft?: true,
        published?: false,
        is_latest_version?: true,
        archived?: true,
        deleted?: false
      )

      expect(described_class.compute(skillset)).to eq([constants[:archived]])
    end

    it 'returns only deleted when parent is archived and draft is deleted', testID: %w[61811212] do
      parent = double('Parent', name: 'Parent', description: 'Same', archived?: true, meta: {})
      skillset = double(
        'SkillCore::Skillset',
        parent: parent,
        parent_id: child_parent_id,
        name: 'Parent',
        description: 'Same',
        meta: {},
        draft?: true,
        published?: false,
        is_latest_version?: true,
        archived?: false,
        deleted?: true,
        active?: false
      )

      expect(described_class.compute(skillset)).to eq([constants[:deleted]])
    end

    it 'returns restored and edited when draft is restored and also differs from parent', testID: %w[61811226 TC-61811857 TC-61811861 TC-61811864] do
      parent = double('Parent', name: 'Parent', description: 'Original', archived?: true, meta: {})
      skillset = double(
        'SkillCore::Skillset',
        parent: parent,
        parent_id: child_parent_id,
        name: 'Renamed',
        description: 'Original',
        meta: {},
        draft?: true,
        published?: false,
        is_latest_version?: true,
        archived?: false,
        deleted?: false,
        active?: true
      )

      expect(described_class.compute(skillset)).to eq([constants[:restored], constants[:edited]])
    end

    it 'returns archived and edited if skillset archived and content differs from parent', testID: %w[61811213 61807234 TC-61811860] do
      parent = double('Parent', name: 'Parent', description: 'Same', archived?: false, meta: {})
      skillset = double(
        'SkillCore::Skillset',
        parent: parent,
        parent_id: child_parent_id,
        name: 'Different name',
        description: 'Same',
        meta: {},
        draft?: true,
        published?: false,
        is_latest_version?: true,
        archived?: true,
        deleted?: false
      )

      expect(described_class.compute(skillset)).to eq([constants[:edited], constants[:archived]])
    end
  end

  describe '#keywords_modified?' do
    it 'returns true when the draft dropped all parent keywords' do
      parent = double('Parent', meta: { keywords: %w[removed] })
      skillset = double('Skillset', parent: parent, meta: { keywords: [] })

      expect(described_class.send(:keywords_modified?, skillset)).to be true
    end

    it 'returns true when the draft added keywords the parent does not have' do
      parent = double('Parent', meta: { keywords: [] })
      skillset = double('Skillset', parent: parent, meta: { keywords: %w[only_draft] })

      expect(described_class.send(:keywords_modified?, skillset)).to be true
    end

    it 'returns false when the parent and draft keyword lists are identical' do
      kws = %w[one two]
      parent = double('Parent', meta: { keywords: kws })
      skillset = double('Skillset', parent: parent, meta: { keywords: kws })

      expect(described_class.send(:keywords_modified?, skillset)).to be false
    end

    it 'returns true when draft meta is nil but the parent still has keywords' do
      parent = double('Parent', meta: { keywords: %w[only_on_parent] })
      skillset = double('Skillset', parent: parent, meta: nil)

      expect(described_class.send(:keywords_modified?, skillset)).to be true
    end

    it 'returns true when parent meta is nil but the draft has keywords' do
      parent = double('Parent', meta: nil)
      skillset = double('Skillset', parent: parent, meta: { keywords: %w[only_on_draft] })

      expect(described_class.send(:keywords_modified?, skillset)).to be true
    end
  end
end
