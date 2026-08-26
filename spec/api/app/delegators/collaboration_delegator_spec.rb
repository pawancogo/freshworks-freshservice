# frozen_string_literal: true
require 'spec_helper'
RSpec.describe CollaborationDelegator do
  setup :activate_authlogic
  include TicketHelper

  let(:ticket) { create_ticket }

  before { @agent.make_current }
  before_all do
    @agent.make_current
  end

  describe '#can_generate_summary?' do
    context 'when ticket_summary_enabled? returns false' do
      it 'should return errors' do
        allow_any_instance_of(CollaborationDelegator).to receive(:restricted_action?).and_return(false)
        allow_any_instance_of(CollaborationDelegator).to receive(:collab_required_action?).and_return(false)
        allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(false)
        subject = described_class.new({ context: 'tickets', context_id: ticket.display_id, group_id: '123456' }, :conversation_summary)
        expect(subject.valid?).to be_falsey
        error = subject.errors.where(:base).first
        expect(error.options[:code]).to eq(:access_denied)
      end
    end

    context 'when user does not have ticket summary privilege' do
      it 'should return errors' do
        allow_any_instance_of(CollaborationDelegator).to receive(:restricted_action?).and_return(false)
        allow_any_instance_of(CollaborationDelegator).to receive(:collab_required_action?).and_return(false)
        allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(false)
        subject = described_class.new({ context: 'tickets', context_id: ticket.display_id, group_id: '123456' }, :conversation_summary)
        expect(subject.valid?).to be_falsey
        error = subject.errors.where(:base).first
        expect(error.options[:code]).to eq(:access_denied)
      end
    end

    context 'when user has ticket summary privilege and collab_conversation_summary_enabled returns true' do
      it 'should not return errors' do
        allow_any_instance_of(CollaborationDelegator).to receive(:restricted_action?).and_return(false)
        allow_any_instance_of(CollaborationDelegator).to receive(:collab_required_action?).and_return(false)
        allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        subject = described_class.new({ context: 'tickets', context_id: ticket.display_id, group_id: '123456' }, :conversation_summary)
        expect(subject.valid?).to be_truthy
      end
    end
  end

  describe '#can_use_collaboration_api?' do
    context 'when user is business agent' do
      context 'when API is in allowed list' do
        it 'should not return any error' do
          allow_any_instance_of(CollaborationDelegator).to receive(:restricted_action?).and_return(false)
          allow_any_instance_of(User).to receive(:business_agent?).and_return(true)
          subject = described_class.new({ context: 'tickets', context_id: ticket.display_id, group_id: '123456' }, :aggregated_list)
          expect(subject.valid?).to be_truthy
        end
      end

      context 'when API is not in allowed list' do
        it 'should return error if workspace is it' do
          allow_any_instance_of(Account).to receive(:business_workspace?).and_return(false)
          allow_any_instance_of(CollaborationDelegator).to receive(:restricted_action?).and_return(false)
          allow_any_instance_of(User).to receive(:business_agent?).and_return(true)
          subject = described_class.new({ context: 'tickets', context_id: ticket.display_id, group_id: '123456' }, :create_meeting)
          expect(subject.valid?).to be_falsey
          error = subject.errors.where(:workspace_access).first
          expect(error.options[:code]).to eq(:access_denied)
        end

        it 'should not return an error if workspace is non it' do
          allow_any_instance_of(Workspace).to receive(:business_workspace?).and_return(true)
          allow_any_instance_of(CollaborationDelegator).to receive(:restricted_action?).and_return(false)
          allow_any_instance_of(User).to receive(:business_agent?).and_return(true)
          subject = described_class.new({ context: 'tickets', context_id: ticket.display_id, group_id: '123456' }, :create_meeting)
          expect(subject.valid?).to be_truthy
        end
      end

      context 'when context_item is missing' do
        it 'should return error' do
          allow_any_instance_of(CollaborationDelegator).to receive(:restricted_action?).and_return(false)
          allow_any_instance_of(User).to receive(:business_agent?).and_return(true)
          subject = described_class.new({ context: 'tickets', context_id: 1234, group_id: '123456' }, :create_meeting)
          expect(subject.valid?).to be_falsey
          error = subject.errors.where(:workspace_access).first
          expect(error.options[:code]).to eq(:access_denied)
        end
      end
    end
  end
end
