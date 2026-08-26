# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Freddy::Acl::Ticket, type: :unit do
  include TicketHelper

  setup :activate_authlogic

  let(:requester) { add_new_user(@account, active: true) }
  let(:parent_ticket) { create_ticket(requester_id: requester.id) }

  describe '#initialize' do
    it 'normalizes params through to_unsafe_h when ActionController::Parameters' do
      t1 = create_ticket(requester_id: requester.id)
      raw = ActionController::Parameters.new(
        user_id: requester.id,
        ids: [t1.display_id],
        module: 'ticket'
      ).permit!
      acl = described_class.new(params: raw)
      expect(acl.instance_variable_get(:@params)[:ids]).to eq([t1.display_id])
    end

    it 'normalizes params through to_h when a plain Hash is passed' do
      t1 = create_ticket(requester_id: requester.id)
      raw = { user_id: requester.id, ids: [t1.display_id], module: 'ticket' }
      acl = described_class.new(params: raw)
      expect(acl.instance_variable_get(:@params)[:ids]).to eq([t1.display_id])
    end
  end

  describe '.parent_ticket_from_context' do
    it 'returns nil when context display id is blank' do
      expect(described_class.parent_ticket_from_context(nil)).to be_nil
      expect(described_class.parent_ticket_from_context('')).to be_nil
    end

    it 'returns nil when context display id is not positive' do
      expect(described_class.parent_ticket_from_context('0')).to be_nil
      expect(described_class.parent_ticket_from_context('-1')).to be_nil
    end

    it 'returns the visible ticket when display id exists' do
      expect(described_class.parent_ticket_from_context(parent_ticket.display_id)).to eq(parent_ticket)
    end
  end

  describe '.accessible_parent_ticket' do
    it 'returns the ticket when the user is the requester' do
      user = instance_double(User, id: 101)
      ticket = instance_double('Helpdesk::Ticket')
      allow(ticket).to receive(:requester_id).and_return(101)

      relation = double('relation')
      allow(Account).to receive_message_chain(:current, :tickets, :visible).and_return(relation)
      allow(relation).to receive(:find_by).with(display_id: '9').and_return(ticket)

      expect(described_class.accessible_parent_ticket('9', user)).to eq(ticket)
    end

    it 'returns nil when the user cannot access the visible ticket' do
      user = instance_double(User, id: 101)
      ticket = instance_double('Helpdesk::Ticket')
      allow(ticket).to receive(:requester_id).and_return(999)
      allow(ticket).to receive(:accessible_in_helpdesk?).with(user).and_return(false)

      relation = double('relation')
      allow(Account).to receive_message_chain(:current, :tickets, :visible).and_return(relation)
      allow(relation).to receive(:find_by).with(display_id: '9').and_return(ticket)

      expect(described_class.accessible_parent_ticket('9', user)).to be_nil
    end
  end

  def ticket_acl_params(ids:, user_id: requester.id, context_id: parent_ticket.display_id, context_type: 'similar_incident_suggester')
    {
      module: 'ticket',
      user_id: user_id,
      ids: ids,
      meta: { context_id: context_id, context_type: context_type }
    }.with_indifferent_access
  end

  def ticket_acl_params_without_meta(ids:, user_id: requester.id)
    {
      module: 'ticket',
      user_id: user_id,
      ids: ids
    }.with_indifferent_access
  end

  def stub_acl_user_as_agent(acl)
    u = acl.send(:user)
    allow(u).to receive(:agent?).and_return(true)
  end

  def stub_permissible_query_allow_all
    allow(Helpdesk::Ticket).to receive(:permissible_query).and_return('1=1')
  end

  describe '#ordered_permissible_tickets_for_display_ids' do
    it 'returns [] when ids is empty' do
      acl = described_class.new(params: ticket_acl_params_without_meta(ids: []))
      expect(acl.send(:ordered_permissible_tickets_for_display_ids)).to eq([])
    end

    it 'queries visible permissible tickets for the request user by display id' do
      t1 = create_ticket(requester_id: requester.id)
      acl = described_class.new(params: ticket_acl_params_without_meta(ids: [t1.display_id]))
      stub_acl_user_as_agent(acl)
      stub_permissible_query_allow_all
      result = acl.send(:ordered_permissible_tickets_for_display_ids)
      expect(result).to eq([t1])
    end

    it 'preserves request order and drops display ids with no matching permissible ticket' do
      t1 = create_ticket(requester_id: requester.id)
      missing_display_id = t1.display_id + 999_000_000
      acl = described_class.new(params: ticket_acl_params_without_meta(ids: [t1.display_id, missing_display_id]))
      stub_acl_user_as_agent(acl)
      stub_permissible_query_allow_all
      result = acl.send(:ordered_permissible_tickets_for_display_ids)
      expect(result).to eq([t1])
    end

    it 'returns [] for non-agents (same effective outcome as SimilarTickets when permissible does not apply)' do
      t1 = create_ticket(requester_id: requester.id)
      acl = described_class.new(params: ticket_acl_params_without_meta(ids: [t1.display_id]))
      allow(acl).to receive(:user).and_wrap_original do |method|
        u = method.call
        allow(u).to receive(:agent?).and_return(false)
        u
      end

      expect(acl.send(:ordered_permissible_tickets_for_display_ids)).to eq([])
    end
  end

  describe '#context_id' do
    it 'reads context_id when meta is ActionController::Parameters' do
      acl = described_class.new(params: ticket_acl_params(ids: [1]))
      meta_params = ActionController::Parameters.new(
        context_id: parent_ticket.display_id,
        context_type: 'similar_incident_suggester'
      )
      acl.instance_variable_set(:@params, acl.instance_variable_get(:@params).merge(meta: meta_params))
      expect(acl.send(:context_id)).to eq(parent_ticket.display_id)
    end
  end

  describe '#user' do
    after { User.current = nil }

    it 'loads the user and calls make_current' do
      acl = described_class.new(params: ticket_acl_params(ids: [parent_ticket.display_id]))
      expect(acl.send(:user)).to eq(requester)
      expect(User.current).to eq(requester)
    end
  end

  describe '#downvoted_display_ids' do
    it 'loads negative feedback for the parent ticket context' do
      child = create_ticket(requester_id: requester.id, workspace_id: parent_ticket.workspace_id, ticket_type: parent_ticket.ticket_type)
      acl = described_class.new(params: ticket_acl_params(ids: [child.display_id]))
      expect(acl.send(:downvoted_display_ids)).to be_a(Set)
    end

    it 'stores plucked context_id values as returned for comparison with ticket display_id' do
      acl = described_class.new(params: ticket_acl_params(ids: [1]))
      feedback_scope = double('feedback_scope')
      allow(::UserFeedback::Feedback).to receive(:where).with(
        sentiment: 'negative',
        parent_context_id: parent_ticket.display_id,
        account_id: @account.id
      ).and_return(feedback_scope)
      allow(feedback_scope).to receive(:pluck).with(:context_id).and_return([10])

      expect(acl.send(:downvoted_display_ids)).to eq(Set.new([10]))
    end
  end

  describe '#filter_and_map_results' do
    it 'removes downvoted tickets when context_type is similar_incident_suggester' do
      t1 = create_ticket(requester_id: requester.id, workspace_id: parent_ticket.workspace_id, ticket_type: parent_ticket.ticket_type)
      t2 = create_ticket(requester_id: requester.id, workspace_id: parent_ticket.workspace_id, ticket_type: parent_ticket.ticket_type)
      acl = described_class.new(params: ticket_acl_params(ids: [t1.display_id, t2.display_id]))
      allow(acl).to receive(:downvoted_display_ids).and_return(Set.new([t1.display_id]))
      tickets = [t1, t2]
      expect(acl.send(:filter_and_map_results, tickets)).to eq([t2.display_id])
    end

    it 'does not query downvotes when context_type is not similar_incident_suggester' do
      acl = described_class.new(params: ticket_acl_params(ids: [1]))
      allow(acl).to receive(:context_type).and_return('future_copilot_feature')
      allow(acl).to receive(:parent_ticket).and_return(parent_ticket)
      expect(acl).not_to receive(:downvoted_display_ids)
      t1 = double('Ticket', id: 101, display_id: 101)
      t2 = double('Ticket', id: 102, display_id: 102)
      expect(acl.send(:filter_and_map_results, [t1, t2])).to eq([101, 102])
    end
  end

  describe '#context_type' do
    it 'returns the context_type from meta' do
      acl = described_class.new(params: ticket_acl_params(ids: [parent_ticket.display_id]))
      expect(acl.send(:context_type)).to eq('similar_incident_suggester')
    end

    it 'reads context_type when meta is ActionController::Parameters' do
      acl = described_class.new(params: ticket_acl_params(ids: [1]))
      meta_params = ActionController::Parameters.new(
        context_id: parent_ticket.display_id,
        context_type: 'similar_incident_suggester'
      )
      acl.instance_variable_set(:@params, acl.instance_variable_get(:@params).merge(meta: meta_params))
      expect(acl.send(:context_type)).to eq('similar_incident_suggester')
    end

    it 'returns nil when meta is absent' do
      acl = described_class.new(params: ticket_acl_params_without_meta(ids: [1]))
      expect(acl.send(:context_type)).to be_nil
    end
  end

  describe '#fetch_permissible_tickets' do
    it 'returns [] when ordered permissible tickets are empty' do
      acl = described_class.new(params: ticket_acl_params_without_meta(ids: [1]))
      allow(acl).to receive(:ordered_permissible_tickets_for_display_ids).and_return([])

      expect(acl.send(:fetch_permissible_tickets)).to eq([])
    end
  end

  describe '#call' do
    it 'returns empty ticket_ids when ids is empty' do
      acl = described_class.new(params: ticket_acl_params_without_meta(ids: []))
      expect(acl.call).to eq(ticket_ids: [])
    end

    it 'returns display ids that are permissible and not downvoted, in request order' do
      t1 = create_ticket(requester_id: requester.id, workspace_id: parent_ticket.workspace_id, ticket_type: parent_ticket.ticket_type)
      t2 = create_ticket(requester_id: requester.id, workspace_id: parent_ticket.workspace_id, ticket_type: parent_ticket.ticket_type)
      allow(Freddy::SimilarTickets).to receive(:get_permissible_tickets).and_return([t1, t2])
      downvoted = Set.new([t1.display_id])
      allow_any_instance_of(described_class).to receive(:downvoted_display_ids).and_return(downvoted)

      acl = described_class.new(params: ticket_acl_params(ids: [t1.display_id, t2.display_id]))
      stub_acl_user_as_agent(acl)
      stub_permissible_query_allow_all
      response = acl.call

      expect(response[:ticket_ids]).to eq([t2.display_id])
    end

    it 'uses ACL-only path when meta is omitted (does not call SimilarTickets)' do
      expect(Freddy::SimilarTickets).not_to receive(:get_permissible_tickets)

      t1 = create_ticket(requester_id: requester.id)
      acl = described_class.new(params: ticket_acl_params_without_meta(ids: [t1.display_id]))
      allow(acl).to receive(:ordered_permissible_tickets_for_display_ids).and_return([t1])

      expect(acl.call[:ticket_ids]).to eq([t1.display_id])
    end

    it 'matches example: permissible display ids, downvoted 123 => [456]' do
      permissible_seed = [
        double('PermissibleTicket', id: 1, display_id: 123),
        double('PermissibleTicket', id: 2, display_id: 456)
      ]
      t123 = double('Ticket', id: 1, display_id: 123)
      t456 = double('Ticket', id: 2, display_id: 456)
      allow_any_instance_of(described_class).to receive(:ordered_permissible_tickets_for_display_ids).and_return(permissible_seed)
      allow(Freddy::SimilarTickets).to receive(:get_permissible_tickets).and_return([t123, t456])
      downvoted = Set.new([123])
      allow_any_instance_of(described_class).to receive(:downvoted_display_ids).and_return(downvoted)

      acl = described_class.new(params: ticket_acl_params(ids: [123, 456, 789], context_id: parent_ticket.display_id))
      stub_acl_user_as_agent(acl)
      response = acl.call

      expect(response[:ticket_ids]).to eq([456])
    end
  end
end
