# frozen_string_literal: true

require 'spec_helper'
require_relative '../portal_intent_params_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Portal::StaticActions::ShowSpecificTicket, type: :unit do
  include PortalIntentParamsHelper

  let(:intent_instance) { described_class.new(params: show_specific_ticket_params) }

  before do
    allow(I18n).to receive(:t).and_return('Mocked translation')
    allow(Account).to receive(:current).and_return(double('account', tickets: double('tickets_relation')))
    allow(User).to receive(:current).and_return(double('user'))
  end

  describe '#template_name' do
    context 'when ticket is present' do
      it 'returns :tickets_list' do
        mock_ticket = double('ticket')
        allow(intent_instance).to receive(:ticket).and_return(mock_ticket)
        expect(intent_instance.send(:template_name)).to eq(:tickets_list)
      end
    end

    context 'when ticket is not present' do
      it 'returns :simple_message' do
        allow(intent_instance).to receive(:ticket).and_return(nil)
        expect(intent_instance.send(:template_name)).to eq(:simple_message)
      end
    end
  end

  describe '#template_params' do
    context 'when ticket is present' do
      it 'returns ticket template params' do
        mock_ticket = double('ticket')
        allow(intent_instance).to receive(:ticket).and_return(mock_ticket)
        template_params = intent_instance.send(:template_params)
        expect(template_params).to have_key(:tickets)
        expect(template_params[:tickets]).to eq(mock_ticket)
      end
    end

    context 'when ticket is not present' do
      it 'returns ticket not found message' do
        allow(intent_instance).to receive(:ticket).and_return(nil)
        template_params = intent_instance.send(:template_params)
        expect(template_params).to have_key(:message)
      end
    end
  end

  describe '#ticket' do
    let(:mock_account) { double('account') }
    let(:mock_tickets_relation) { double('tickets_relation') }
    let(:mock_user) { double('user') }

    before do
      allow(Account).to receive(:current).and_return(mock_account)
      allow(User).to receive(:current).and_return(mock_user)
      allow(mock_account).to receive(:tickets).and_return(mock_tickets_relation)
    end

    context 'when ticket_display_id is present' do
      it 'finds ticket by display_id' do
        mock_ticket = double('ticket')
        allow(intent_instance).to receive(:ticket_display_id).and_return('123')
        allow(mock_tickets_relation).to receive(:permissible).with(mock_user).and_return(mock_tickets_relation)
        allow(mock_tickets_relation).to receive(:find_by).with(display_id: '123').and_return(mock_ticket)
        allow(intent_instance).to receive(:fetch_archived_entity).and_return(nil)
        expect(intent_instance.send(:ticket)).to eq(mock_ticket)
      end

      it 'fetches archived entity if not found in regular tickets' do
        mock_archived_ticket = double('archived_ticket')
        allow(intent_instance).to receive(:ticket_display_id).and_return('123')
        allow(mock_tickets_relation).to receive(:permissible).with(mock_user).and_return(mock_tickets_relation)
        allow(mock_tickets_relation).to receive(:find_by).with(display_id: '123').and_return(nil)
        allow(intent_instance).to receive(:fetch_archived_entity).with('123', true).and_return(mock_archived_ticket)
        expect(intent_instance.send(:ticket)).to eq(mock_archived_ticket)
      end
    end

    context 'when ticket_display_id is blank' do
      it 'returns nil' do
        allow(intent_instance).to receive(:ticket_display_id).and_return(nil)
        expect(intent_instance.send(:ticket)).to be_nil
      end
    end
  end

  describe '#ticket_display_id' do
    it 'extracts display_id from query_text with INC prefix' do
      allow(intent_instance).to receive(:query_text).and_return('INC-123')
      expect(intent_instance.send(:ticket_display_id)).to eq('123')
    end

    it 'extracts display_id from query_text with SR prefix' do
      allow(intent_instance).to receive(:query_text).and_return('SR-456')
      expect(intent_instance.send(:ticket_display_id)).to eq('456')
    end

    it 'extracts display_id from query_text with CASE prefix' do
      allow(intent_instance).to receive(:query_text).and_return('CASE-789')
      expect(intent_instance.send(:ticket_display_id)).to eq('789')
    end

    it 'returns nil for invalid query_text' do
      allow(intent_instance).to receive(:query_text).and_return('invalid query')
      expect(intent_instance.send(:ticket_display_id)).to be_nil
    end
  end

  describe '#query_text' do
    it 'returns keyword_query from params' do
      modified_params = show_specific_ticket_params
      modified_params[:responses].first[:keyword_query] = 'INC-123'
      instance = described_class.new(params: modified_params)
      expect(instance.send(:query_text)).to eq('INC-123')
    end
  end

  describe '#mime_type' do
    it 'returns card/tickets with ticket is available' do
      mock_ticket = double('ticket')
      allow(intent_instance).to receive(:ticket).and_return(mock_ticket)
      expect(intent_instance.send(:mime_type)).to eq('card/tickets')
    end
    it 'returns text/md when ticket is blank' do
      allow(intent_instance).to receive(:ticket).and_return(nil)
      expect(intent_instance.send(:mime_type)).to eq('text/md')
    end
  end

  describe '#ticket_by_entity' do
    let(:mock_user) { double('user', tickets: double('tickets_relation')) }
    let(:mock_tickets_relation) { double('tickets_relation') }
    let(:mock_filtered_relation) { double('filtered_relation') }
    let(:mock_ticket) { double('ticket') }

    before do
      allow(User).to receive(:current).and_return(mock_user)
      allow(intent_instance).to receive(:ticket_display_id).and_return(nil)
      allow(intent_instance).to receive(:filter_by_entity?).and_return(true)
    end

    context 'when entity filter is applied' do
      it 'returns filtered tickets ordered by id desc with limit 1' do
        allow(intent_instance).to receive(:base_tickets_query).and_return(mock_tickets_relation)
        allow(intent_instance).to receive(:apply_entity_filter).with(mock_tickets_relation).and_return(mock_filtered_relation)
        allow(mock_filtered_relation).to receive(:active).and_return(mock_filtered_relation)
        allow(mock_filtered_relation).to receive(:order).with(id: :desc).and_return(mock_filtered_relation)
        allow(mock_filtered_relation).to receive(:limit).with(1).and_return([mock_ticket])
        expect(intent_instance.send(:ticket_by_entity)).to eq([mock_ticket])
      end

      it 'applies scope method to filtered tickets' do
        allow(intent_instance).to receive(:base_tickets_query).and_return(mock_tickets_relation)
        allow(intent_instance).to receive(:apply_entity_filter).with(mock_tickets_relation).and_return(mock_filtered_relation)
        expect(mock_filtered_relation).to receive(:active).and_return(mock_filtered_relation)
        allow(mock_filtered_relation).to receive(:order).with(id: :desc).and_return(mock_filtered_relation)
        allow(mock_filtered_relation).to receive(:limit).with(1).and_return([])
        intent_instance.send(:ticket_by_entity)
      end
    end

    context 'when checking if entity filter exists' do
      it 'checks if ticket_by_entity exists using exists? method' do
        allow(intent_instance).to receive(:base_tickets_query).and_return(mock_tickets_relation)
        allow(intent_instance).to receive(:apply_entity_filter).with(mock_tickets_relation).and_return(mock_filtered_relation)
        allow(mock_filtered_relation).to receive(:active).and_return(mock_filtered_relation)
        allow(mock_filtered_relation).to receive(:order).with(id: :desc).and_return(mock_filtered_relation)
        allow(mock_filtered_relation).to receive(:limit).with(1).and_return(mock_filtered_relation)
        allow(mock_filtered_relation).to receive(:exists?).and_return(true)
        allow(intent_instance).to receive(:filter_by_entity?).and_return(true)
        intent_instance.send(:ticket)
      end
    end
  end

  describe '#base_tickets_query' do
    let(:mock_user) { double('user') }
    let(:mock_tickets_relation) { double('tickets_relation') }

    before do
      allow(User).to receive(:current).and_return(mock_user)
    end

    it 'returns user tickets with proper scopes and includes' do
      allow(mock_user).to receive(:tickets).and_return(mock_tickets_relation)
      allow(mock_tickets_relation).to receive(:exclude_archived_ws).and_return(mock_tickets_relation)
      allow(mock_tickets_relation).to receive(:visible).and_return(mock_tickets_relation)
      allow(mock_tickets_relation).to receive(:non_onboarding).and_return(mock_tickets_relation)
      allow(mock_tickets_relation).to receive(:includes).with(:responder, :ticket_status).and_return(mock_tickets_relation)
      expect(intent_instance.send(:base_tickets_query)).to eq(mock_tickets_relation)
    end

    it 'chains exclude_archived_ws, visible, non_onboarding scopes' do
      allow(mock_user).to receive(:tickets).and_return(mock_tickets_relation)
      expect(mock_tickets_relation).to receive(:exclude_archived_ws).and_return(mock_tickets_relation)
      expect(mock_tickets_relation).to receive(:visible).and_return(mock_tickets_relation)
      expect(mock_tickets_relation).to receive(:non_onboarding).and_return(mock_tickets_relation)
      allow(mock_tickets_relation).to receive(:includes).with(:responder, :ticket_status).and_return(mock_tickets_relation)
      intent_instance.send(:base_tickets_query)
    end

    it 'includes responder and ticket_status associations' do
      allow(mock_user).to receive(:tickets).and_return(mock_tickets_relation)
      allow(mock_tickets_relation).to receive(:exclude_archived_ws).and_return(mock_tickets_relation)
      allow(mock_tickets_relation).to receive(:visible).and_return(mock_tickets_relation)
      allow(mock_tickets_relation).to receive(:non_onboarding).and_return(mock_tickets_relation)
      expect(mock_tickets_relation).to receive(:includes).with(:responder, :ticket_status).and_return(mock_tickets_relation)
      intent_instance.send(:base_tickets_query)
    end
  end

  describe '#scope' do
    it 'returns :active' do
      expect(intent_instance.send(:scope)).to eq(:active)
    end
  end

  describe '#ticket with entity filter' do
    let(:mock_user) { double('user') }
    let(:mock_tickets_relation) { double('tickets_relation') }
    let(:mock_filtered_relation) { double('filtered_relation') }

    before do
      allow(User).to receive(:current).and_return(mock_user)
      allow(intent_instance).to receive(:ticket_display_id).and_return(nil)
    end

    context 'when filter_by_entity? is true and ticket_by_entity exists' do
      it 'returns ticket_by_entity' do
        allow(intent_instance).to receive(:filter_by_entity?).and_return(true)
        allow(intent_instance).to receive(:ticket_by_entity).and_return(mock_filtered_relation)
        allow(mock_filtered_relation).to receive(:exists?).and_return(true)
        expect(intent_instance.send(:ticket)).to eq(mock_filtered_relation)
      end
    end

    context 'when filter_by_entity? is true but ticket_by_entity does not exist' do
      it 'returns nil' do
        allow(intent_instance).to receive(:filter_by_entity?).and_return(true)
        allow(intent_instance).to receive(:ticket_by_entity).and_return(mock_filtered_relation)
        allow(mock_filtered_relation).to receive(:exists?).and_return(false)
        expect(intent_instance.send(:ticket)).to be_nil
      end
    end

    context 'when filter_by_entity? is false' do
      it 'returns nil' do
        allow(intent_instance).to receive(:filter_by_entity?).and_return(false)
        expect(intent_instance.send(:ticket)).to be_nil
      end
    end
  end
end
