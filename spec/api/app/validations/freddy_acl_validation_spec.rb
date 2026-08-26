# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FreddyAclValidation do
  describe 'validations' do
    let(:params) do
      {
        ids: [1],
        module: 'service_items',
        user_id: 1,
        scope: 'DM'
      }
    end

    before do
      allow(Account).to receive_message_chain(:current, :mee_channel_sa_intent_disabled?).and_return(true)
      allow(Account).to receive_message_chain(:current, :users, :find_by).with(id: 1).and_return(double)
    end

    context 'when required attributes present' do
      it 'passes validation' do
        validation = FreddyAclValidation.new(params)
        expect(validation).to be_valid
      end
    end

    context 'when params has missing attributes' do
      it 'fails validation' do
        validation = FreddyAclValidation.new({ user_id: 1, ids: nil })
        expect(validation).not_to be_valid
      end
    end

    context 'when user is not present' do
      it 'returns user not found error' do
        allow(Account).to receive_message_chain(:current, :users, :find_by).with(id: 9991).and_return(nil)

        validation = FreddyAclValidation.new(params.merge(user_id: 9991))
        expect(validation).not_to be_valid
        expect(validation.errors).to be_of_kind(:user_id, :user_not_found)
      end
    end

    context 'when feature flag is disabled' do
      it 'skips scope validation and still passes' do
        allow(Account).to receive_message_chain(:current, :mee_channel_sa_intent_disabled?).and_return(false)

        validation = FreddyAclValidation.new(params.merge(scope: 'INVALID'))
        expect(validation).to be_valid # scope ignored
      end
    end

    context 'when module is ticket' do
      let(:ticket_params) do
        {
          ids: [1],
          module: 'ticket',
          user_id: 1,
          meta: { context_id: '10', context_type: 'similar_incident_suggester' }
        }
      end

      let(:request_user) { instance_double('User', id: 1) }

      before do
        allow(Account).to receive_message_chain(:current, :mee_channel_sa_intent_disabled?).and_return(true)
        allow(Account).to receive_message_chain(:current, :users, :find_by).with(id: 1).and_return(request_user)
      end

      it 'passes when meta has context_id and context_type and parent ticket exists' do
        ticket_record = instance_double('Helpdesk::Ticket', id: 10, display_id: 10)
        allow(ticket_record).to receive(:requester_id).and_return(request_user.id)
        tickets = double('tickets')
        allow(Account).to receive_message_chain(:current, :tickets, :visible).and_return(tickets)
        allow(tickets).to receive(:find_by).with(display_id: '10').and_return(ticket_record)

        validation = FreddyAclValidation.new(ticket_params)
        expect(validation).to be_valid
      end

      it 'passes when meta is ActionController::Parameters (ticket_meta uses to_unsafe_h)' do
        meta_params = ActionController::Parameters.new(
          context_id: '10',
          context_type: 'similar_incident_suggester'
        ).permit!

        ticket_record = instance_double('Helpdesk::Ticket', id: 10, display_id: 10)
        allow(ticket_record).to receive(:requester_id).and_return(request_user.id)
        tickets = double('tickets')
        allow(Account).to receive_message_chain(:current, :tickets, :visible).and_return(tickets)
        allow(tickets).to receive(:find_by).with(display_id: '10').and_return(ticket_record)

        validation = FreddyAclValidation.new(ticket_params.merge(meta: meta_params))
        expect(validation).to be_valid
      end

      it 'passes when meta is omitted (ticket ACL-only)' do
        validation = FreddyAclValidation.new(ticket_params.except(:meta))
        expect(validation).to be_valid
      end

      it 'fails when meta is present but empty (contract requires context fields)' do
        validation = FreddyAclValidation.new(ticket_params.merge(meta: {}))
        expect(validation).not_to be_valid
        expect(validation.errors).to be_of_kind(:meta, :context_id_missing)
      end

      it 'fails when meta is not a hash-like object' do
        validation = FreddyAclValidation.new(ticket_params.merge(meta: []))
        expect(validation).not_to be_valid
        expect(validation.errors).to be_of_kind(:meta, :invalid_meta_structure)
      end

      it 'fails when only context_type is present' do
        validation = FreddyAclValidation.new(
          ticket_params.merge(meta: { context_type: 'similar_incident_suggester' })
        )
        expect(validation).not_to be_valid
        expect(validation.errors).to be_of_kind(:meta, :context_id_missing)
      end

      it 'fails when only context_id is present' do
        validation = FreddyAclValidation.new(
          ticket_params.merge(meta: { context_id: '10' })
        )
        expect(validation).not_to be_valid
        expect(validation.errors).to be_of_kind(:meta, :context_type_missing)
      end

      it 'fails when context_type is not an allowed copilot feature' do
        validation = FreddyAclValidation.new(
          ticket_params.merge(meta: { context_id: '10', context_type: 'writing_assistant' })
        )
        expect(validation).not_to be_valid
        expect(validation.errors).to be_of_kind(:meta, :invalid_ticket_context_type)
      end

      it 'fails when context_id is not an integer string' do
        validation = FreddyAclValidation.new(
          ticket_params.merge(meta: { context_id: '12.5', context_type: 'similar_incident_suggester' })
        )
        expect(validation).not_to be_valid
        expect(validation.errors).to be_of_kind(:context_id, :invalid_context_id_numericality)
      end

      it 'fails when context_id is not an integer string (non-numeric suffix)' do
        validation = FreddyAclValidation.new(
          ticket_params.merge(meta: { context_id: '12abc', context_type: 'similar_incident_suggester' })
        )
        expect(validation).not_to be_valid
        expect(validation.errors).to be_of_kind(:context_id, :invalid_context_id_numericality)
      end

      it 'skips parent ticket checks when the request user record is missing' do
        missing_user_id = 77_772
        allow(Account).to receive_message_chain(:current, :users, :find_by).with(id: missing_user_id).and_return(nil)
        expect(Freddy::Acl::Ticket).not_to receive(:parent_ticket_from_context)

        validation = FreddyAclValidation.new(ticket_params.merge(user_id: missing_user_id))
        expect(validation).not_to be_valid
        expect(validation.errors).to be_of_kind(:user_id, :user_not_found)
      end

      it 'does not call parent ticket ACL when request_user is blank in parent step' do
        validation = FreddyAclValidation.new(ticket_params)
        allow(validation).to receive(:request_user).and_return(nil)
        expect(Freddy::Acl::Ticket).not_to receive(:parent_ticket_from_context)

        validation.send(:validate_parent_ticket_and_access)
        expect(validation.errors[:context_id]).to be_empty
      end

      it 'fails when user cannot access the context ticket' do
        ticket_record = instance_double('Helpdesk::Ticket', id: 10, display_id: 10)
        allow(ticket_record).to receive(:requester_id).and_return(999)
        allow(ticket_record).to receive(:accessible_in_helpdesk?).with(request_user).and_return(false)
        tickets = double('tickets')
        allow(Account).to receive_message_chain(:current, :tickets, :visible).and_return(tickets)
        allow(tickets).to receive(:find_by).with(display_id: '10').and_return(ticket_record)

        validation = FreddyAclValidation.new(ticket_params)
        expect(validation).not_to be_valid
        expect(validation.errors).to be_of_kind(:context_id, :context_ticket_access_denied)
      end

      it 'fails when parent ticket is not found' do
        tickets = double('tickets')
        allow(Account).to receive_message_chain(:current, :tickets, :visible).and_return(tickets)
        allow(tickets).to receive(:find_by).with(display_id: '10').and_return(nil)

        validation = FreddyAclValidation.new(ticket_params)
        expect(validation).not_to be_valid
        expect(validation.errors).to be_of_kind(:context_id, :parent_ticket_not_found)
      end
    end
  end
end
