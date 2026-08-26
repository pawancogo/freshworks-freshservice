# frozen_string_literal: true

require 'rails_helper'

RSpec.describe SkillCore::Skillsets::ReorderService, type: :service do
  setup :activate_authlogic

  let(:account) { @account }
  let(:workspace) { Workspace.current }
  let(:workspace_id) { workspace.display_id }

  before do
    @account = Account.fetch_by_id(@account.id).make_current
    login_admin
    @account.workspaces.primary_workspace.make_current
  end

  subject(:service) { described_class.new(workspace: workspace) }

  def skillsets_in_workspace
    SkillCore::Skillset.where(account_id: account.id, workspace_id: workspace_id)
  end

  describe '#call' do
    let!(:archived_b) do
      FactoryBot.create(
        :skillset,
        :archived,
        account_id: account.id,
        workspace_id: workspace_id,
        status: SkillCore::Skillsets::Constants::STATUS[:published],
        name: 'Omega'
      )
    end

    let!(:active_a) do
      FactoryBot.create(
        :skillset,
        account_id: account.id,
        workspace_id: workspace_id,
        state: SkillCore::Skillsets::Constants::STATE[:active],
        status: SkillCore::Skillsets::Constants::STATUS[:published],
        name: 'Alpha'
      )
    end

    let!(:default_skillset) do
      FactoryBot.create(
        :skillset,
        :default,
        account_id: account.id,
        workspace_id: workspace_id,
        state: SkillCore::Skillsets::Constants::STATE[:active],
        status: SkillCore::Skillsets::Constants::STATUS[:published],
        name: 'Others'
      )
    end

    let!(:archived_a) do
      FactoryBot.create(
        :skillset,
        :archived,
        account_id: account.id,
        workspace_id: workspace_id,
        status: SkillCore::Skillsets::Constants::STATUS[:published],
        name: 'Gamma'
      )
    end

    let!(:active_b) do
      FactoryBot.create(
        :skillset,
        account_id: account.id,
        workspace_id: workspace_id,
        state: SkillCore::Skillsets::Constants::STATE[:active],
        status: SkillCore::Skillsets::Constants::STATUS[:published],
        name: 'Beta'
      )
    end

    let!(:deleted_skillset) do
      FactoryBot.create(
        :skillset,
        :deleted,
        account_id: account.id,
        workspace_id: workspace_id,
        status: SkillCore::Skillsets::Constants::STATUS[:published],
        name: 'Should Not Move'
      )
    end

    it 'shows positions before and after: published rows become active (A-Z), default, archived (A-Z); deleted unchanged' do
      before_rows = skillsets_in_workspace.order(:position).pluck(:name, :position)
      expect(before_rows).to eq([
        ['Omega', 1],
        ['Alpha', 2],
        ['Others', 3],
        ['Gamma', 4],
        ['Beta', 5],
        ['Should Not Move', 6]
      ])

      deleted_position_before = deleted_skillset.reload.position

      service.call

      published_non_deleted = skillsets_in_workspace
        .where(status: SkillCore::Skillsets::Constants::STATUS[:published])
        .where.not(state: SkillCore::Skillsets::Constants::STATE[:deleted])
        .order(:position)
        .pluck(:name, :position)

      expect(published_non_deleted).to eq([
        ['Alpha', 1],
        ['Beta', 2],
        ['Others', 3],
        ['Gamma', 4],
        ['Omega', 5]
      ])

      expect(deleted_skillset.reload.position).to eq(deleted_position_before)

      expect(skillsets_in_workspace.order(:position).pluck(:name, :position)).to eq([
        ['Alpha', 1],
        ['Beta', 2],
        ['Others', 3],
        ['Gamma', 4],
        ['Omega', 5],
        ['Should Not Move', deleted_position_before]
      ])
    end

    it 'places default after all active even if alphabetically earlier' do
      default_skillset.update!(name: 'Aardvark')

      service.call

      ordered = skillsets_in_workspace
        .where.not(state: SkillCore::Skillsets::Constants::STATE[:deleted])
        .order(:position)
        .pluck(:name)

      expect(ordered).to eq([
        'Alpha',
        'Beta',
        'Aardvark', # should NOT come before Alpha
        'Gamma',
        'Omega'
      ])
    end

    context 'when a draft exists alongside published skillsets' do
      let!(:draft_skillset) do
        FactoryBot.create(
          :skillset,
          :draft,
          account_id: account.id,
          workspace_id: workspace_id,
          name: "Draft #{SecureRandom.hex(4)}"
        ).tap { |s| s.update_column(:position, 3) }
      end

      it 'does not change draft position (only published rows are reordered)' do
        service.call

        expect(draft_skillset.reload.position).to eq(3)
      end
    end

    context 'when connection.execute raises' do
      before do
        allow(ActiveRecord::Base.connection).to receive(:execute).and_raise(StandardError.new('DB error'))
        allow(TaggedLogWriter).to receive(:error)
      end

      it 'logs and does not raise' do
        expect { service.call }.not_to raise_error

        expect(TaggedLogWriter).to have_received(:error).with(
          hash_including(tag: 'SKILLSET-REORDER', msg: a_string_matching(/DB error/))
        )
      end
    end
  end
end
