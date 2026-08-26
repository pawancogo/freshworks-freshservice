# frozen_string_literal: true
require_relative '../spec_helper'

describe Software::SaasDataPoller do
  include Cmdb::CmdbTestHelper
  include Cmdb::RedisClearHelper
  include Software::ApplicationsTestHelper

  before_all do
    String.class_eval do
      alias_method :string_value, :to_s
    end
  end

  after(:all) do
    String.class_eval do
      remove_method :string_value
    end
  end

  before(:each) do
    @account_id = @account.id.to_s
    @mesg = {}
    @payload_type = 'application'
    @correlation_id = SecureRandom.uuid
    @transaction_id = SecureRandom.uuid
    @payload_id = SecureRandom.uuid
    @trace_id = SecureRandom.uuid
  end

  it 'should enqueue saas app worker' do
    attrs = { account_id: @account_id, payload: @mesg, payload_type: @payload_type, correlation_id: @correlation_id, transaction_id: @transaction_id, payload_id: @payload_id, trace_id: @trace_id, is_hagrid_enabled: nil }
    allow_any_instance_of(CloudAdapter::Sqs).to receive(:bulk_poll) do |&block|
      block.call({}, JSON.parse({
        'AccountID': @account_id,
        'PayloadType': @payload_type,
        'CorrelationId': @correlation_id,
        'TransactionId': @transaction_id,
        'PayloadId': @payload_id,
        'TraceId': @trace_id
      }.to_json))
    end
    expect(SidekiqWorker).to receive(:enqueue).with(Software::SaasAppDataProcessor, attrs)
    Software::SaasDataPoller.new.perform({})
  end

  it 'should enqueue saas app worker with hagrid enabled flag' do
    attrs = { account_id: @account_id, payload: @mesg, payload_type: @payload_type, correlation_id: @correlation_id, transaction_id: @transaction_id, payload_id: @payload_id, trace_id: @trace_id, is_hagrid_enabled: 'true' }
    allow_any_instance_of(CloudAdapter::Sqs).to receive(:bulk_poll) do |&block|
      block.call({}, JSON.parse({
        'AccountID': @account_id,
        'PayloadType': @payload_type,
        'CorrelationId': @correlation_id,
        'TransactionId': @transaction_id,
        'PayloadId': @payload_id,
        'TraceId': @trace_id,
        'IsHagridEnabled': 'true'
      }.to_json))
    end
    expect(SidekiqWorker).to receive(:enqueue).with(Software::SaasAppDataProcessor, attrs)
    Software::SaasDataPoller.new.perform({})
  end

  it 'should have is_hagrid_enabled property in application central payload' do
    args = { correlation_id: SecureRandom.uuid, instance_identifier: SecureRandom.uuid, payload_type: 'application', config_id: SecureRandom.uuid, transaction_id: SecureRandom.uuid, payload_id: SecureRandom.uuid, trace_id: SecureRandom.uuid, is_hagrid_enabled: 'true' }
    app = create_application
    source = create_app_source('zoom')
    app.sources = [source]
    config_id = SecureRandom.uuid
    updated_app_payload = { name: app.name, label: app.name, application_type: 'saas', source: 'zoom', config_id: config_id }
    allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(updated_app_payload))
    allow_any_instance_of(FreshpipeServices::PushToCentral)
      .to receive(:perform)
            .and_wrap_original do |method, options|
      expect(options[:payload][:model_properties][:is_hagrid_enabled]).to eql('true')
      method.call(options)
    end
    Software::SaasAppDataProcessor.new.perform(args)
  end

  it 'should enqueue saas app user worker' do
    @payload_type = 'application_user'
    attrs = { account_id: @account_id, payload: @mesg, payload_type: @payload_type, correlation_id: @correlation_id, transaction_id: @transaction_id, payload_id: @payload_id, trace_id: @trace_id, is_hagrid_enabled: nil }
    allow_any_instance_of(CloudAdapter::Sqs).to receive(:bulk_poll) do |&block|
      block.call({}, JSON.parse({
        'AccountID': @account_id,
        'PayloadType': @payload_type,
        'CorrelationId': @correlation_id,
        'TransactionId': @transaction_id,
        'PayloadId': @payload_id,
        'TraceId': @trace_id
      }.to_json))
    end
    expect(SidekiqWorker).to receive(:enqueue).with(Software::SaasAppUserDataProcessor, attrs)
    Software::SaasDataPoller.new.perform({})
  end
end
