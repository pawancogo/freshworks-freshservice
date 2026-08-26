# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ticket::OncallWorkflowResponderDelegator do
  include TicketHelper
  include GroupsTestHelper

  let(:responder_groups) do
    groups = @account.groups.limit(6)
    groups.each { |group| group.update(ocs_schedule_id: Random.rand(1000)) }
    groups
  end

  let(:ticket) do
    create_ticket(
      status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Open'),
      priority:  TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low])
  end

  let(:params) { {group_ids: responder_groups.ids} }

  let(:subject) { described_class.new(params, ticket) }

  describe '#validate_ticket_state' do
    context 'when ticket is closed' do
      it 'adds error to ticket_id' do
        ticket.update(status: Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Closed') )
        expect(subject.valid?).to be_falsey
        expect(subject.errors[:ticket_id]).to be_eql([{message: I18n.t('ticket.oncall.responder_validation_errors.invalid_ticket_state.closed'), code: :invalid_ticket_state, group_ids: responder_groups.ids}])
      end
    end

    context 'when ticket is resolved' do
      it 'adds error to ticket_id' do
        ticket.update(status: Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved') )
        expect(subject.valid?).to be_falsey
        expect(subject.errors[:ticket_id]).to be_eql([{message: I18n.t('ticket.oncall.responder_validation_errors.invalid_ticket_state.resolved'), code: :invalid_ticket_state, group_ids: responder_groups.ids}])
      end
    end

    context 'when ticket is deleted' do
      it 'adds error to ticket_id' do
        ticket.update(deleted: true)
        expect(subject.valid?).to be_falsey
        expect(subject.errors[:ticket_id]).to be_eql([{message: I18n.t('ticket.oncall.responder_validation_errors.invalid_ticket_state.deleted'), code: :invalid_ticket_state, group_ids: responder_groups.ids}])
      end
    end

    context 'when ticket is marked as spam' do
      it 'adds error to ticket_id' do
        ticket.update(spam: true)
        expect(subject.valid?).to be_falsey
        expect(subject.errors[:ticket_id]).to be_eql([{message: I18n.t('ticket.oncall.responder_validation_errors.invalid_ticket_state.spam'), code: :invalid_ticket_state, group_ids: responder_groups.ids}])
      end
    end

    context 'when ticket is not oncall_ticket_type' do
      it 'add error to ticket_id' do
        ticket.update!(ticket_type: TicketConstants::SERVICE_REQUEST)
        expect(subject.valid?).to be_falsey
        expect(subject.errors[:ticket_id]).to be_eql([{message: I18n.t('ticket.oncall.responder_validation_errors.invalid_ticket_state.invalid_ticket_type'), code: :invalid_ticket_state, group_ids: responder_groups.ids}])
      end
    end
  end

  describe '#validate_responders_limit' do
    context 'when there are errors' do
      it 'does not check responder limit' do
        subject = described_class.new(params, ticket)
        subject.errors[:ticket_id] << {message: 'Some error', code: :some_error }
        subject.valid?
        expect(subject.errors[:responder_limit]).not_to be_empty
      end
    end

    context 'when responder limit is exceeded' do
      it 'adds error to responder_limit' do
        responder_groups.each { |group| ticket.ticket_responders.create(object_id: group.id) }
        expect(subject.valid?).to be_falsey
        expected_error = [{message: I18n.t('ticket.oncall.responder_validation_errors.responder_limit_exceeded', max_limit: Ticket::ApiTicketConstants::MAX_RESPONDER_GROUPS_LENGTH), code: :responder_limit_exceeded, group_ids: responder_groups.ids }]
        expect(subject.errors[:responder_limit]).to be_eql(expected_error)
      end
    end
  end

  describe '#validate_group_id' do
    context 'when there are exigent errors' do
      it 'does not validate group_id' do
        allow(subject).to receive(:exigent_errors_present?).and_return(true)
        expect(subject).not_to receive(:group_cache)
        subject.valid?
      end
    end

    context 'when there are no exigent errors' do
      before { allow(subject).to receive(:exigent_errors_present?).and_return(false) }

      it 'add errors for schedule-less groups' do
        scheduleless_group = @account.groups.last
        params = {group_ids: [scheduleless_group.id]}
        expect(scheduleless_group.schedule?).to be_falsey
        subject = described_class.new(params, ticket)
        expect(subject.valid?).to be_falsey
        expected_error = [{message: I18n.t('ticket.oncall.responder_validation_errors.scheduleless_groups'), code: :scheduleless_groups, group_ids: [scheduleless_group.id]}]
        expect(subject.errors[:group_ids]).to be_eql(expected_error)
      end
    end
  end

  describe '#validate_duplicate_entry' do
    context 'when there are exigent errors' do
      before { allow(subject).to receive(:exigent_errors_present?).and_return(true) }

      it 'does not validate duplicate entry' do
        allow(subject).to receive(:exigent_errors_present?).and_return(true)
        subject.valid?
        expect(subject.errors[:group_ids].include?({message: I18n.t('ticket.oncall.responder_validation_errors.responder_already_assigned'), code: :responder_already_assigned, group_ids: responder_groups.ids})).to be_falsey
      end
    end

    context 'when there are no exigent errors' do
      it 'validate and errors if the responders are already assigned' do
        allow(subject).to receive(:exigent_errors_present?).and_return(false)
        assigned_responder = create_group(@account)
        ticket.ticket_responders.create(object_id: assigned_responder.id)
        params =  {group_ids: [assigned_responder.id]}
        subject = described_class.new(params, ticket)
        expect(subject.valid?).to be_falsey
        expected_error = {message: I18n.t('ticket.oncall.responder_validation_errors.responder_already_assigned'), code: :responder_already_assigned, group_ids: [assigned_responder.id]}
        expect(subject.errors[:group_ids].include?(expected_error)).to be_truthy
      end
    end
  end

  describe '#validate_ticket_assigned_group' do
    context 'when there are exigent errors' do
      it 'does not validate assigned group case' do
        allow(subject).to receive(:exigent_errors_present?).and_return(true)
        subject.valid?
        expect(subject.errors[:group_ids].include?({message: I18n.t('ticket.oncall.responder_validation_errors.assigned_group'), code: :assigned_group, group_ids: [responder_groups.ids]})).to be_falsey
      end
    end

    context 'when there are no exigent errors' do
      it 'validate and add errors if any group is a assigned group' do
        allow(subject).to receive(:exigent_errors_present?).and_return(false)
        assigned_group = create_group(@account)
        ticket.update(group: assigned_group)
        params =  {group_ids: [assigned_group.id]}
        subject = described_class.new(params, ticket)
        expect(subject.valid?).to be_falsey
        expect(subject.errors[:group_ids].include?({message: I18n.t('ticket.oncall.responder_validation_errors.assigned_group'), code: :assigned_group, group_ids: [assigned_group.id]})).to be_truthy
      end
    end
  end
end
