# frozen_string_literal: true

require 'spec_helper'

describe Search::V2::Mobile::SuggestController, type: :controller, v2_controller: true do
  include Cmdb::CmdbTestHelper
  include Catalog::ItemHelper
  include TicketHelper

  setup :activate_authlogic

  describe '#ticket global search' do

    before_all do
      @category = create_service_category
      @item = create_service_item_with_lookup_fields(@category.id)
      @account.reload
      @account.make_current
      @account.clear_account_additional_settings_from_cache
      @account.reset_feature_from_cache_variable
      @asset = create_config_item(ci_type_id: @account.ci_types.services.id)
    end

    before(:each) do
      login_admin
    end

    it 'should search index in esm with ws_id' do
      @ticket = create_ticket({status: 2, subject: 'test ticket1', ticket_type: 'Service Request', priority: 2, requester_id: 2})
      @ticket.save_ticket
      @ticket.responder_id = nil
      @ticket.save(validate: false)
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:total_entries).and_return(1)
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(Search::Utils.wrap_paginate([@ticket], 1, 0, 1))
      allow_any_instance_of(Search::V2::Mobile::SuggestController).to receive(:is_native_mobile?).and_return(true)
      get :index, format: 'json', params: controller_params({search_key: 'te', search_class: 'ticket', page: '1'})[:params]
      expect(response).to be_successful
      parsed_response = JSON.parse(response.body)
      parsed_response[0]['helpdesk_ticket'].include?('workspace_id')
      parsed_response[0]['helpdesk_ticket']['workspace_id'].eql?(@ticket.workspace_id)
    end

    it 'should search config items (assets) in esm with ws_id' do
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:total_entries).and_return(1)
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(Search::Utils.wrap_paginate([@asset], 1, 0, 1))
      allow_any_instance_of(Search::V2::Mobile::SuggestController).to receive(:is_native_mobile?).and_return(true)
      get :index, format: 'json', params: controller_params({search_key: 'la', search_class: 'configitems', page: '1'})[:params]
      expect(response).to be_successful
      parsed_response = JSON.parse(response.body)
      expect(parsed_response).to be_a(Array)
      expect(parsed_response[0]).to have_key('config_item')
      expect(parsed_response[0]['config_item']).to have_key('id')
      expect(parsed_response[0]['config_item']).to have_key('name')
      expect(parsed_response[0]['config_item']).to have_key('workspace_id')
      expect(parsed_response[0]['config_item']).to have_key('display_id')
      expect(parsed_response[0]['config_item']['workspace_id']).to eql(@asset.workspace_id)
    end

  end

  describe 'before_action :parse_search_filters' do
    before(:each) do
      login_admin
    end

    context 'when data_hash parameter is present' do
      context 'when search_class is ticket' do
        it 'parses valid JSON data_hash and sets @current_options' do
          data_hash = [
            {'value' => 'open', 'condition' => 'status', 'operator' => 'is', 'type' => 'default'},
            {'value' => 'high', 'condition' => 'priority', 'operator' => 'is', 'type' => 'default'}
          ].to_json
          ticket_filter = instance_double('Ticket::TicketFilterQueryHash')
          allow(::Ticket::TicketFilterQueryHash).to receive(:new).and_return(ticket_filter)
          allow(ticket_filter).to receive(:to_system_format).and_return([
            {'condition' => 'status', 'value' => 'open', 'ff_name' => 'default'},
            {'condition' => 'priority', 'value' => 'high', 'ff_name' => 'default'}
          ])

          allow(controller).to receive(:search) # Mock the search method to avoid complex dependencies

          get :index, format: 'json', params: controller_params({
            search_key: 'test',
            search_class: 'ticket',
            data_hash: data_hash
          })[:params]

          expect(assigns(:current_options)).to eq({'status' => 'open', 'priority' => 'high'})
        end

        it 'handles empty data_hash array' do
          data_hash = [].to_json
          allow(controller).to receive(:search) # Mock the search method to avoid complex dependencies
          ticket_filter = instance_double('Ticket::TicketFilterQueryHash')
          allow(::Ticket::TicketFilterQueryHash).to receive(:new).and_return(ticket_filter)
          allow(ticket_filter).to receive(:to_system_format).and_return([])

          get :index, format: 'json', params: controller_params({
            search_key: 'test',
            search_class: 'ticket',
            data_hash: data_hash
          })[:params]

          expect(assigns(:current_options)).to eq({})
        end

        it 'handles invalid JSON in data_hash and sets empty options' do
          data_hash = 'invalid json'
          allow(Rails.logger).to receive(:error)
          allow(controller).to receive(:search) # Mock the search method to avoid complex dependencies

          get :index, format: 'json', params: controller_params({
            search_key: 'test',
            search_class: 'ticket',
            data_hash: data_hash
          })[:params]

          expect(assigns(:current_options)).to eq({})
          expect(Rails.logger).to have_received(:error).with(/Invalid data_hash JSON/)
        end
      end

      context 'when search_class is archived_tickets' do
        it 'parses valid JSON data_hash and sets @current_options' do
          data_hash = [
            {'value' => 'closed', 'condition' => 'status', 'operator' => 'is', 'type' => 'default'},
            {'value' => 'IT', 'condition' => 'department', 'operator' => 'is', 'type' => 'default'}
          ].to_json

          # Mock the TicketFilterQueryHash behavior
          ticket_filter = instance_double('Ticket::TicketFilterQueryHash')
          allow(::Ticket::TicketFilterQueryHash).to receive(:new).and_return(ticket_filter)
          allow(ticket_filter).to receive(:to_system_format).and_return([
            {'condition' => 'status', 'value' => 'closed', 'ff_name' => 'default'},
            {'condition' => 'department', 'value' => 'IT', 'ff_name' => 'default'}
          ])

          allow(controller).to receive(:search) # Mock the search method to avoid complex dependencies

          get :index, format: 'json', params: controller_params({
            search_key: 'test',
            search_class: 'archived_tickets',
            data_hash: data_hash
          })[:params]

          expect(assigns(:current_options)).to eq({'status' => 'closed', 'department' => 'IT'})
        end
      end

      context 'when search_class is not ticket or archived_tickets' do
        it 'does not parse data_hash for solutions search_class' do
          data_hash = [{'category' => 'FAQ'}].to_json
          allow(controller).to receive(:search) # Mock the search method to avoid complex dependencies

          get :index, format: 'json', params: controller_params({
            search_key: 'test',
            search_class: 'solutions',
            data_hash: data_hash
          })[:params]

          expect(assigns(:current_options)).to be_nil
        end

        it 'does not parse data_hash for customer search_class' do
          data_hash = [{'role' => 'agent'}].to_json
          allow(controller).to receive(:search) # Mock the search method to avoid complex dependencies

          get :index, format: 'json', params: controller_params({
            search_key: 'test',
            search_class: 'customer',
            data_hash: data_hash
          })[:params]

          expect(assigns(:current_options)).to be_nil
        end
      end
    end

    context 'when data_hash parameter is not present' do
      it 'does not set @current_options' do
        allow(controller).to receive(:search) # Mock the search method to avoid complex dependencies

        get :index, format: 'json', params: controller_params({
          search_key: 'test',
          search_class: 'ticket'
        })[:params]

        expect(assigns(:current_options)).to be_nil
      end
    end
  end

  describe 'before_action :set_mobile_search_context' do
    before(:each) do
      login_admin
    end

    context 'when search_class is ticket' do
      it 'sets filtered_ticket_search context when current_options is present' do
        data_hash = [{'status' => 'open'}].to_json
        allow(controller).to receive(:search) # Mock the search method to avoid complex dependencies

        get :index, format: 'json', params: controller_params({
          search_key: 'test',
          search_class: 'ticket',
          data_hash: data_hash
        })[:params]

        expect(assigns(:search_context)).to eq(:filtered_ticket_search)
      end

      it 'sets tickets_global_search context when current_options is not present' do
        allow(controller).to receive(:search) # Mock the search method to avoid complex dependencies

        get :index, format: 'json', params: controller_params({
          search_key: 'test',
          search_class: 'ticket'
        })[:params]

        expect(assigns(:search_context)).to eq(:tickets_global_search)
      end
    end

    context 'when search_class is solutions' do
      it 'sets solutions_global_search context' do
        allow(controller).to receive(:search) # Mock the search method to avoid complex dependencies

        get :index, format: 'json', params: controller_params({
          search_key: 'test',
          search_class: 'solutions'
        })[:params]

        expect(assigns(:search_context)).to eq(:solutions_global_search)
      end
    end

    context 'when search_class is customer' do
      it 'sets contacts_global_search context' do
        allow(controller).to receive(:search) # Mock the search method to avoid complex dependencies

        get :index, format: 'json', params: controller_params({
          search_key: 'test',
          search_class: 'customer'
        })[:params]

        expect(assigns(:search_context)).to eq(:contacts_global_search)
      end
    end

    context 'when search_class is archived_tickets' do
      it 'sets filtered_archive_ticket_search context when current_options is present' do
        data_hash = [{'status' => 'closed'}].to_json
        allow(controller).to receive(:search) # Mock the search method to avoid complex dependencies

        get :index, format: 'json', params: controller_params({
          search_key: 'test',
          search_class: 'archived_tickets',
          data_hash: data_hash
        })[:params]

        expect(assigns(:search_context)).to eq(:filtered_archive_ticket_search)
      end

      it 'sets archive_tickets_global_search context when current_options is not present' do
        allow(controller).to receive(:search) # Mock the search method to avoid complex dependencies

        get :index, format: 'json', params: controller_params({
          search_key: 'test',
          search_class: 'archived_tickets'
        })[:params]

        expect(assigns(:search_context)).to eq(:archive_tickets_global_search)
      end
    end
  end

  describe 'before_action integration tests' do
    before(:each) do
      login_admin
    end

    it 'executes both before_actions in correct order for ticket search with filters' do
      # Use the advanced format that TicketFilterQueryHash expects
      data_hash = [
        {'value' => 'open', 'condition' => 'status', 'operator' => 'is', 'type' => 'default'},
        {'value' => 'high', 'condition' => 'priority', 'operator' => 'is', 'type' => 'default'}
      ].to_json
      ticket_filter = instance_double('Ticket::TicketFilterQueryHash')
      allow(::Ticket::TicketFilterQueryHash).to receive(:new).and_return(ticket_filter)
      allow(ticket_filter).to receive(:to_system_format).and_return([
        {'condition' => 'status', 'value' => 'open', 'ff_name' => 'default'},
        {'condition' => 'priority', 'value' => 'high', 'ff_name' => 'default'}
      ])

      allow(controller).to receive(:search) # Mock the search method to avoid complex dependencies

      get :index, format: 'json', params: controller_params({
        search_key: 'test',
        search_class: 'ticket',
        data_hash: data_hash
      })[:params]

      # Verify parse_search_filters was executed
      expect(assigns(:current_options)).to eq({'status' => 'open', 'priority' => 'high'})

      # Verify set_mobile_search_context was executed with the parsed options
      expect(assigns(:search_context)).to eq(:filtered_ticket_search)
    end

    it 'executes both before_actions for archived tickets search without filters' do
      allow(controller).to receive(:search) # Mock the search method to avoid complex dependencies

      get :index, format: 'json', params: controller_params({
        search_key: 'test',
        search_class: 'archived_tickets'
      })[:params]

      # Verify parse_search_filters did not set options (no data_hash)
      expect(assigns(:current_options)).to be_nil

      # Verify set_mobile_search_context was executed without current_options
      expect(assigns(:search_context)).to eq(:archive_tickets_global_search)
    end
  end

end
