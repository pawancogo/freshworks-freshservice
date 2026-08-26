# frozen_string_literal: true
require 'spec_helper'
load 'support/audit_log/subscription_helper.rb'

describe AuditLog::Transformers::Subscription do
  include SubscriptionHelper
  let(:klass) { AuditLog::Transformers::Subscription }
  let(:dummy_requester) { mock_subscription_response }

  context '#transform_description' do
    it "transforms update modified agents" do
      hypertrail_response = mock_subscription_response('update', { associated_object: {} })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(4)
        expect(transformed[0]).to include('card_number_update')
      end
    end

    it "transforms modified acount status" do
      hypertrail_response = mock_subscription_response('update', { associated_object: {} })
      hypertrail_response[:data][0][:content][:changes][:currency_name] = "USD"
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(4)
        expect(transformed[1]).to include('Modified account status')
      end
    end

    it "transforms modified currency" do
      hypertrail_response = mock_subscription_response('update', { associated_object: {} })
      hypertrail_response[:data][0][:content][:changes][:currency_name] = "USD"
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(4)
        expect(transformed[2]).to include('The invoice amount for your Freshservice account has been changed from')
      end
    end

    it "transforms modified acount status" do
      hypertrail_response = mock_subscription_response('update', { associated_object: {} })
      hypertrail_response[:data][0][:content][:changes][:currency_name] = "USD"
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(4)
        expect(transformed[3]).to include('Modified billing cycle')
      end
    end

    it "transforms create should be nil" do
      hypertrail_response = mock_subscription_response('create', { associated_object: {} })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform
        expect(transformed).to be(nil)
      end
    end
  end
end
