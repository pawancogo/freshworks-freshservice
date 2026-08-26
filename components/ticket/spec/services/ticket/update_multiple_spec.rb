# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ticket::UpdateMultiple, type: :service do
  include TicketHelper

  let(:ticket) { create_ticket }
  let(:unprivileged_ids) { [] }

  def build_service(params, items = [], options = {})
    described_class.new(params, items, { unprivileged_ids: unprivileged_ids }.merge(options))
  end

  describe '#initialize' do
    it 'strips ids, tags, and reply from ticket_params' do
      params = { ids: [1, 2], tags: ['urgent'], reply: { body: 'hi' }, priority: 2 }
      service = build_service(params)
      expect(service.ticket_params).to eq({ priority: 2 })
    end

    it 'initializes failed_tickets with the update_multiple format' do
      service = build_service({ ids: [] })
      expect(service.failed_tickets).to include(
        :mandatory_field_missing, :violated_closure_rules, :violated_business_rules,
        :violated_agent_groups_items, :violated_department_client, :violated_custom_field_client
      )
    end

    it 'stores unprivileged_ids in access_denied bucket' do
      service = build_service({ ids: [] }, [], unprivileged_ids: [99])
      expect(service.failed_tickets[:access_denied][:ids]).to eq([99])
    end
  end

  describe '#call' do
    context 'when ticket_params is empty' do
      it 'does not process any tickets and returns success' do
        service = build_service({ ids: [ticket.display_id] }, [ticket])
        expect(service).not_to receive(:process_ticket_update)
        result = service.call
        expect(result[:success]).to be_truthy
      end
    end

    context 'when all tickets pass validation' do
      before do
        allow_any_instance_of(described_class).to receive(:validate_business_rules)
        allow_any_instance_of(described_class).to receive(:mandatory_fields_validation).and_return(true)
        allow_any_instance_of(described_class).to receive(:closure_rules_validation)
        allow_any_instance_of(described_class).to receive(:validate_with_delegator).and_return(true)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'enqueues a worker with valid ticket ids' do
        params = { ids: [ticket.display_id], priority: 2 }
        service = build_service(params, [ticket])
        expect(SidekiqWorker).to receive(:enqueue).with(
          Ticket::BulkTicketActions,
          hash_including(ticket_ids: [ticket.display_id])
        )
        service.call
      end

      it 'returns success: true with status 200' do
        params = { ids: [ticket.display_id], priority: 2 }
        service = build_service(params, [ticket])
        result = service.call
        expect(result).to eq({ success: true, status: 200 })
      end
    end

    context 'when some tickets fail mandatory field validation' do
      before do
        allow_any_instance_of(described_class).to receive(:validate_business_rules)
        allow_any_instance_of(described_class).to receive(:mandatory_fields_validation).and_return(false)
        allow_any_instance_of(described_class).to receive(:closure_rules_validation)
        allow_any_instance_of(described_class).to receive(:validate_with_delegator)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'puts ticket in mandatory_field_missing bucket' do
        params = { ids: [ticket.display_id], priority: 2 }
        service = build_service(params, [ticket])
        service.call
        expect(service.failed_tickets[:mandatory_field_missing][:ids]).to include(ticket.display_id)
      end

      it 'returns partial success with status 207' do
        params = { ids: [ticket.display_id], priority: 2 }
        service = build_service(params, [ticket])
        result = service.call
        expect(result[:status]).to eq(207)
        expect(result[:success]).to eq('partial')
      end
    end

    context 'when all tickets fail' do
      before do
        allow_any_instance_of(described_class).to receive(:validate_business_rules)
        allow_any_instance_of(described_class).to receive(:mandatory_fields_validation).and_return(false)
        allow_any_instance_of(described_class).to receive(:closure_rules_validation)
        allow_any_instance_of(described_class).to receive(:validate_with_delegator)
      end

      it 'does not enqueue any worker' do
        params = { ids: [ticket.display_id], priority: 2 }
        service = build_service(params, [ticket])
        expect(SidekiqWorker).not_to receive(:enqueue)
        service.call
      end
    end
  end

  describe '#record_ticket_validation_failure' do
    let(:service) { build_service({ ids: [ticket.display_id], priority: 2 }, [ticket]) }

    it 'adds to mandatory_field_missing when flag is false' do
      service.send(:record_ticket_validation_failure, ticket, false, false, false)
      expect(service.failed_tickets[:mandatory_field_missing][:ids]).to include(ticket.display_id)
    end

    it 'adds to violated_business_rules when business_rules_err_flag is true' do
      service.send(:record_ticket_validation_failure, ticket, true, true, false)
      expect(service.failed_tickets[:violated_business_rules][:ids]).to include(ticket.display_id)
    end

    it 'adds to violated_closure_rules when closure_rules_flag is true' do
      service.send(:record_ticket_validation_failure, ticket, true, false, true)
      expect(service.failed_tickets[:violated_closure_rules][:ids]).to include(ticket.display_id)
    end

    it 'calls record_agent_group_failures when group_id or responder_id is in params' do
      service_with_responder = build_service({ ids: [ticket.display_id], responder_id: 5 }, [ticket])
      expect(service_with_responder).to receive(:record_agent_group_failures).with(ticket)
      service_with_responder.send(:record_ticket_validation_failure, ticket, true, false, false)
    end

    it 'does nothing when all flags pass and no group/responder change' do
      service.send(:record_ticket_validation_failure, ticket, true, false, false)
      all_ids = service.failed_tickets.flat_map { |_k, v| v[:ids].to_a }
      expect(all_ids).to be_empty
    end
  end

  describe '#record_agent_group_failures' do
    let(:service) { build_service({ ids: [ticket.display_id], responder_id: 5 }, [ticket]) }

    before do
      allow(service).to receive(:invalid_responder?).and_return(false)
      allow(service).to receive(:valid_agent_group_combination?).and_return(true)
      allow(service).to receive(:workspace_privileges_violated?).and_return(false)
    end

    it 'adds to violated_business_agent_ws when responder is invalid' do
      allow(service).to receive(:invalid_responder?).with(ticket, 5).and_return(true)
      service.send(:record_agent_group_failures, ticket)
      expect(service.failed_tickets[:violated_business_agent_ws][:ids]).to include(ticket.display_id)
    end

    it 'adds to violated_agent_groups_items when agent-group combo is invalid (ITSM)' do
      allow(Account.current).to receive(:multi_workspace_mode?).and_return(false)
      allow(ticket).to receive(:responder_id).and_return(5)
      allow(ticket).to receive(:group_id).and_return(10)
      allow(service).to receive(:valid_agent_group_combination?).with(ticket).and_return(false)
      service.send(:record_agent_group_failures, ticket)
      expect(service.failed_tickets[:violated_agent_groups_items][:ids]).to include(ticket.display_id)
    end

    it 'adds to workspace_configurations_violated when agent-group combo is invalid (MSP)' do
      allow(Account.current).to receive(:multi_workspace_mode?).and_return(true)
      allow(ticket).to receive(:responder_id).and_return(5)
      allow(ticket).to receive(:group_id).and_return(10)
      allow(service).to receive(:valid_agent_group_combination?).with(ticket).and_return(false)
      service.send(:record_agent_group_failures, ticket)
      expect(service.failed_tickets[:workspace_configurations_violated][:ids]).to include(ticket.display_id)
    end

    it 'adds to workspace_configurations_violated when workspace privileges are violated' do
      allow(Account.current).to receive(:multi_workspace_mode?).and_return(true)
      allow(ticket).to receive(:responder_id).and_return(nil)
      allow(ticket).to receive(:group_id).and_return(nil)
      allow(service).to receive(:workspace_privileges_violated?).with(ticket, 5).and_return(true)
      service.send(:record_agent_group_failures, ticket)
      expect(service.failed_tickets[:workspace_configurations_violated][:ids]).to include(ticket.display_id)
    end
  end

  describe '#validate_with_delegator' do
    let(:service) { build_service({ ids: [ticket.display_id], priority: 2 }, [ticket]) }
    let(:delegator) { instance_double(Ticket::BulkTicketUpdateDelegator) }

    before do
      allow(Ticket::BulkTicketUpdateDelegator).to receive(:new).and_return(delegator)
      allow(delegator).to receive(:valid?).and_return(true)
    end

    it 'returns true when delegator is valid' do
      workspace = double('Workspace')
      allow(workspace).to receive(:active_ticket_fields_from_cache).and_return([])
      allow(Account.current).to receive(:workspaces_from_cache_by_display_ids)
        .and_return({ ticket.workspace_id => workspace })
      expect(service.send(:validate_with_delegator, ticket)).to be_truthy
    end

    context 'when delegator has department errors' do
      before do
        errors = instance_double(ActiveModel::Errors)
        error = double('Error', attribute: :department_id)
        allow(delegator).to receive(:valid?).and_return(false)
        allow(delegator).to receive(:errors).and_return(errors)
        allow(errors).to receive(:each).and_yield(error)
        allow(errors).to receive(:full_messages).and_return(['Department is invalid'])

        workspace = double('Workspace')
        allow(workspace).to receive(:active_ticket_fields_from_cache).and_return([])
        allow(Account.current).to receive(:workspaces_from_cache_by_display_ids)
          .and_return({ ticket.workspace_id => workspace })
      end

      it 'adds ticket to violated_department_client bucket' do
        service.send(:validate_with_delegator, ticket)
        expect(service.failed_tickets[:violated_department_client][:ids]).to include(ticket.display_id)
      end
    end

    context 'when delegator has custom field errors' do
      let(:field) { double('TicketField', id: 99, name: 'cf_location_1', field_type: 'custom_text') }

      before do
        errors = instance_double(ActiveModel::Errors)
        error = double('Error', attribute: 'cf_location_1'.to_sym)
        allow(delegator).to receive(:valid?).and_return(false)
        allow(delegator).to receive(:errors).and_return(errors)
        allow(errors).to receive(:each).and_yield(error)
        allow(errors).to receive(:full_messages).and_return(['cf_location_1 is invalid'])

        workspace = double('Workspace')
        allow(workspace).to receive(:active_ticket_fields_from_cache).and_return([field])
        allow(Account.current).to receive(:workspaces_from_cache_by_display_ids)
          .and_return({ ticket.workspace_id => workspace })
      end

      it 'adds ticket to violated_custom_field_client bucket' do
        service.send(:validate_with_delegator, ticket)
        expect(service.failed_tickets[:violated_custom_field_client][:ids]).to include(ticket.display_id)
      end

      it 'records the field id in the description' do
        service.send(:validate_with_delegator, ticket)
        expect(service.failed_tickets[:violated_custom_field_client][:description][99]).to include(ticket.display_id)
      end
    end
  end
end
