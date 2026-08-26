# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Va::Observer::TicketObserverUtil do

  include TicketHelper
  include Va::Observer::Util

  setup :activate_authlogic

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @ticket = create_ticket
  end

  before(:each) do
    login_admin
  end

  let(:dummy_class) { Class.new { include Va::Observer::TicketObserverUtil } }
  let(:instance) { dummy_class.new }

  describe '#set_current_user' do
    context 'when class is Helpdesk::Ticket and changed_by_observer is true' do
      it 'returns the user from observer_doer_id' do
        Thread.current[:observer_doer_id] = 1
        user_double = double(:user)
        allow(User).to receive(:find).with(1).and_return(user_double)
        allow(instance).to receive(:changed_by_observer).and_return(true)
        allow(instance).to receive(:class).and_return(Helpdesk::Ticket)
        expect(instance.set_current_user).to eq(user_double)
        Thread.current[:observer_doer_id] = nil
      end
    end

    context 'when class is Itil::Ticket with approval_status change' do
      it 'returns approval status check' do
        allow(instance).to receive(:class).and_return(Itil::Ticket)
        instance.instance_variable_set(:@model_changes, { approval_status: %w('pending', 'approved') })
        allow(instance).to receive(:approval_status).and_return('approved')
        allow(Itil::Approval).to receive(:is_rejected_or_approved).and_return(%w('approved', 'rejected'))
        expect(instance.set_current_user).to eq(false)
      end
    end

    it 'returns nil for other cases' do
      allow(instance).to receive(:class).and_return(String)
      expect(instance.set_current_user).to be_nil
    end
  end

  describe '#filter_event' do
    let(:filtered) { {} }
    let(:change_key) { :status }
    let(:change_value) { %w('open', 'closed') }

    context 'when change_key is in TICKET_EVENTS' do
      it 'adds the event to filtered' do
        stub_const('TICKET_EVENTS', [:status])
        allow(instance).to receive(:current_context).and_return(double)
        expect(instance.filter_event(filtered, change_key, change_value)).to include(status: change_value)
      end
    end

    context 'when change_key is in event_flexifields_with_ticket_fields_from_cache' do
      it 'adds the key-value pair to filtered hash' do
        @test_object = Object.new.extend(Va::Observer::TicketObserverUtil)
        workspace = double(
          event_flexifields_with_ticket_fields_from_cache: [double(flexifield_name: 'custom_field')],
          active_ticket_fields_from_cache: [double(prefered_ff_col: 'custom_priority')]
        )
        allow_any_instance_of(Va::Observer::TicketObserverUtil).to receive(:workspace).and_return(workspace)
        result = @test_object.filter_event(filtered, :custom_field, 'Value')
        expect(result).to include(custom_field: 'Value')
      end
    end

    context 'when change_key is in active_ticket_fields_from_cache' do
      it 'adds the key-value pair to filtered hash' do
        filtered = {}
        @test_object = Object.new.extend(Va::Observer::TicketObserverUtil)
        date_field = double(flexifield_name: 'custom_date')
        fake_workspace = double(
          event_flexifields_with_ticket_fields_from_cache: [date_field],
          active_ticket_fields_from_cache: []
        )
        allow(@test_object).to receive(:workspace).and_return(fake_workspace)
        result = @test_object.filter_event(filtered, :custom_date, DateAndTime)
        expect(result).to include(custom_date: DateAndTime)
      end
    end
  end

  describe '#send_events' do
    let(:observer_changes) { { status: %w('open', 'closed') } }

    it 'enqueues the observer worker with correct params' do
      allow(instance).to receive(:ticket_event).and_return(observer_changes)
      allow(instance).to receive(:send).with(anything).and_return(1001)
      allow(User).to receive(:current).and_return(double(id: 42))

      expect(SidekiqWorker).to receive(:enqueue).with(Admin::Observer::TicketWorker, hash_including(:doer_id, :module_id, :current_events))
      instance.send_events(observer_changes)
    end
  end

  describe '#ticket_event' do
    context 'when ticket is deleted' do
      it 'returns delete event' do
        allow(instance).to receive(:is_a?).with(Helpdesk::Ticket).and_return(true)
        allow(instance).to receive(:ticket_type).and_return('incident')
        expect(instance.ticket_event(deleted: [nil, true])).to eq({ ticket_action: :delete, incident: :delete })
      end
    end

    context 'when ticket is marked as spam' do
      it 'returns marked_spam event' do
        allow(instance).to receive(:is_a?).with(Helpdesk::Ticket).and_return(true)
        allow(instance).to receive(:ticket_type).and_return('incident')
        expect(instance.ticket_event(spam: [nil, true])).to eq({ ticket_action: :marked_spam, incident: :marked_spam })
      end
    end
  end
end
