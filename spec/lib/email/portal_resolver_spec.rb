# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Email::PortalResolver, type: :unit do
  def portal(id:, created_at:)
    instance_double('Portal', id: id, created_at: created_at)
  end

  def workspace(portals)
    ws = instance_double(Workspace, id: 1, portal_ids_with_global_mapping: portals.map(&:id))
    allow(ws).to receive(:is_a?) { |klass| klass == Workspace }
    ws
  end

  def portal_relation(portals)
    relation = double('Portal::Relation')
    allow(relation).to receive(:ids).and_return(portals.map(&:id))
    allow(relation).to receive(:to_a).and_return(portals)
    relation
  end

  def user(id:, portals:, deleted: false, forgotten: false)
    instance_double(
      'User',
      id: id,
      portals: portal_relation(portals),
      deleted?: deleted,
      forgotten?: forgotten
    )
  end

  let(:older_time) { Time.zone.parse('2020-01-01 00:00:00') }
  let(:newer_time) { Time.zone.parse('2022-01-01 00:00:00') }
  let(:newest_time) { Time.zone.parse('2024-01-01 00:00:00') }

  let(:p1) { portal(id: 1, created_at: older_time) }
  let(:p2) { portal(id: 2, created_at: newer_time) }
  let(:p3) { portal(id: 3, created_at: newest_time) }

  let(:account) do
    instance_double(
      'Account',
      main_portal_from_cache: p3,
      multiple_portals_itsm_enabled?: true,
      portals: [p1, p2, p3]
    )
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(Portal).to receive(:current).and_return(nil)
    allow(Portal).to receive(:all).and_return([p1, p2, p3])
    allow(Portal).to receive(:where) do |conditions|
      [p1, p2, p3].select { |portal_record| conditions[:id].include?(portal_record.id) }
    end
  end

  describe '.resolve' do
    it 'logs the error and falls back to the main portal for an unknown resolution_type' do
      expect(Rails.logger).to receive(:error).with(/Unknown resolution_type/).at_least(:once)

      resolved = described_class.resolve(resolution_type: :unknown)

      expect(resolved).to eq(p3)
    end

    context 'when multi-portal feature is disabled' do
      it 'returns nil without resolving' do
        allow(account).to receive(:multiple_portals_itsm_enabled?).and_return(false)

        expect(described_class.resolve(resolution_type: :workspace)).to be_nil
      end
    end

    context 'when account has only one portal' do
      it 'returns the main portal from cache and skips further resolution' do
        allow(account).to receive(:portals).and_return([p1])
        expect(Rails.logger).to receive(:info).with(/Only one portal/).at_least(:once)

        resolved = described_class.resolve(resolution_type: :workspace)

        expect(resolved).to eq(p3)
      end
    end

    context 'when resolution returns nil' do
      it 'falls back to the account main portal from cache' do
        resolved = described_class.resolve(resolution_type: :recipient)

        expect(resolved).to eq(p3)
      end
    end

    context 'requester resolution' do
      it 'uses the source portal when it is workspace-mapped and requester-accessible' do
        ws = workspace([p1, p2])
        requester = user(id: 10, portals: [p1, p2])

        resolved = described_class.resolve(
          resolution_type: :requester,
          requester: requester,
          workspace: ws,
          source_portal: p2
        )

        expect(resolved).to eq(p2)
      end

      it 'falls back to the oldest mapped workspace portal when requester has no access' do
        ws = workspace([p2, p1])
        requester = user(id: 11, portals: [])

        resolved = described_class.resolve(
          resolution_type: :requester,
          requester: requester,
          workspace: ws
        )

        expect(resolved).to eq(p1)
      end

      it 'falls back to the requester accessible portals when workspace is blank' do
        requester = user(id: 19, portals: [p2, p1])

        resolved = described_class.resolve(
          resolution_type: :requester,
          requester: requester
        )

        expect(resolved).to eq(p1)
      end

      it 'treats deleted requesters as having no accessible portals' do
        ws = workspace([p1, p2])
        requester = user(id: 23, portals: [p1, p2], deleted: true)

        resolved = described_class.resolve(
          resolution_type: :requester,
          requester: requester,
          workspace: ws
        )

        expect(resolved).to eq(p1)
      end
    end

    context 'workspace resolution' do
      it 'falls back to the oldest mapped workspace portal' do
        ws = workspace([p2, p1])

        resolved = described_class.resolve(
          resolution_type: :workspace,
          workspace: ws
        )

        expect(resolved).to eq(p1)
      end

      it 'returns the account main portal when workspace is blank' do
        resolved = described_class.resolve(resolution_type: :workspace)

        expect(resolved).to eq(p3)
      end

      it 'returns the account main portal for agent resolution when workspace is blank' do
        resolved = described_class.resolve(resolution_type: :agent)

        expect(resolved).to eq(p3)
      end

      it 'normalizes a non-Workspace workspace argument to nil before resolving' do
        non_workspace = instance_double('Account')
        allow(non_workspace).to receive(:is_a?) { |klass| klass == Account }

        resolved = described_class.resolve(
          resolution_type: :workspace,
          workspace: non_workspace
        )

        expect(resolved).to eq(p3)
      end
    end

    context 'non_user resolution' do
      it 'uses the source portal when it is still mapped to the workspace and requester-accessible' do
        ws = workspace([p1, p2])
        requester = user(id: 12, portals: [p2])

        resolved = described_class.resolve(
          resolution_type: :non_user,
          workspace: ws,
          requester: requester,
          source_portal: p2
        )

        expect(resolved).to eq(p2)
      end

      it 'falls back to the requester accessible portal before workspace default' do
        ws = workspace([p1, p2])
        requester = user(id: 13, portals: [p2])

        resolved = described_class.resolve(
          resolution_type: :non_user,
          workspace: ws,
          requester: requester
        )

        expect(resolved).to eq(p2)
      end
    end

    context 'global resolution' do
      it 'uses the oldest accessible portal for the recipient' do
        recipient = user(id: 14, portals: [p1, p2])

        resolved = described_class.resolve(
          resolution_type: :global_module,
          recipient: recipient
        )

        expect(resolved).to eq(p1)
      end

      it 'falls back to the default account portal when recipient has no accessible portals' do
        recipient = user(id: 15, portals: [])

        resolved = described_class.resolve(
          resolution_type: :global_module,
          recipient: recipient
        )

        expect(resolved).to eq(p3)
      end

      it 'uses the oldest portal accessible to the recipient within the workspace' do
        ws = workspace([p1, p2])
        recipient = user(id: 30, portals: [p2])

        resolved = described_class.resolve(
          resolution_type: :global_module,
          recipient: recipient,
          workspace: ws
        )

        expect(resolved).to eq(p2)
      end

      it 'uses the oldest workspace portal when recipient is blank' do
        ws = workspace([p2, p1])

        resolved = described_class.resolve(
          resolution_type: :global_module,
          workspace: ws
        )

        expect(resolved).to eq(p1)
      end
    end

    context 'recipient resolution' do
      it 'prefers the source portal when the recipient can access it in the workspace' do
        ws = workspace([p1, p2])
        recipient = user(id: 16, portals: [p2])
        requester = user(id: 17, portals: [p1])

        resolved = described_class.resolve(
          resolution_type: :recipient,
          recipient: recipient,
          requester: requester,
          workspace: ws,
          source_portal: p2
        )

        expect(resolved).to eq(p2)
      end

      it 'uses the oldest accessible recipient portal when no source portal applies' do
        ws = workspace([p1, p2, p3])
        recipient = user(id: 18, portals: [p1, p2])

        resolved = described_class.resolve(
          resolution_type: :recipient,
          recipient: recipient,
          workspace: ws
        )

        expect(resolved).to eq(p1)
      end

      it 'falls back to the oldest mapped workspace portal when recipient has no workspace access' do
        ws = workspace([p2, p1])
        recipient = user(id: 20, portals: [p3])

        resolved = described_class.resolve(
          resolution_type: :recipient,
          recipient: recipient,
          workspace: ws
        )

        expect(resolved).to eq(p1)
      end
    end

    context 'task fulfiller resolution' do
      it 'uses the oldest common requester and recipient portal when no source portal applies' do
        ws = workspace([p1, p2, p3])
        recipient = user(id: 21, portals: [p1, p2])
        requester = user(id: 22, portals: [p2, p3])

        resolved = described_class.resolve(
          resolution_type: :task_fulfiller,
          recipient: recipient,
          requester: requester,
          workspace: ws
        )

        expect(resolved).to eq(p2)
      end

      it 'prefers the source portal when both recipient and workspace allow it' do
        ws = workspace([p1, p2])
        recipient = user(id: 24, portals: [p1, p2])
        requester = user(id: 25, portals: [p1, p2])

        resolved = described_class.resolve(
          resolution_type: :task_fulfiller,
          recipient: recipient,
          requester: requester,
          workspace: ws,
          source_portal: p2
        )

        expect(resolved).to eq(p2)
      end

      it 'ignores the workspace-mapped source portal when the recipient cannot access it' do
        ws = workspace([p1, p2])
        recipient = user(id: 31, portals: [p1])
        requester = user(id: 32, portals: [p1])

        resolved = described_class.resolve(
          resolution_type: :task_fulfiller,
          recipient: recipient,
          requester: requester,
          workspace: ws,
          source_portal: p2
        )

        expect(resolved).to eq(p1)
      end

      it 'falls back to recipient portals when workspace is blank' do
        recipient = user(id: 26, portals: [p2, p1])
        requester = user(id: 27, portals: [p2])

        resolved = described_class.resolve(
          resolution_type: :task_fulfiller,
          recipient: recipient,
          requester: requester
        )

        expect(resolved).to eq(p2)
      end

      it 'ignores requester when requester is not valid' do
        ws = workspace([p1, p2])
        recipient = user(id: 28, portals: [p1, p2])
        requester = user(id: 29, portals: [p1], forgotten: true)

        resolved = described_class.resolve(
          resolution_type: :task_fulfiller,
          recipient: recipient,
          requester: requester,
          workspace: ws
        )

        expect(resolved).to eq(p1)
      end
    end
  end
end
