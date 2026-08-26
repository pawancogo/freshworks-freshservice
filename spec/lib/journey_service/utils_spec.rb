# frozen_string_literal: true

require 'spec_helper'

# rubocop:disable all
RSpec.describe JourneyService::Utils do
  include JourneyHelper
  include TicketHelper

  let(:default_params) { { 'page' => 1, 'per_page' => 50 } }
  let(:client_timeout) { { timeout: 10 } }

  shared_context 'client request setup' do |endpoint_name|
    let(:endpoint) { endpoint_name }
    let(:client_instance) { instance_double(JourneyService::Client) }
    
    def stub_client_response(status, data = nil)
      allow_any_instance_of(JourneyService::Client).to receive(:send)
        .with(endpoint, hash_including(default_params), client_timeout)
        .and_return(send("#{endpoint}_data", status, data))
    end

    def stub_empty_client_response(status)
      allow_any_instance_of(JourneyService::Client).to receive(:send)
        .with(endpoint, hash_including(default_params), client_timeout)
        .and_return([])
    end

    def stub_invalid_client_response(status)
      allow_any_instance_of(JourneyService::Client).to receive(:send)
        .with(endpoint, hash_including(default_params), client_timeout)
        .and_return("invalid response")
    end
  end

  shared_examples 'handles error responses' do |method, *args|
    [500, 403, 401].each do |status|
      it "returns empty array for #{status} response" do
        stub_client_response(status)
        expect(described_class.public_send(method, *args)).to eq([])
      end
    end
  end

  describe '.journey_meta' do
    include_context 'client request setup', :journeys

    context 'with successful response' do
      it 'returns formatted journey meta data using config id when flag is off' do
        allow(Account.current).to receive(:esm_workflow_journeyid_migration?).and_return(false)
        stub_client_response(200)
        allow_any_instance_of(JourneyService::Client).to receive(:send)
          .with(:journeys, hash_including('page' => 2, 'per_page' => 50), client_timeout)
          .and_return(journeys_data(200, []))

        expected_result = [
          ['Employee Onboarding', [[1, 'L3 Onboarding'], [2, 'L4 Onboarding']]],
          ['Employee Offboarding', [[3, 'L3 Offboarding'], [4, 'L4 Offboarding']]]
        ]
        expect(described_class.journey_meta).to eq(expected_result)
        expect(described_class.journey_meta(nil, 1)).to eq(expected_result)
        expect(described_class.journey_meta(nil, 2)).to eq([])
      end

      it 'returns formatted journey meta data using journey_id when flag is on' do
        allow(Account.current).to receive(:esm_workflow_journeyid_migration?).and_return(true)
        stub_client_response(200)
        allow_any_instance_of(JourneyService::Client).to receive(:send)
          .with(:journeys, hash_including('page' => 2, 'per_page' => 50), client_timeout)
          .and_return(journeys_data(200, []))

        expected_result = [
          ['Employee Onboarding', [[101, 'L3 Onboarding'], [102, 'L4 Onboarding']]],
          ['Employee Offboarding', [[103, 'L3 Offboarding'], [104, 'L4 Offboarding']]]
        ]
        expect(described_class.journey_meta).to eq(expected_result)
      end

      it 'handles empty response' do
        stub_client_response(200, [])
        expect(described_class.journey_meta).to eq([])
        stub_empty_client_response(200)
        expect(described_class.journey_meta).to eq([])
      end

      it 'handles invalid response' do
        stub_invalid_client_response(200)
        expect(described_class.journey_meta).to eq([])
      end

      it 'includes search term in params when provided' do
        search_term = 'onboarding'
        expected_params = default_params.merge('search_term' => search_term)
        
        expect_any_instance_of(JourneyService::Client).to receive(:send)
          .with(:journeys, hash_including(expected_params), client_timeout)
          .and_return(journeys_data(200, []))

        described_class.journey_meta(search_term)
      end
    end

    include_examples 'handles error responses', :journey_meta
  end

  describe '#journey_form_meta_request_params' do
    context 'when migration flag is on and journey_id is present' do
      before do
        allow(Account.current).to receive(:esm_workflow_journeyid_migration?).and_return(true)
      end

      it 'merges journey_config_display_id' do
        params = described_class.send(:journey_form_meta_request_params, 2)

        expect(params).to eq('journey_id' => 2, 'journey_config_display_id' => 2)
        expect(params).to have_key('journey_config_display_id')
      end
    end

    context 'when journey_config_display_id is not merged (else branch)' do
      it 'does not merge when migration flag is on and journey_id is not present' do
        allow(Account.current).to receive(:esm_workflow_journeyid_migration?).and_return(true)

        params = described_class.send(:journey_form_meta_request_params, nil)

        expect(params).to eq('journey_id' => nil)
        expect(params).not_to have_key('journey_config_display_id')
      end

      it 'does not merge when migration flag is off and journey_id is present' do
        allow(Account.current).to receive(:esm_workflow_journeyid_migration?).and_return(false)

        params = described_class.send(:journey_form_meta_request_params, 2)

        expect(params).to eq('journey_id' => 2)
        expect(params).not_to have_key('journey_config_display_id')
      end

      it 'does not merge when Account.current is nil (safe-navigation else on &. )' do
        allow(Account).to receive(:current).and_return(nil)

        params = described_class.send(:journey_form_meta_request_params, 2)

        expect(params).to eq('journey_id' => 2)
        expect(params).not_to have_key('journey_config_display_id')
      end
    end
  end

  describe '.activity_meta' do
    include_context 'client request setup', :activities

    context 'with successful response' do
      it 'returns formatted activity meta data' do
        stub_client_response(200)
        allow_any_instance_of(JourneyService::Client).to receive(:send)
          .with(:activities, hash_including('page' => 2, 'per_page' => 50), client_timeout)
          .and_return(activities_data(200, []))

        expect(described_class.activity_meta(1)).to eq(
          [[1, 'emp journey 1'], [2, 'emp journey 2'], [3, 'emp journey 3']]
        )
        expect(described_class.activity_meta(1, 1)).to eq(
          [[1, 'emp journey 1'], [2, 'emp journey 2'], [3, 'emp journey 3']]
        )
        expect(described_class.activity_meta(1, 2)).to eq([])
      end

      it 'handles empty response' do
        stub_client_response(200, [])
        expect(described_class.activity_meta(1)).to eq([])
        stub_empty_client_response(200)
        expect(described_class.activity_meta(1)).to eq([])
      end

      it 'handles invalid response' do
        stub_invalid_client_response(200)
        expect(described_class.activity_meta(1)).to eq([])
      end

      context 'when esm_workflow_journeyid_migration is enabled' do
        before do
          allow(Account.current).to receive(:esm_workflow_journeyid_migration?).and_return(true)
        end

        it 'includes journey_config_display_id when journey id migration is enabled' do
          stub_client_response(200)
          allow_any_instance_of(JourneyService::Client).to receive(:send)
            .with(:activities, hash_including('journey_id' => 1, 'journey_config_display_id' => 1), client_timeout)
            .and_return(activities_data(200, []))

          described_class.activity_meta(1)
        end
      end
    end

    include_examples 'handles error responses', :activity_meta, 1
  end

  describe '.placeholder_meta' do
    include_context 'client request setup', :placeholders

    context 'with successful response' do
      it 'returns formatted placeholder meta data' do
        stub_client_response(200)
        allow_any_instance_of(JourneyService::Client).to receive(:send)
          .with(:placeholders, hash_including('page' => 2, 'per_page' => 50), client_timeout)
          .and_return(placeholders_data(200, []))

        expect(described_class.placeholder_meta(1, 1)).to eq(
          [['ticket.journey_data.activity_form.activtiy_name.cf_user_name', 'user name'], ['ticket.journey_data.initiator_form.cf_user_name_1', 'user name 2']]
        )
        expect(described_class.placeholder_meta(1, 1, 1)).to eq(
          [['ticket.journey_data.activity_form.activtiy_name.cf_user_name', 'user name'], ['ticket.journey_data.initiator_form.cf_user_name_1', 'user name 2']]
        )
        expect(described_class.placeholder_meta(1, 1, 2)).to eq([])
      end

      it 'handles empty response' do
        stub_client_response(200, [])
        expect(described_class.placeholder_meta(1, 1)).to eq([])
        stub_empty_client_response(200)
        expect(described_class.placeholder_meta(1, 1)).to eq([])
      end

      it 'handles invalid response' do
        stub_invalid_client_response(200)
        expect(described_class.placeholder_meta(1, 1)).to eq([])
      end

      context 'when esm_workflow_journeyid_migration is enabled' do
        before do
          allow(Account.current).to receive(:esm_workflow_journeyid_migration?).and_return(true)
        end

        it 'includes journey_config_display_id when journey id migration is enabled' do
          stub_client_response(200)
          allow_any_instance_of(JourneyService::Client).to receive(:send)
            .with(
              :placeholders,
              hash_including('journey_id' => 1, 'activity_id' => 1, 'journey_config_display_id' => 1),
              client_timeout
            )
            .and_return(placeholders_data(200, []))

          described_class.placeholder_meta(1, 1)
        end
      end
    end

    context 'when esm_jr_lookup_support? is true' do
      let(:account) { Account.current }

      before do
        allow(Account.current).to receive(:esm_jr_lookup_support?).and_return(true)
      end

      it 'returns ESM format for non-lookup placeholder' do
        placeholders_payload = [
          { id: 'field1', name: 'cf_text', type: 1001, label: 'Display Name', placeholder: 'activity_form.step.cf_text' }
        ]
        allow_any_instance_of(JourneyService::Client).to receive(:send)
          .with(:placeholders, hash_including('journey_id' => 1, 'activity_id' => 1), client_timeout)
          .and_return(placeholders_data(200, placeholders_payload))

        result = described_class.placeholder_meta(1, 1)

        placeholder_key = 'ticket.journey_data.activity_form.step.cf_text'
        expect(result).to eq([["{{#{placeholder_key}}}", 'Display Name', 'Display Name', 'cf_text']])
      end

      it 'returns ESM format without nested data when type is nil' do
        placeholders_payload = [
          { id: 'field1', name: 'cf_no_type', label: 'Untyped', placeholder: 'activity_form.step.cf_no_type' }
        ]
        allow_any_instance_of(JourneyService::Client).to receive(:send)
          .with(:placeholders, hash_including('journey_id' => 1, 'activity_id' => 1), client_timeout)
          .and_return(placeholders_data(200, placeholders_payload))

        result = described_class.placeholder_meta(1, 1)
        placeholder_key = 'ticket.journey_data.activity_form.step.cf_no_type'
        expect(result).to eq([["{{#{placeholder_key}}}", 'Untyped', 'Untyped', 'cf_no_type']])
      end

      it 'returns ESM format with nested data when data_source is nil' do
        placeholders_payload = [
          {
            "name": "cf_df_user",
            "type": described_class::LOOKUP_FIELDS.first,
            "column_name": "cf_bigint01",
            "label": "user",
            "required": false,
            "choice": [],
            "choices": nil,
            "link": "/lookup_choices",
            "is_auto_complete": true,
            "placeholder": "test_journey_workflow.jn_291_form_task.cf_df_user"
          }
        ]
        allow_any_instance_of(JourneyService::Client).to receive(:send)
          .with(:placeholders, hash_including('journey_id' => 1, 'activity_id' => 1), client_timeout)
          .and_return(placeholders_data(200, placeholders_payload))

        result = described_class.placeholder_meta(1, 1)
        expect(result).to eq([["{{ticket.journey_data.test_journey_workflow.jn_291_form_task.cf_df_user}}", "user", "user", "cf_df_user", {nested: [["{{ticket.journey_data.test_journey_workflow.jn_291_form_task.cf_df_user_id}}", "user ID", "user ID", "cf_df_user_id"]]}]])
      end

      it 'Variable picker shows nested hierarchy for User Lookup fields TC-61811050 TC-61811051' do
        placeholders_payload = [
          { id: 'field1', name: 'cf_lookup', type: described_class::LOOKUP_FIELDS.first, label: 'Assignee', placeholder: 'activity_form.step.cf_lookup', data_source: 1 }
        ]
        allow_any_instance_of(JourneyService::Client).to receive(:send)
          .with(:placeholders, hash_including('journey_id' => 1, 'activity_id' => 1), client_timeout)
          .and_return(placeholders_data(200, placeholders_payload))
        result = described_class.placeholder_meta(1, 1)

        placeholder_key = 'ticket.journey_data.activity_form.step.cf_lookup'
        id_label = I18n.t('js_translations.workflow_lookup.reader_placeholder.id_label', label: 'Assignee')
        expected_nested = [["{{#{placeholder_key}_id}}", id_label, id_label, 'cf_lookup_id']]
        expect(result).to eq([["{{#{placeholder_key}}}", 'Assignee', 'Assignee', 'cf_lookup', { nested: expected_nested }]])
      end

      it 'When all type of standard & custom look up fields placeholders added, Check whether added lookup fields placeholders are accessible in all action node of workflow TC-61811030 TC-61811053' do
        placeholders_payload = [
          {
            "name": "cf_df_user",
            "type": described_class::LOOKUP_FIELDS.first,
            "column_name": "cf_bigint01",
            "label": "user",
            "data_source": 5,
            "required": false,
            "choice": [],
            "choices": nil,
            "link": "/lookup_choices",
            "is_auto_complete": true,
            "placeholder": "test_journey_workflow.jn_291_form_task.cf_df_user"
          },
          {
            "name": "cf_df_department",
            "type": described_class::LOOKUP_FIELDS.first,
            "column_name": "cf_bigint02",
            "label": "department",
            "data_source": 6,
            "required": false,
            "choice": [],
            "choices": nil,
            "link": "/lookup_choices",
            "is_auto_complete": true,
            "placeholder": "test_journey_workflow.jn_291_form_task.cf_df_department"
          },
          {
            "name": "cf_df_text",
            "type": 1001,
            "column_name": "cf_blob01",
            "label": "text",
            "data_source": nil,
            "required": false,
            "choice": [],
            "choices": nil,
            "link": nil,
            "is_auto_complete": false,
            "placeholder": "test_journey_workflow.jn_291_form_task.cf_df_text"
          }
        ]
        allow_any_instance_of(JourneyService::Client).to receive(:send)
          .with(:placeholders, hash_including('journey_id' => 1, 'activity_id' => 1), client_timeout)
          .and_return(placeholders_data(200, placeholders_payload))

        result = described_class.placeholder_meta(1, 1)
        expected_result = [
          ["{{ticket.journey_data.test_journey_workflow.jn_291_form_task.cf_df_user}}", "user", "user", "cf_df_user",
            {
              nested: [
                ["{{ticket.journey_data.test_journey_workflow.jn_291_form_task.cf_df_user_id}}", "user ID", "user ID", "cf_df_user_id"],
                ["{{ticket.journey_data.test_journey_workflow.jn_291_form_task.cf_df_user_email}}", "user Email", "user Email", "cf_df_user_email"]
              ]
          }],
          ["{{ticket.journey_data.test_journey_workflow.jn_291_form_task.cf_df_department}}", "department", "department", "cf_df_department",
          {
            nested: [
              ["{{ticket.journey_data.test_journey_workflow.jn_291_form_task.cf_df_department_id}}", "department ID", "department ID", "cf_df_department_id"]
            ]
          }],
          ["{{ticket.journey_data.test_journey_workflow.jn_291_form_task.cf_df_text}}", "text", "text", "cf_df_text"]
        ]
        expect(result).to eq(expected_result)
      end
    end

    include_examples 'handles error responses', :placeholder_meta, 1, 1
  end

  describe '.associated_journey' do
    let(:ticket) { create_ticket({ticket_type: 'Service Request'}) }
    let(:success_response) { associated_journey_data(200) }
    let(:expected_data) { success_response.with_indifferent_access }

    context 'with request store data' do
      before do
        RequestStore.store[:wf_associated_journey_hash] = { "wf_#{ticket.account_id}_#{ticket.display_id}" => expected_data }
      end

      it 'returns stored associated journey data' do
        expect(JourneyService::Client).not_to receive(:associated_journey)
      end
    end

    context 'with successful response for SR' do
      before do
        allow_any_instance_of(JourneyService::Client).to receive(:associated_journey)
          .and_return(success_response)
      end

      it 'returns and stores associated journey data' do
        result = described_class.associated_journey(ticket)
        expect(result).to eq(expected_data)
        expect(RequestStore.store[:wf_associated_journey_hash]["wf_#{ticket.account_id}_#{ticket.display_id}"]).to eq(expected_data)
      end
    end

    context 'with successful response for incident' do
      before do
        allow_any_instance_of(JourneyService::Client).to receive(:associated_journey)
          .and_return(success_response)
      end

      it 'does not store associated journey data' do
        ticket = create_ticket({ticket_type: 'Incident'})
        result = described_class.associated_journey(ticket)
        expect(result).to eq(nil)
      end
    end

    context 'when journey data is cached in RequestStore' do
      before do
        RequestStore.store[:wf_associated_journey_hash] = { "wf_#{ticket.account_id}_#{ticket.display_id}" => expected_data }
      end

      it 'returns journey id from cache' do
        expect(JourneyService::Client).not_to receive(:associated_journey)
        expect(described_class.associated_journey(ticket)).to eq(expected_data)
      end
    end

    context 'with unsuccessful response' do
      it 'returns nil for blank response' do
        allow_any_instance_of(JourneyService::Client).to receive(:associated_journey)
          .and_return(nil)
        expect(described_class.associated_journey(ticket)).to be_nil
      end

      [401, 403, 500].each do |status|
        it "returns nil for #{status} response" do
          allow_any_instance_of(JourneyService::Client).to receive(:associated_journey)
            .and_return(associated_journey_data(status))
          expect(described_class.associated_journey(ticket)).to be_nil
        end
      end
    end
  end

  describe '.edge_case_coverage' do
    it 'returns empty array for invalid response argument' do
      expect(described_class.send(:extract_items, nil, nil)).to eq([])
    end

    it 'returns empty array for invalid endpoint argument' do
      expect(described_class.send(:extract_items, { response_data: {} }, nil)).to eq([])
    end
  end

  describe '.fetch_data' do
    include_context 'client request setup', :journeys
    
    let(:meta_response) do
      {
        response_data: {
          journeyConfigs: [{ id: 1, name: 'Journey 1' }],
          meta_data: { current_page: 1, total_pages: 3, total_items: 150, page_size: 50 }
        }
      }
    end
  
    let(:second_page_response) do
      {
        response_data: {
          journeyConfigs: [{ id: 2, name: 'Journey 2' }],
          meta_data: { current_page: 1, total_pages: 3, total_items: 150, page_size: 50 }
        }
      }
    end
  
    let(:third_page_response) do
      {
        response_data: {
          journeyConfigs: [{ id: 3, name: 'Journey 3' }],
          meta_data: { current_page: 1, total_pages: 3, total_items: 150, page_size: 50 }
        }
      }
    end
  
    context 'with multiple pages' do
      before do
        allow_any_instance_of(JourneyService::Client).to receive(:send)
          .with(:journeys, hash_including('page' => 1), anything)
          .and_return(meta_response)
        
        allow_any_instance_of(JourneyService::Client).to receive(:send)
          .with(:journeys, hash_including('page' => 2), anything)
          .and_return(second_page_response)
        
        allow_any_instance_of(JourneyService::Client).to receive(:send)
          .with(:journeys, hash_including('page' => 3), anything)
          .and_return(third_page_response)
      end
  
      it 'fetches all pages and combines results' do
        result = described_class.send(:fetch_paginated_data, :journeys)
        expect(result.size).to eq(3)
      end
    end

    context 'with group_by parameter' do
      let(:grouped_response) do
        {
          response_data: {
            journeyConfigs: [
              { id: 1, type: 'A', name: 'First' },
              { id: 2, type: 'B', name: 'Second' },
              { id: 3, type: 'A', name: 'Third' }
            ],
            meta_data: { current_page: 1, total_pages: 1, total_items: 3, page_size: 50 }
          }
        }
      end
  
      before do
        allow_any_instance_of(JourneyService::Client).to receive(:send)
          .with(:journeys, anything, anything)
          .and_return(grouped_response)
      end
  
      it 'groups results by specified key' do
        result = described_class.send(:fetch_paginated_data, :journeys, {}, :type)
        expect(result['A'].size).to eq(2)
        expect(result['B'].size).to eq(1)
      end
    end
  
    context 'error handling' do
      let(:error_message) { "Test error" }
      
      before do
        allow(Rails.logger).to receive(:error)
        allow(NewRelic::Agent).to receive(:notice_error)
        allow(described_class).to receive(:initialize_data_structure).and_call_original
      end

      it 'handles and logs StandardError in fetch_data block' do
        allow(described_class).to receive(:fetch_page_specific_data)
          .and_raise(StandardError, error_message)
        allow(described_class).to receive(:fetch_paginated_data)
          .and_raise(StandardError, error_message)
        result = described_class.send(:fetch_data, :journeys)
        expect(Rails.logger).to have_received(:error)
          .with("Error in journey service: #{error_message}")
        expect(NewRelic::Agent).to have_received(:notice_error)
          .with(instance_of(StandardError))
        expect(result).to eq([])
      end

      it 'handles network errors gracefully' do
        allow_any_instance_of(JourneyService::Client).to receive(:send)
          .and_raise(StandardError.new("Network Error"))
        result = described_class.send(:fetch_data, :journeys)
        expect(result).to eq([])
      end
  
      it 'handles invalid responses' do
        allow_any_instance_of(JourneyService::Client).to receive(:send)
          .and_return("invalid response")
        result = described_class.send(:fetch_data, :journeys)
        expect(result).to eq([])
      end
    end
  end

  describe '.fetch_journey_field_name_for_ids' do
    include_context 'client request setup', :journeys

    let(:default_hash) { { '' => 'None', '--' => 'Any' } }

    before do
      allow_any_instance_of(JourneyService::Client).to receive(:send)
        .with(:journeys, hash_including(default_params), client_timeout)
        .and_return(journeys_data(200))
      allow_any_instance_of(JourneyService::Client).to receive(:send)
        .with(:journeys, hash_including('page' => 2, 'per_page' => 50), client_timeout)
        .and_return(journeys_data(200, []))
    end

    context 'when esm_workflow_journeyid_migration is disabled' do
      before do
        allow(Account.current).to receive(:esm_workflow_journeyid_migration?).and_return(false)
      end

      it 'builds names_hash keyed by config id' do
        old_name, new_name = described_class.fetch_journey_field_name_for_ids('1', '2', default_hash)
        expect(old_name).to eq('L3 Onboarding')
        expect(new_name).to eq('L4 Onboarding')
      end
    end

    context 'when esm_workflow_journeyid_migration is enabled' do
      before do
        allow(Account.current).to receive(:esm_workflow_journeyid_migration?).and_return(true)
      end

      it 'builds names_hash keyed by journey_id' do
        old_name, new_name = described_class.fetch_journey_field_name_for_ids('101', '102', default_hash)
        expect(old_name).to eq('L3 Onboarding')
        expect(new_name).to eq('L4 Onboarding')
      end

      it 'returns nil for config ids when flag is on' do
        old_name, new_name = described_class.fetch_journey_field_name_for_ids('1', '2', default_hash)
        expect(old_name).to be_nil
        expect(new_name).to be_nil
      end
    end
  end

  describe '.get_associated_journey_ids' do
    include_context 'client request setup', :journeys

    context 'with successful response' do
      it 'returns formatted journey_ids' do
        allow_any_instance_of(JourneyService::Client).to receive(:send)
                                                           .with(endpoint, hash_including('ids' => '1,2,3,4', 'page' => 1, 'per_page' => 50), client_timeout)
                                                           .and_return(journeys_ids(200, nil))

        expected_result = [101,102, 103, 104]
        expect(described_class.get_associated_journey_ids([1,2,3,4])).to eq(expected_result)
      end

      it 'handles empty response' do
        allow_any_instance_of(JourneyService::Client).to receive(:send)
                                                           .with(endpoint, hash_including('ids' => '1,2,3,4'), client_timeout)
                                                           .and_return(journeys_ids(200, []))

        expected_result = [1,2,3,4]
        expect(described_class.get_associated_journey_ids([1,2,3,4])).to eq(expected_result)
      end

      it 'handles 404 status case response' do
        allow_any_instance_of(JourneyService::Client).to receive(:send)
                                                           .with(endpoint, hash_including('ids' => '1,2,3,4'), client_timeout)
                                                           .and_return(journeys_ids(404, []))

        expected_result = [1,2,3,4]
        expect(described_class.get_associated_journey_ids([1,2,3,4])).to eq(expected_result)
      end

      it 'handles for blank Ids status case response' do
        allow_any_instance_of(JourneyService::Client).to receive(:send)
                                                           .with(endpoint, hash_including('ids' => '1,2,3,4'), client_timeout)
                                                           .and_return(journeys_ids(404, []))

        expected_result = []
        expect(described_class.get_associated_journey_ids([""])).to eq(expected_result)
      end
    end

  end
end
# rubocop:enable all
