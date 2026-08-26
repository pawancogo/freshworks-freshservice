# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::Notifications::Dm::ApprovalNotification, type: :unit do
  include TicketHelper
  include Itil::ApprovalHelper
  include Itil::ChangeHelper

  let(:requester) { add_new_user(@account, { active: true }) }
  let(:ticket) { create_ticket(ticket_type: 'Service Request', requester_id: requester.id, responder_id: @agent.id) }
  let(:approval) { create_service_request_approval(approvable: ticket, member_id: @agent.id) }
  let(:params) { { object_id: approval.id, options: { approver_id: @agent.id } } }
  let(:notifier) { described_class.new(params: params) }

  before do
    @account.make_current
    @agent.make_current
    allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(false)
    allow_any_instance_of(ServiceBot::Gchat::UserInfo).to receive(:call).and_return({ user_handle: '<users/123>' })
    allow_any_instance_of(Itil::Approval).to receive(:public_url).and_return('https://example.com/approval')
    allow_any_instance_of(Itil::Approval).to receive(:generate_jwt_token).and_return('jwt-token')
    allow_any_instance_of(ServiceBot::Actions::ButtonsHelper).to receive(:construct_buttons_list).and_return([])
  end

  describe '#call' do
    it 'posts an approval notification via PostMessage' do
      expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))
      notifier.call
    end

    context 'when approval lookup returns nil from BOTH backends' do
      # Both lookups must be stubbed nil now that #approval falls back to the
      # other source when the primary returns nil (race-tolerant lookup, see
      # the comment on +ApprovalNotification#approval+).
      let(:nil_handler) do
        instance_double(ServiceBot::Approval::ServiceHandler, itildesk_approval: nil, approval: nil)
      end

      before do
        allow(ServiceBot::Approval::ServiceHandler).to receive(:new).and_return(nil_handler)
      end

      it 'returns early without raising and without posting a message' do
        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)
        expect { notifier.call }.not_to raise_error
      end

      it 'logs a warning so the missing approval can be traced' do
        expect(Rails.logger).to receive(:warn).with(/approval_lookup_failed/)
        notifier.call
      end
    end

    # Regression for the +/api.log+ race captured on 2026-04-22 (object_id=62994):
    # +ApprovalsConsumer+ enqueues +ServiceBotNotificationsWorker+ from the same
    # +approval_create+ event pass that upserts the local +itil_approvals+ row.
    # On +approvals_writes_to_service? == false+ accounts the worker can run
    # before the upsert lands; +approval_from_db+ returns nil and -- prior to
    # this fix -- the DM notification was silently skipped with
    # +approval_lookup_failed+, even though the central microservice already
    # had the row.
    context 'when local DB lookup misses but the microservice has the row (sync race)' do
      let(:db_misses_handler) do
        instance_double(ServiceBot::Approval::ServiceHandler, itildesk_approval: nil, approval: approval)
      end

      before do
        allow(ServiceBot::Approval::ServiceHandler).to receive(:new).and_return(db_misses_handler)
      end

      it 'falls back to the microservice and posts the DM notification' do
        expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))
        expect { notifier.call }.not_to raise_error
      end

      it 'never logs approval_lookup_failed' do
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))
        expect(Rails.logger).not_to receive(:warn).with(/approval_lookup_failed/)
        notifier.call
      end
    end

    # Symmetric of the +DB-misses+ race: an account whose approvals_writes_to_service? is
    # +true+ may briefly miss the row in the central microservice (network blip / read
    # replica lag) while the local DB upsert already landed. The fallback half of
    # +ApprovalNotification#approval+ -- the +primary || (writes_to_service? ? db : svc)+
    # ternary on line 59 -- is what keeps the DM notification flowing instead of
    # silently logging +approval_lookup_failed+ and dropping the user-visible signal.
    context 'when microservice lookup misses but the local DB has the row (writes_to_service? = true)' do
      let(:svc_misses_handler) do
        instance_double(ServiceBot::Approval::ServiceHandler, approval: nil, itildesk_approval: approval)
      end

      before do
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
        allow(ServiceBot::Approval::ServiceHandler).to receive(:new).and_return(svc_misses_handler)
      end

      it 'falls back to the local DB and posts the DM notification' do
        expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))
        expect { notifier.call }.not_to raise_error
      end

      it 'does not log approval_lookup_failed (the fallback succeeded)' do
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))
        expect(Rails.logger).not_to receive(:warn).with(/approval_lookup_failed/)
        notifier.call
      end
    end
  end

  describe '#send_approval_notification (private)' do
    it 'builds payload from MessagePayloadFactory and delegates to PostMessage' do
      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, dm_payload: { body: {} })
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        hash_including(template: :gchat_sr_approval)
      ).and_return(factory)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { body: {} }).and_return(double(call: true))
      notifier.call
    end
  end

  describe '#notify_to (private)' do
    it 'finds the approver user by id from params' do
      result = notifier.send(:notify_to)
      expect(result).to eq(@agent)
    end
  end

  describe '#channel_context (private)' do
    it 'returns user_email and channel_type GCHAT' do
      ctx = notifier.send(:channel_context)
      expect(ctx[:user_email]).to eq(@agent.email)
      expect(ctx[:channel_type]).to eq('GCHAT')
    end
  end

  describe '#approval (private)' do
    context 'when approvals_writes_to_service? is false' do
      it 'fetches approval from DB via itildesk_approval' do
        service_handler = instance_double(ServiceBot::Approval::ServiceHandler)
        expect(ServiceBot::Approval::ServiceHandler).to receive(:new).with(approval_id: approval.id).and_return(service_handler)
        expect(service_handler).to receive(:itildesk_approval).with(scopes: []).and_return(approval)

        result = described_class.new(params: params).send(:approval)
        expect(result).to eq(approval)
      end
    end

    context 'when approvals_writes_to_service? is true' do
      before { allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true) }

      it 'fetches approval from service via approval method' do
        service_handler = instance_double(ServiceBot::Approval::ServiceHandler)
        expect(ServiceBot::Approval::ServiceHandler).to receive(:new).with(approval_id: approval.id).and_return(service_handler)
        expect(service_handler).to receive(:approval).with(
          scopes: [{ name: 'by_product_id_or_id', arguments: { id: approval.id } }]
        ).and_return(approval)

        result = described_class.new(params: params).send(:approval)
        expect(result).to eq(approval)
      end
    end
  end

  describe '#approvable (private)' do
    it 'returns the approvable from the approval' do
      expect(notifier.send(:approvable)).to eq(ticket)
    end
  end

  describe '#buttons_list (private)' do
    context 'when approvable is a Helpdesk::Ticket and current user is agent' do
      it 'returns AGENT_SR_APPROVAL_BUTTONS' do
        expect(notifier.send(:buttons_list)).to eq(
          %w(approve reject conversation_reply approval_approval_status)
        )
      end
    end

    context 'when approvable is an Itil::Change and current user is agent' do
      let(:change) { create_change }
      let(:change_approval) { create_approval(approvable: change, member_id: @agent.id) }
      let(:params) { { object_id: change_approval.id, options: { approver_id: @agent.id } } }

      it 'returns AGENT_CHANGE_APPROVAL_BUTTONS' do
        expect(notifier.send(:buttons_list)).to eq(
          %w(approve reject conversation_change_reply approval_approval_status)
        )
      end
    end

    context 'when current user is a requester (not agent)' do
      before { requester.make_current }

      it 'returns REQUESTER_SR_AND_CHANGE_APPROVAL_BUTTONS' do
        expect(notifier.send(:buttons_list)).to eq(
          %w(approve reject approval_approval_status)
        )
      end
    end
  end

  describe '#notify_params (private)' do
    it 'returns hash with approval, meta, show_view_all_button, show_custom_fields_section' do
      result = notifier.send(:notify_params)
      expect(result).to have_key(:approval)
      expect(result).to have_key(:meta)
      expect(result[:meta]).to have_key(:buttons)
      expect(result[:meta]).to have_key(:user_handles)
      expect(result[:meta]).to have_key(:planned_dates)
      expect(result[:meta]).to have_key(:approval_public_url)
      expect(result).to have_key(:show_view_all_button)
      expect(result).to have_key(:show_custom_fields_section)
    end
  end

  describe 'ApprovalNotificationResponseHelper methods' do
    describe '#template (private)' do
      it 'returns :gchat_sr_approval for service request' do
        expect(notifier.send(:template)).to eq(:gchat_sr_approval)
      end

      context 'when approvable is a Change' do
        let(:change) { create_change }
        let(:change_approval) { create_approval(approvable: change, member_id: @agent.id) }
        let(:params) { { object_id: change_approval.id, options: { approver_id: @agent.id } } }

        it 'returns :gchat_change_approval' do
          expect(notifier.send(:template)).to eq(:gchat_change_approval)
        end
      end
    end

    describe '#approval_public_url (private)' do
      it 'returns the approval public URL' do
        url = notifier.send(:approval_public_url)
        expect(url).to eq('https://example.com/approval')
      end
    end

    describe '#ticket_planned_dates (private)' do
      it 'returns nil for service request approvable' do
        expect(notifier.send(:ticket_planned_dates)).to be_nil
      end
    end

    describe '#show_view_all_button? (private)' do
      it 'returns false when custom_fields are few and no attachments' do
        allow(notifier).to receive(:custom_fields).and_return([])
        allow(notifier).to receive(:attachments).and_return([])
        expect(notifier.send(:show_view_all_button?)).to be false
      end

      it 'returns true when custom_fields exceed MAX_OTHER_DETAILS' do
        allow(notifier).to receive(:custom_fields).and_return(Array.new(ServiceBot::MAX_OTHER_DETAILS + 1, {}))
        allow(notifier).to receive(:attachments).and_return([])
        expect(notifier.send(:show_view_all_button?)).to be true
      end

      it 'returns true when attachments are present' do
        allow(notifier).to receive(:custom_fields).and_return([])
        allow(notifier).to receive(:attachments).and_return([{ name: 'file.pdf' }])
        expect(notifier.send(:show_view_all_button?)).to be true
      end
    end

    describe '#show_custom_fields_section? (private)' do
      it 'returns false when custom_fields and attachments are both empty' do
        allow(notifier).to receive(:custom_fields).and_return([])
        allow(notifier).to receive(:attachments).and_return([])
        expect(notifier.send(:show_custom_fields_section?)).to be false
      end

      it 'returns true when custom_fields are present' do
        allow(notifier).to receive(:custom_fields).and_return([{ key: 'val' }])
        allow(notifier).to receive(:attachments).and_return([])
        expect(notifier.send(:show_custom_fields_section?)).to be true
      end

      it 'returns true when attachments are present' do
        allow(notifier).to receive(:custom_fields).and_return([])
        allow(notifier).to receive(:attachments).and_return([{ name: 'file.pdf' }])
        expect(notifier.send(:show_custom_fields_section?)).to be true
      end
    end
  end
end
