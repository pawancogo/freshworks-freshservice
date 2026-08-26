# frozen_string_literal: true

require 'rails_helper'

RSpec.describe SkillCore::Skillsets::PurgeService, type: :service do
  setup :activate_authlogic

  let(:account) { @account }
  let(:workspace) { Workspace.current }
  let(:workspace_id) { workspace.display_id }

  before do
    @account = Account.fetch_by_id(@account.id).make_current
    login_admin
    @account.workspaces.primary_workspace.make_current
    allow(account.workspaces).to receive(:find_by).with(display_id: workspace_id).and_return(workspace)
  end

  describe '#initialize' do
    subject(:purge_service) { described_class.new(account: account, workspace_id: 1, skillset_ids: []) }

    it 'stores account, workspace_id, and skillset_ids' do
      expect(purge_service.account).to eq(account)
      expect(purge_service.workspace_id).to eq(1)
      expect(purge_service.skillset_ids).to eq([])
    end
  end

  describe '#call' do
    let(:schema_less_scope) { double('schema_less_tickets_relation') }

    before do
      allow(workspace).to receive(:schema_less_tickets).and_return(schema_less_scope)
    end

    context 'when published deleted skillsets exist' do
      let(:skillset_ids) { [deleted1.id, deleted2.id] }

      subject(:purge_service) { described_class.new(account: account, workspace_id: workspace_id, skillset_ids: skillset_ids) }

      let!(:deleted1) do
        FactoryBot.create(
          :skillset,
          :deleted,
          account_id: account.id,
          workspace_id: workspace_id,
          name: "Purge one #{SecureRandom.hex(4)}"
        )
      end

      let!(:deleted2) do
        FactoryBot.create(
          :skillset,
          :deleted,
          account_id: account.id,
          workspace_id: workspace_id,
          name: "Purge two #{SecureRandom.hex(4)}"
        )
      end

      let!(:active_published) do
        FactoryBot.create(
          :skillset,
          account_id: account.id,
          workspace_id: workspace_id,
          name: "Active #{SecureRandom.hex(4)}"
        )
      end

      let!(:draft_skillset) do
        FactoryBot.create(
          :skillset,
          :draft,
          account_id: account.id,
          workspace_id: workspace_id,
          name: "Draft #{SecureRandom.hex(4)}"
        )
      end

      let!(:archived_published) do
        FactoryBot.create(
          :skillset,
          :archived,
          account_id: account.id,
          workspace_id: workspace_id,
          name: "Archived #{SecureRandom.hex(4)}"
        )
      end

      it 'destroys only published deleted skillsets and leaves other rows',
         testID: %w[61807176 61810126 61810138] do
        expect(schema_less_scope).to receive(:update_all_in_batches).with(
          { long_tc10: nil },
          { long_tc10: match_array([deleted1.id, deleted2.id]) },
          hash_including(
            exec_method_name: { push_to_central_v2: nil },
            exec_method_relation: 'ticket',
            exec_method_class: Helpdesk::Ticket,
            select: ['helpdesk_schema_less_tickets.id', 'ticket_id']
          )
        )

        purge_service.call

        skillset_ids = [
          deleted1.id,
          deleted2.id,
          active_published.id,
          draft_skillset.id,
          archived_published.id
        ]
        remaining_ids = workspace.skillsets.where(id: skillset_ids).ids
        expect(remaining_ids).to match_array(
          [active_published.id, draft_skillset.id, archived_published.id]
        )
      end
    end

    context 'when there are no published deleted skillsets' do
      let(:skillset_ids) { [] }

      subject(:purge_service) { described_class.new(account: account, workspace_id: workspace_id, skillset_ids: skillset_ids) }

      let!(:active_only) do
        FactoryBot.create(
          :skillset,
          account_id: account.id,
          workspace_id: workspace_id,
          name: "Only active #{SecureRandom.hex(4)}"
        )
      end

      it 'does not call schema_less_tickets cleanup' do
        expect(schema_less_scope).not_to receive(:update_all_in_batches)

        purge_service.call

        expect(workspace.skillsets.exists?(active_only.id)).to be(true)
      end
    end
  end
end
