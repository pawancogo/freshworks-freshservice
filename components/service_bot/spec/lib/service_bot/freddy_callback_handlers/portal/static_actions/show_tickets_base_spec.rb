# frozen_string_literal: true

require 'spec_helper'
require_relative '../portal_intent_params_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Portal::StaticActions::ShowTicketsBase, type: :unit do
  include PortalIntentParamsHelper
  include TicketHelper

  before_all do
    Account.current.main_portal_from_cache.make_current
    @agent.make_current
  end

  describe '#template_name' do
    it 'returns :tickets_list when tickets present' do
      intent_instance = described_class.new(params: show_my_tickets_params)
      allow(intent_instance).to receive(:tickets).and_return([double('ticket')])
      expect(intent_instance.send(:template_name)).to eq(:tickets_list)
    end

    it 'returns :simple_message when no tickets' do
      intent_instance = described_class.new(params: show_my_tickets_params)
      allow(intent_instance).to receive(:tickets).and_return([])
      expect(intent_instance.send(:template_name)).to eq(:simple_message)
    end
  end

  describe '#template_params' do
    context 'when tickets are present' do
      it 'returns hash with required keys without raise_a_ticket flag' do
        intent_instance = described_class.new(params: show_my_tickets_params)
        allow(intent_instance).to receive(:tickets).and_return([double('ticket')])
        allow(intent_instance).to receive(:scope).and_return(:unresolved)
        allow(intent_instance).to receive(:status).and_return(:open)
        allow(intent_instance).to receive(:message).and_return('Test message')

        template_params = intent_instance.send(:template_params)

        expect(template_params).to have_key(:message)
        expect(template_params).to have_key(:tickets)
        expect(template_params).not_to have_key(:raise_a_ticket)
      end
    end

    context 'when no tickets are present' do
      it 'returns hash with raise_a_ticket flag set to true' do
        intent_instance = described_class.new(params: show_my_tickets_params)
        allow(intent_instance).to receive(:tickets).and_return([])
        allow(intent_instance).to receive(:scope).and_return(:unresolved)
        allow(intent_instance).to receive(:status).and_return(:open)
        allow(intent_instance).to receive(:message).and_return('No tickets message')

        template_params = intent_instance.send(:template_params)

        expect(template_params).to have_key(:message)
        expect(template_params).to have_key(:tickets)
        expect(template_params).to have_key(:raise_a_ticket)
        expect(template_params[:raise_a_ticket]).to be true
      end
    end
  end

  describe '#message' do
    context 'when no tickets are present' do
      it 'returns no tickets message' do
        intent_instance = described_class.new(params: show_my_tickets_params)
        allow(intent_instance).to receive(:tickets).and_return([])
        allow(I18n).to receive(:t).with('integrations.portal_template.no_ticket_to_list').and_return('No tickets found')

        result = intent_instance.send(:message)

        expect(I18n).to have_received(:t).with('integrations.portal_template.no_ticket_to_list')
        expect(result).to eq('No tickets found')
      end
    end

    context 'when tickets are present, filtering by entity, and fallback occurred' do
      it 'returns fallback all tickets message' do
        intent_instance = described_class.new(params: show_my_tickets_params)
        allow(intent_instance).to receive(:tickets).and_return([double('ticket')]) # Non-empty after fallback
        allow(intent_instance).to receive(:filter_by_entity?).and_return(true)
        allow(intent_instance).to receive(:tickets_fallback_occurred?).and_return(true)
        allow(intent_instance).to receive(:status).and_return('open')

        allow(I18n).to receive(:t).with('integrations.portal_template.tickets_show_fallback_all', status: 'open').and_return('Fallback tickets message')
        result = intent_instance.send(:message)

        expect(I18n).to have_received(:t).with('integrations.portal_template.tickets_show_fallback_all', status: 'open')
        expect(result).to eq('Fallback tickets message')
      end
    end

    context 'when tickets are present and filtering by entity' do
      it 'returns filtered message with entities' do
        intent_instance = described_class.new(params: show_my_tickets_params)
        allow(intent_instance).to receive(:tickets).and_return([double('ticket')])
        allow(intent_instance).to receive(:filter_by_entity?).and_return(true)
        allow(intent_instance).to receive(:status).and_return('open')
        allow(intent_instance).to receive(:entities).and_return(%w[email vpn])
        allow(I18n).to receive(:t).with('integrations.portal_template.tickets_show_filtered_by_entity', status: 'open', entities: 'email, vpn').and_return('Filtered tickets message')

        result = intent_instance.send(:message)

        expect(I18n).to have_received(:t).with('integrations.portal_template.tickets_show_filtered_by_entity', status: 'open', entities: 'email, vpn')
        expect(result).to eq('Filtered tickets message')
      end
    end

    context 'when tickets are present and not filtering by entity' do
      it 'returns generic message' do
        intent_instance = described_class.new(params: show_my_tickets_params)
        allow(intent_instance).to receive(:tickets).and_return([double('ticket')])
        allow(intent_instance).to receive(:filter_by_entity?).and_return(false)
        allow(intent_instance).to receive(:status).and_return('open')
        allow(I18n).to receive(:t).with('integrations.portal_template.tickets_show_generic', status: 'open').and_return('Generic tickets message')

        result = intent_instance.send(:message)

        expect(I18n).to have_received(:t).with('integrations.portal_template.tickets_show_generic', status: 'open')
        expect(result).to eq('Generic tickets message')
      end
    end
  end

  describe '#scope' do
    it 'raises NotImplementedError' do
      intent_instance = described_class.new(params: show_my_tickets_params)
      expect { intent_instance.send(:scope) }.to raise_error(NotImplementedError, "Subclasses must implement #scope")
    end
  end

  describe '#status' do
    it 'raises NotImplementedError' do
      intent_instance = described_class.new(params: show_my_tickets_params)
      expect { intent_instance.send(:status) }.to raise_error(NotImplementedError, "Subclasses must implement #status")
    end
  end

  describe '#mime_type' do
    it 'returns card/tickets when tickets present' do
      intent_instance = described_class.new(params: show_my_tickets_params)
      allow(intent_instance).to receive(:tickets).and_return([double('ticket')])
      expect(intent_instance.send(:mime_type)).to eq('card/tickets')
    end

    it 'returns text/md when no tickets' do
      intent_instance = described_class.new(params: show_my_tickets_params)
      allow(intent_instance).to receive(:tickets).and_return([])
      expect(intent_instance.send(:mime_type)).to eq('text/md')
    end
  end

  describe '#entities' do
    it 'returns first 3 entities from intent_meta' do
      params = show_my_tickets_params
      params[:responses][0][:intent_meta][:entity] = %w[email vpn password network printer]
      intent_instance = described_class.new(params: params)

      expect(intent_instance.send(:entities)).to eq(%w[email vpn password])
    end

    it 'returns empty array when no entities' do
      intent_instance = described_class.new(params: show_my_tickets_params)
      expect(intent_instance.send(:entities)).to eq([])
    end
  end

  describe '#filter_by_entity?' do
    it 'returns false when enable_entity_filter is false' do
      intent_instance = described_class.new(params: show_my_tickets_params)
      allow(intent_instance).to receive(:enable_entity_filter?).and_return(false)
      allow(intent_instance).to receive(:entities).and_return(['email'])

      expect(intent_instance.send(:filter_by_entity?)).to be false
    end

    it 'returns false when entities are empty' do
      intent_instance = described_class.new(params: show_my_tickets_params)
      allow(intent_instance).to receive(:enable_entity_filter?).and_return(true)
      allow(intent_instance).to receive(:entities).and_return([])

      expect(intent_instance.send(:filter_by_entity?)).to be false
    end

    it 'returns true when both conditions are met' do
      intent_instance = described_class.new(params: show_my_tickets_params)
      allow(intent_instance).to receive(:enable_entity_filter?).and_return(true)
      allow(intent_instance).to receive(:entities).and_return(['email'])

      expect(intent_instance.send(:filter_by_entity?)).to be true
    end
  end

  describe '#enable_entity_filter?' do
    it 'returns false by default' do
      intent_instance = described_class.new(params: show_my_tickets_params)
      expect(intent_instance.send(:enable_entity_filter?)).to be false
    end
  end

  describe '#entity_filter_conditions' do
    it 'generates SQL conditions for entities' do
      params = show_my_tickets_params
      params[:responses][0][:intent_meta][:entity] = %w[email vpn]
      intent_instance = described_class.new(params: params)

      result = intent_instance.send(:entity_filter_conditions)

      expect(result).to include('LOWER(helpdesk_tickets.subject) LIKE :q0')
      expect(result).to include('LOWER(helpdesk_ticket_bodies.description) LIKE :q0')
      expect(result).to include('LOWER(helpdesk_tickets.subject) LIKE :q1')
      expect(result).to include('LOWER(helpdesk_ticket_bodies.description) LIKE :q1')
      expect(result).to include(' OR ')
    end
  end

  describe '#entity_filter_params' do
    it 'generates parameters hash for entities' do
      params = show_my_tickets_params
      params[:responses][0][:intent_meta][:entity] = %w[email vpn]
      intent_instance = described_class.new(params: params)

      result = intent_instance.send(:entity_filter_params)

      expect(result).to eq({ q0: '%email%', q1: '%vpn%' })
    end
  end

  describe '#ticket_body_sql_join' do
    it 'returns SQL join statement' do
      intent_instance = described_class.new(params: show_my_tickets_params)

      result = intent_instance.send(:ticket_body_sql_join)

      expect(result).to eq('LEFT OUTER JOIN helpdesk_ticket_bodies ON helpdesk_ticket_bodies.ticket_id = helpdesk_tickets.id AND helpdesk_ticket_bodies.account_id = helpdesk_tickets.account_id')
    end
  end

  describe '#tickets' do
    let(:mock_query) { spy('query') }
    let(:mock_base_query) { spy('base_query') }

    before do
      allow(User).to receive(:current).and_return(double('user', tickets: mock_base_query))
      allow(mock_base_query).to receive(:exclude_archived_ws).and_return(mock_base_query)
      allow(mock_base_query).to receive(:visible).and_return(mock_base_query)
      allow(mock_base_query).to receive(:non_onboarding).and_return(mock_base_query)
      allow(mock_base_query).to receive(:includes).with(:responder, :ticket_status).and_return(mock_query)
    end

    context 'when filtering by entity with non-empty result' do
      it 'returns filtered tickets without fallback' do
        params = show_my_tickets_params
        params[:responses][0][:intent_meta][:entity] = %w[email]
        intent_instance = described_class.new(params: params)

        allow(intent_instance).to receive(:scope).and_return(:unresolved)
        allow(intent_instance).to receive(:enable_entity_filter?).and_return(true)

        allow(mock_query).to receive(:joins).and_return(mock_query)
        allow(mock_query).to receive(:includes).and_return(mock_query)
        allow(mock_query).to receive(:where).and_return(mock_query)
        allow(mock_query).to receive(:send).with(:unresolved).and_return(mock_query)
        allow(mock_query).to receive(:order).with(id: :desc).and_return(mock_query)
        allow(mock_query).to receive(:limit).with(10).and_return([double('ticket')])

        tickets = intent_instance.send(:tickets)

        expect(tickets).to be_an(Array)
        expect(tickets).not_to be_empty
        expect(mock_base_query).not_to have_received(:send).with(:unresolved) # No fallback
        expect(intent_instance.send(:tickets_fallback_occurred?)).to be false
      end
    end

    context 'when filtering by entity with empty result (triggers fallback)' do
      it 'returns fallback tickets and sets fallback flag' do
        params = show_my_tickets_params
        params[:responses][0][:intent_meta][:entity] = %w[nonexistent]
        intent_instance = described_class.new(params: params)

        allow(intent_instance).to receive(:scope).and_return(:unresolved)
        allow(intent_instance).to receive(:enable_entity_filter?).and_return(true)

        allow(mock_query).to receive(:joins).and_return(mock_query)
        allow(mock_query).to receive(:includes).and_return(mock_query)
        allow(mock_query).to receive(:where).and_return(mock_query)
        allow(mock_query).to receive(:send).with(:unresolved).and_return(mock_query)
        allow(mock_query).to receive(:order).with(id: :desc).and_return(mock_query)
        allow(mock_query).to receive(:limit).with(10).and_return([]) # Empty filtered result
        allow(mock_base_query).to receive(:send).with(:unresolved).and_return(mock_base_query)
        allow(mock_base_query).to receive(:order).with(id: :desc).and_return(mock_base_query)
        allow(mock_base_query).to receive(:limit).with(10).and_return([double('ticket')])

        tickets = intent_instance.send(:tickets)

        expect(tickets).to be_an(Array)
        expect(tickets).not_to be_empty
        expect(mock_base_query).to have_received(:send).with(:unresolved) # Fallback triggered
        expect(intent_instance.send(:tickets_fallback_occurred?)).to be true
      end
    end

    context 'when not filtering by entity' do
      it 'returns unfiltered tickets without entity filtering' do
        intent_instance = described_class.new(params: show_my_tickets_params)

        allow(intent_instance).to receive(:scope).and_return(:unresolved)
        allow(intent_instance).to receive(:enable_entity_filter?).and_return(false)

        allow(mock_query).to receive(:send).with(:unresolved).and_return(mock_query)
        allow(mock_query).to receive(:order).with(id: :desc).and_return(mock_query)
        allow(mock_query).to receive(:limit).with(10).and_return([double('ticket')])

        tickets = intent_instance.send(:tickets)

        expect(tickets).to be_an(Array)
        expect(tickets).not_to be_empty
        expect(mock_query).not_to have_received(:joins)
        expect(mock_query).not_to have_received(:where)
        expect(intent_instance.send(:tickets_fallback_occurred?)).to be false
      end
    end
  end

  describe '#tickets_fallback_occurred?' do
    let(:intent_instance) { described_class.new(params: show_my_tickets_params) }
    let(:mock_query) { spy('query') }
    let(:mock_base_query) { spy('base_query') }

    before do
      allow(User).to receive(:current).and_return(double('user', tickets: mock_base_query))
      allow(mock_base_query).to receive(:exclude_archived_ws).and_return(mock_base_query)
      allow(mock_base_query).to receive(:visible).and_return(mock_base_query)
      allow(mock_base_query).to receive(:non_onboarding).and_return(mock_base_query)
      allow(mock_base_query).to receive(:includes).with(:responder, :ticket_status).and_return(mock_query)
    end

    context 'when fallback has occurred' do
      it 'returns true' do
        params = show_my_tickets_params
        params[:responses][0][:intent_meta][:entity] = %w[nonexistent]
        intent_instance = described_class.new(params: params)

        allow(intent_instance).to receive(:scope).and_return(:unresolved)
        allow(intent_instance).to receive(:status).and_return(:open)
        allow(intent_instance).to receive(:enable_entity_filter?).and_return(true)

        allow(mock_query).to receive(:joins).and_return(mock_query)
        allow(mock_query).to receive(:includes).and_return(mock_query)
        allow(mock_query).to receive(:where).and_return(mock_query)
        allow(mock_query).to receive(:send).with(:unresolved).and_return(mock_query)
        allow(mock_query).to receive(:order).with(id: :desc).and_return(mock_query)
        allow(mock_query).to receive(:limit).with(10).and_return([]) # Empty filtered result
        allow(mock_base_query).to receive(:send).with(:unresolved).and_return(mock_base_query)
        allow(mock_base_query).to receive(:order).with(id: :desc).and_return(mock_base_query)
        allow(mock_base_query).to receive(:limit).with(10).and_return([double('ticket')])

        intent_instance.send(:tickets) # Ensure tickets is called to set @tickets_fallback
        expect(intent_instance.send(:tickets_fallback_occurred?)).to be true
      end
    end

    context 'when no fallback has occurred' do
      it 'returns false' do
        params = show_my_tickets_params
        params[:responses][0][:intent_meta][:entity] = %w[email]
        intent_instance = described_class.new(params: params)

        allow(intent_instance).to receive(:scope).and_return(:unresolved)
        allow(intent_instance).to receive(:status).and_return(:open)
        allow(intent_instance).to receive(:enable_entity_filter?).and_return(true)

        allow(mock_query).to receive(:joins).and_return(mock_query)
        allow(mock_query).to receive(:includes).and_return(mock_query)
        allow(mock_query).to receive(:where).and_return(mock_query)
        allow(mock_query).to receive(:send).with(:unresolved).and_return(mock_query)
        allow(mock_query).to receive(:order).with(id: :desc).and_return(mock_query)
        allow(mock_query).to receive(:limit).with(10).and_return([double('ticket')]) # Non-empty result

        intent_instance.send(:tickets) # Ensure tickets is called to set @tickets_fallback
        expect(intent_instance.send(:tickets_fallback_occurred?)).to be false
      end
    end
  end
end
