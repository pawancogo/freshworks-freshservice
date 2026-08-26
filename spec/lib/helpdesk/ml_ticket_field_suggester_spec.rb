# frozen_string_literal: true
require 'spec_helper'

describe Helpdesk::MlTicketFieldSuggester do
  context 'TFS  APIs response' do

    # rubocop:disable Metrics/MethodLength
    def predict_api_response
      {
        'group_id': {
          'conf_val': 24,
          'response': 'No',
          'conf': 'low'
        },
        'sub_category': {
          'conf_val': 87,
          'response': 'Computer',
          'conf': 'high'
        },
        'urgency': {
          'conf_val': 40,
          'response': 'Low',
          'conf': 'low'
        },
        'impact': {
          'conf_val': 38,
          'response': 'Low',
          'conf': 'low'
        },
        'category': {
          'conf_val': 100,
          'response': 'Hardware',
          'conf': 'high'
        },
        'priority': {
          'conf_val': 46,
          'response': 'High',
          'conf': 'low'
        },
        'item_category': {
          'conf_val': 84,
          'response': 'PC',
          'conf': 'high'
        }
      }
    end
    # rubocop:enable Metrics/MethodLength

    before do
      allow(Config).to receive(:ml_tfs_config).and_return({ fields: %w(category sub_category item_category urgency priority impact group_id), eligible_fields: %w(category sub_category item_category urgency priority impact group_id), threshold: 'high', enabled: true })
      @ml_ticket = @account.tickets.last
    end

    it 'should predict fields of a ticket - ml_tfs' do
      stub_request(:post, MlServiceConfig[:ml_tfs][:predict_api]).to_return(status: 200, body: predict_api_response.to_json, headers: { 'Content-Type' => 'application/json' })
      described_class.new({ticket_id: @ml_ticket.id, fields: Config.ml_tfs_config[:fields]}).perform_predict_api
      expect(@ml_ticket.ml_tfs_attributes[:show_predicted]).to eq(true)
      expect(@ml_ticket.ml_tfs_attributes[:fields]['category']).to eq('Hardware')
      expect(@ml_ticket.ml_tfs_attributes[:fields]['sub_category']).to eq('Computer')
      expect(@ml_ticket.ml_tfs_attributes[:fields]['item_category']).to eq('PC')
    end

    context 'when V2 ERM Flag is enabled' do
      it 'doesnt perform the predict flow - Because in v2, freddy posts the prediction' do
        allow_any_instance_of(Account).to receive(:mee_tfs_v2_erm?).and_return(true)
        Helpdesk::MlTicketFieldSuggester.enqueue(@ml_ticket)
        expect(SidekiqWorker).not_to receive(:enqueue)
      end
    end

    it 'performs perform_feedback_api_v2 without custom fields' do
      args = { priority: 'High', custom_field: 'Cust Value' }
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return('')
      Helpdesk::MlTicketFieldSuggester.new(args).perform_feedback_api_v2
    end

    it 'performs perform_feedback_api_v2 with custom fields' do
      args = { priority: 'High', custom_field: 'Cust Value' }
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return('')
      allow_any_instance_of(Account).to receive(:mee_tfs_custom_fields?).and_return(true)
      Helpdesk::MlTicketFieldSuggester.new(args).perform_feedback_api_v2
    end
  end

  describe 'TFS plan field constants' do
    it 'defines TICKET_FIELDS_FOR_PRO_PLAN for Central TFS field sync' do
      expect(described_class::TICKET_FIELDS_FOR_PRO_PLAN).to eq(%w[group_id category])
    end
  end
end
