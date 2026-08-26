# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('spec/support/account_helper')
RSpec.describe Freddy::TicketFieldSuggesterHandler, type: :controller, v2_controller: true do

  include TicketHelper
  include GroupHelper

  before_all do
    @ticket = create_ticket({ status: 2 }, create_group(@account, { name: 'Tickets' }))
    @account.features.ml_tfs.create
  end

  def ticket_prediction_default_fields
    [
      { name: 'priority', value: 'low' },
      { name: 'urgency', value: 'low' },
      { name: 'impact', value: 'low' },
      { name: 'group_id', value: '13000279945' },
      { name: 'category', value: 'IT' },
      { name: 'sub_category', value: 'IT SUB' },
      { name: 'item_category', value: nil }
    ]
  end

  def ticket_prediction_custom_fields
    [
      { name: 'gf_string_0', value: 'Resolved' },
      { name: 'gf_string_7', value: 'Processing' }
    ]
  end

  def ticket_prediction_payload
    payload = {data:{}}
    payload[:data][:account_id] = @account.id
    payload[:data][:ticket_id] = @ticket.id
    payload[:data][:default_fields] = ticket_prediction_default_fields
    payload[:data][:custom_fields] = ticket_prediction_custom_fields
    payload
  end

  describe '#call' do
    it 'calls Predict API with correct parameters' do
      payload = ticket_prediction_payload
      fields_arr = %w[group_id category priority urgency impact sub_category item_category gf_string_0 gf_string_7]
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      allow(Config).to(receive(:ml_tfs_config).and_return({ fields: fields_arr, threshold: 'high', enabled: true }))
      allow_any_instance_of(Account).to(receive(:mee_tfs_custom_fields?)).and_return(true)
      Freddy::TicketFieldSuggesterHandler.new(params: payload[:data]).call
      @ticket.schema_less_ticket.save(validate: false)
      @ticket.reload
      default_fields = ticket_prediction_default_fields.map { |hash| [hash[:name], hash[:value]] }.to_h
      default_fields["priority"] = "1"
      default_fields["urgency"] = "1"
      default_fields["impact"] = "1"
      default_fields.delete("item_category")
      custom_fields = ticket_prediction_custom_fields.map { |hash| [hash[:name], hash[:value]] }.to_h
      expect(@ticket.ml_tfs_attributes).to include(show_predicted: true)
      expect(@ticket.ml_tfs_attributes[:fields]).to eq(default_fields)
      expect(@ticket.ml_tfs_attributes[:custom_fields]).to eq(custom_fields)
    end

    it 'calls Predict API with invalid Priority' do
      payload = ticket_prediction_payload
      payload[:data][:default_fields][0][:value] = 'Test'
      fields_arr = %w[group_id category priority urgency impact sub_category item_category]
      allow(Config).to(receive(:ml_tfs_config).and_return({ fields: fields_arr, threshold: 'high', enabled: true }))
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      Freddy::TicketFieldSuggesterHandler.new(params: payload[:data]).call
      @ticket.schema_less_ticket.save(validate: false)
      @ticket.reload
      expect(@ticket.ml_tfs_attributes[:fields]).not_to include(priority: 'Test')
    end

    it 'calls Predict API with invalid Impact' do
      payload = ticket_prediction_payload
      payload[:data][:default_fields][2][:value] = 'Test'
      fields_arr = %w[group_id priority category impact urgency sub_category item_category]
      allow(Config).to(receive(:ml_tfs_config).and_return({ fields: fields_arr, threshold: 'high', enabled: true }))
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      Freddy::TicketFieldSuggesterHandler.new(params: payload[:data]).call
      @ticket.schema_less_ticket.save(validate: false)
      @ticket.reload
      expect(@ticket.ml_tfs_attributes[:fields]).not_to include(impact: 'Test')
    end

    it 'calls Predict API with invalid Urgency' do
      payload = ticket_prediction_payload
      payload[:data][:default_fields][1][:value] = 'Test'
      fields_arr = %w[group_id priority category impact urgency sub_category item_category]
      allow(Config).to(receive(:ml_tfs_config).and_return({ fields: fields_arr, threshold: 'high', enabled: true }))
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      Freddy::TicketFieldSuggesterHandler.new(params: payload[:data]).call
      @ticket.schema_less_ticket.save(validate: false)
      @ticket.reload
      expect(@ticket.ml_tfs_attributes[:fields]).not_to include(urgency: 'Test')
    end

    it 'calls Predict API with valid Priority' do
      payload = ticket_prediction_payload
      fields_arr = %w[group_id category priority urgency impact sub_category item_category]
      allow(Config).to(receive(:ml_tfs_config).and_return({ fields: fields_arr, threshold: 'high', enabled: true }))
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      Freddy::TicketFieldSuggesterHandler.new(params: payload[:data]).call
      @ticket.schema_less_ticket.save(validate: false)
      @ticket.reload
      expect(@ticket.ml_tfs_attributes[:fields]).to include("priority" => '1')
    end

    it 'calls Predict API with valid Impact' do
      payload = ticket_prediction_payload
      fields_arr = %w[group_id category priority urgency impact sub_category item_category]
      allow(Config).to(receive(:ml_tfs_config).and_return({ fields: fields_arr, threshold: 'high', enabled: true }))
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      Freddy::TicketFieldSuggesterHandler.new(params: payload[:data]).call
      @ticket.schema_less_ticket.save(validate: false)
      @ticket.reload
      expect(@ticket.ml_tfs_attributes[:fields]).to include("impact" => '1')
    end

    it 'calls Predict API with valid Urgency' do
      payload = ticket_prediction_payload
      fields_arr = %w[group_id category priority urgency impact sub_category item_category]
      allow(Config).to(receive(:ml_tfs_config).and_return({ fields: fields_arr, threshold: 'high', enabled: true }))
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      allow_any_instance_of(Account).to receive(:features_included?).with(:priority_matrix).and_return(true)
      Freddy::TicketFieldSuggesterHandler.new(params: payload[:data]).call
      @ticket.schema_less_ticket.save(validate: false)
      @ticket.reload
      expect(@ticket.ml_tfs_attributes[:fields]).to include("urgency" => '1')
    end

    it 'calls Predict API with custom nested fields' do
      payload = ticket_prediction_payload
      fields_arr = %w[group_id category priority urgency impact]
      allow(Config).to(receive(:ml_tfs_config).and_return({ fields: fields_arr, threshold: 'high', enabled: true }))
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      allow_any_instance_of(Account).to receive(:features_included?).with(:priority_matrix).and_return(true)
      allow_any_instance_of(Account).to receive(:priority_matrix).and_return(nil)
      allow_any_instance_of(Account).to receive(:mee_tfs_custom_fields?).and_return(true)
      Freddy::TicketFieldSuggesterHandler.new(params: payload[:data]).call
      @ticket.schema_less_ticket.save(validate: false)
      @ticket.reload
      expect(@ticket.ml_tfs_attributes[:fields]).to include("urgency" => '1')
    end
  end
end
