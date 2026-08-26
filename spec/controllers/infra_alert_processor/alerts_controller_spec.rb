# frozen_string_literal: true
require 'spec_helper'

RSpec.describe InfraAlertProcessor::AlertsController, type: :controller do
  before_all do
    InfraAlertProcessor.configure do |config|
      config.memcached_config[:servers] = []
    end
    @rds_alert_subject = 'cloudwatch-rds-cpu-utilization'
  end

  routes { InfraAlertProcessor::Engine.routes }

  describe 'POST #receive_alert' do
    it 'performs memcached cleanup when memcached memory usage alert is received' do
      alert_subject = 'memcached-pod-high-memory-usage'
      Sidekiq::Testing.inline! do
        expect(InfraAlertProcessor::MemcachedCleanup).to receive(:perform)
        post :receive_alert, format: :json, params: {'token': AppConfig['infra_alerts_token'], 'message': {'type': 'memcached', 'subject': alert_subject}}
        expect(response).to be_successful
      end
    end

    it 'sets bottleneck redis key when firing alert is received for RDS instance' do
      Sidekiq::Testing.inline! do
        post :receive_alert, format: :json, params: {'token': AppConfig['infra_alerts_token'], 'message': {'type': 'rds', 'subject': @rds_alert_subject, 'rds_instance': 'test-instance', status: 'firing'}}
        expect(InfraAlertProcessor::ProcessRdsAlert.having_bottleneck?('shard_1')).to be(true)
      end
    end

    it 'removes bottleneck redis key when resolved alert is received for RDS instance' do
      Sidekiq::Testing.inline! do
        post :receive_alert, format: :json, params: {'token': AppConfig['infra_alerts_token'], 'message': {'type': 'rds', 'subject': @rds_alert_subject, 'rds_instance': 'test-instance', status: 'resolved'}}
        expect(InfraAlertProcessor::ProcessRdsAlert.having_bottleneck?('shard_1')).to be(false)
      end
    end
  end
end
