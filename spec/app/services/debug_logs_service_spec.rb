# frozen_string_literal: true
require 'spec_helper'
require 'helpers/admin/debug_logs_test_helper'

RSpec.describe Admin::DebugLogsService do
  let(:params) do
    { cursor: '[23, 2323]', search: 'random_text' }
  end

  include Admin::DebugLogsTestHelper

  describe '#haystack ufl request body' do
    it 'constructs the freshquery in correct format' do
      params = { 'cursor': %w[233 2323], 'payload.action_epoch': 23323232, 'payload.actor.id': 23, 'payload.model_properties.id': 23, 'payload.model_properties.event': 'integration_created',
                  'payload.model_properties.code': 'integration_created', 'search': 'random_text'}
      parsed_freshquery = construct_freshquery(params)
      assert_equal(match_expected_freshquery.match?(parsed_freshquery), true)
    end
  end

  describe '#haystack ufl response body' do
    it 'returns data with cursor, count and results' do
      allow_any_instance_of(HaystackUflProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: haystack_response))
      api_response = described_class.call(params: params)
      expect(api_response.keys).to eq(%w(total cursor results))
    end

    it 'converts the cursor in haytack response from integer to string values' do
      expect(haystack_response['cursor'].first.class.to_s).to eq('Integer')
      allow_any_instance_of(HaystackUflProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: haystack_response))
      api_response = described_class.call(params: params)
      expect(api_response['cursor'].first.class.to_s).to eq('String')
    end
  end

  describe '#error in haystack response' do
    it 'raises error when response from haystack fails' do
      allow_any_instance_of(HaystackUflProxy).to receive(:call).and_return(Faraday::Response.new(status: 404, body: {}))
      expect { described_class.call(params: params) }.to raise_error("Haystack failed with response: {status: 404, body: {}, response_headers: nil} & params: {cursor: \"[23, 2323]\", search: \"random_text\"}")
    end

    it '#raises error when request body contain null value for sort_direction key' do
      # instead of rejecting key like for 'cursor' haystack throws 5xx when null value is set for 'sort_direction' key
      params.merge!(sort_by: nil)
      allow_any_instance_of(HaystackUflProxy).to receive(:call).and_return(Faraday::Response.new(status: 500, body: {}))
      expect { described_class.call(params: params) }.to raise_error("Haystack failed with response: {status: 500, body: {}, response_headers: nil} & params: #{params.symbolize_keys.transform_keys!(&DebugLogsConstants::FILTER_MAP)}")
    end
  end

  private

  def construct_freshquery(params)
    freshquery = "account_id: '#{Account.current.id}' AND payload_type: 'debug_logs_create' AND payload.model: 'debuglog' AND payload.action: 'create'"
    params.each do |key, value|
      next if key == :cursor || value.nil?
      (key == :search) ? freshquery += " AND '#{value}'" : freshquery += " AND #{key}: '#{value}'"
    end
    freshquery
  end

  def match_expected_freshquery
    /account_id: ('[0-9]\d*') AND payload_type: 'debug_logs_create' AND payload.model: 'debuglog' AND payload.action: 'create' AND payload.action_epoch: ('[0-9]\d*') AND payload.actor.id: ('[0-9]\d*') AND payload.model_properties.id: ('[0-9]\d*') AND payload.model_properties.event: (.*) AND payload.model_properties.code: (.*) AND '.*'/
  end
end
