# frozen_string_literal: true

require "#{ROOT}/components/skill_core/app/services/skill_core/entity_fetch_service"

unless Object.method_defined?(:blank?)
  class Object
    def blank?
      respond_to?(:empty?) ? empty? : !self
    end
  end
end

RSpec.describe SkillCore::EntityFetchService, type: :unit do
  let(:user) { double('User') }
  let(:display_ids) { [10_001, 10_002] }
  let(:visible_scope) { instance_double('ActiveRecord::Relation') }
  let(:active_relation) { instance_double('ActiveRecord::Relation') }
  let(:account) { double('Account', ticket_archival?: ticket_archival, archived_tickets: archived_root) }
  let(:ticket_archival) { false }
  let(:archived_root) { instance_double('ActiveRecord::Relation') }
  let(:workspace) do
    double('skill_core_entity_fetch_workspace', tickets: tickets_assoc, account: account, id: 2)
  end
  let(:tickets_assoc) { double('tickets_association') }

  describe '#fetch_tickets' do
    before do
      allow(tickets_assoc).to receive(:visible).and_return(visible_scope)
      allow(visible_scope).to receive(:where).with(display_id: display_ids).and_return(active_relation)
    end

    it 'returns [] when display_ids is blank' do
      expect(described_class.fetch_tickets(display_ids: [], workspace: workspace)).to eq([])
      expect(described_class.fetch_tickets(display_ids: nil, workspace: workspace)).to eq([])
    end

    it 'does not apply permissible scope' do
      expect(visible_scope).not_to receive(:permissible)
      described_class.fetch_tickets(display_ids: display_ids, workspace: workspace)
    end

    it 'filters visible tickets by display_id', testID: %w[61806772] do
      expect(visible_scope).to receive(:where).with(display_id: display_ids).and_return(active_relation)
      expect(described_class.fetch_tickets(display_ids: display_ids, workspace: workspace)).to eq(active_relation)
    end

    context 'when ticket archival is enabled' do
      let(:ticket_archival) { true }
      let(:archived_filtered) { instance_double('ActiveRecord::Relation') }

      before do
        allow(archived_root).to receive(:where).with(display_id: display_ids, workspace_id: 2).and_return(archived_filtered)
      end

      it 'merges archived tickets for the workspace' do
        expect(active_relation).to receive(:+).with(archived_filtered).and_return(:merged)
        expect(described_class.fetch_tickets(display_ids: display_ids, workspace: workspace)).to eq(:merged)
      end
    end
  end

  describe '#fetch_permissible_tickets' do
    let(:permissible_scope) { instance_double('ActiveRecord::Relation') }

    before do
      allow(tickets_assoc).to receive(:visible).and_return(visible_scope)
      allow(visible_scope).to receive(:permissible).with(user).and_return(permissible_scope)
      allow(permissible_scope).to receive(:where).with(display_id: display_ids).and_return(active_relation)
    end

    it 'returns [] when display_ids is blank' do
      expect(described_class.fetch_permissible_tickets(display_ids: [], workspace: workspace, user: user)).to eq([])
    end

    it 'applies permissible for the given user' do
      expect(visible_scope).to receive(:permissible).with(user).and_return(permissible_scope)
      described_class.fetch_permissible_tickets(display_ids: display_ids, workspace: workspace, user: user)
    end

    it 'returns the filtered relation' do
      expect(described_class.fetch_permissible_tickets(display_ids: display_ids, workspace: workspace, user: user)).to eq(active_relation)
    end

    context 'when ticket archival is enabled' do
      let(:ticket_archival) { true }
      let(:archived_permissible) { instance_double('ActiveRecord::Relation') }
      let(:archived_filtered) { instance_double('ActiveRecord::Relation') }

      before do
        allow(archived_root).to receive(:permissible).with(user).and_return(archived_permissible)
        allow(archived_permissible).to receive(:where).with(display_id: display_ids, workspace_id: 2).and_return(archived_filtered)
      end

      it 'merges permissible archived tickets' do
        expect(active_relation).to receive(:+).with(archived_filtered).and_return(:merged)
        expect(described_class.fetch_permissible_tickets(display_ids: display_ids, workspace: workspace, user: user)).to eq(:merged)
      end
    end
  end
end
