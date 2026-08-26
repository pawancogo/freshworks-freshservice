# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Enrichment::ActivityServices::Consumer, type: :consumer do

  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  def account
    Account.current
  end

  context 'asset_activity_filter' do
    before_all do
      @account.enable_asset_activity_filter!
    end

    it 'should return the filtered url' do
      args = { object_id: 52, account_id: @account.id, since: 1704819476000, before: 1705495108498, start_token: nil, actor:["Discovery Probe"], filtered_activity: true, object_type: :asset}
      required_url = Enrichment::ActivityServices::Consumer.new.get_required_url(args)
      required_url.split('/').include?("asset_filtered").should be_eql true
    end

    it 'should return the query params with actor ' do
      args = {object_id:52, object_type: :asset, account_id: @account.id, since:1704819476000, before:1705495108498, start_token: nil, actor:["Discovery Probe"], cond:"not actor", filtered_activity: true}
      query_params = Enrichment::ActivityServices::Consumer.new.get_query_params(args)
      query_params.is_a?(String).should be_eql true
    end

    it 'should return the query params with time range' do
      args = {object_id:52, object_type: :asset, account_id: @account.id, since:1704819476000, before:1705495108498, start_token: nil, filtered_activity: true}
      query_params = Enrichment::ActivityServices::Consumer.new.get_query_params(args)
      query_params.is_a?(Hash).should be_eql true
    end

    it 'should return the filtered query params'  do
      args = {object_id:52, object_type: :asset, account_id: @account.id, since:1704819476000, before:1705495108498, start_token:nil, actor:["Discovery Probe"], cond:"not actor", filtered_activity:true}
      query_params = {since:1704819476000, before:1705495108498}
      query_params = Enrichment::ActivityServices::Consumer.new.parse_query_params(args, query_params)
      query_params.is_a?(String).should be_eql true
    end

    it 'should return the filtered query params without actor array'  do
      args = {object_id:52, object_type: :asset, account_id: @account.id, since:1704819476000, before:1705495108498, start_token:nil, filtered_activity: true}
      query_params = {since:1704819476000, before:1705495108498}
      query_params = Enrichment::ActivityServices::Consumer.new.parse_query_params(args, query_params)
      query_params.is_a?(Hash).should be_eql true
    end
  end

  context 'requester timeline query params' do
    it 'includes type in query params when provided as a string' do
      args = { object_id: 1, object_type: :requester, account_id: @account.id, type: 'ticket' }
      query_params = described_class.new.get_query_params(args)

      expect(query_params[:type]).to eq('ticket')
      expect(query_params).to be_a(Hash)
    end

    it 'flattens type array params without bracket encoding' do
      args = { object_id: 1, object_type: :requester, account_id: @account.id, type: %w[ticket document_template] }
      query_params = described_class.new.get_query_params(args)

      expect(query_params).to be_a(String)
      expect(query_params).to include('type=ticket')
      expect(query_params).to include('type=document_template')
      expect(query_params).not_to include('%5B%5D')
    end

    it 'removes bracket encoding from repeated array query keys' do
      query_string = described_class.new.flatten_repeated_array_params(type: %w[ticket journey])

      expect(query_string).to eq('type=ticket&type=journey')
    end
  end
end
