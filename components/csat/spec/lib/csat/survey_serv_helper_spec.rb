# frozen_string_literal: true
require 'rails_helper'

module Csat
  RSpec.describe SurveyServHelper, type: :helper do
    include ActiveSupport::Testing::TimeHelpers

    let(:dummy_class) do
      Class.new do
        include SurveyServHelper

        attr_reader :account

        def account_id
          Account.current.id
        end

        def current_account
          Account.current
        end
      end
    end

    let(:subject) { dummy_class.new }

    describe '#payload_with_user_privileges' do
      it 'should verify user privilege when workspace is not sent' do
        expected = {
          account_id: @account.id,
          organisation_id: subject.organisation_id,
          is_user_authenticated: true,
          has_edit_privilege: true,
          sub: SURVEY_SERV_CONFIG[:client_id],
          subscription_plan: @account.subscription_from_cache.plan_name.downcase
        }
        expect(subject.payload_with_user_privileges(workspace_id: nil)).to eq(expected)
      end
    end

    describe '#module_config' do
      context 'when module_type is set' do
        let(:risk_class) do
          Class.new(dummy_class) do
            def module_type
              :risk
            end
          end
        end
        let(:risk_subject) { risk_class.new }

        it 'returns config for the given module_type' do
          expect(risk_subject.send(:module_config)).to eq(Constants::MODULE_CONFIG[:risk])
        end

        it 'resolves survey_module from MODULE_CONFIG' do
          expect(risk_subject.survey_module).to eq('risk')
        end

        it 'resolves privileges_map from MODULE_CONFIG' do
          expect(risk_subject.privileges_map).to eq(Constants::RISK_SURVEY_PRIVILEGES_MAP)
        end
      end

      context 'when module_type is set but not in MODULE_CONFIG' do
        let(:unknown_class) do
          Class.new(dummy_class) do
            def module_type
              :unknown
            end
          end
        end
        let(:unknown_subject) { unknown_class.new }

        it 'returns nil for module_config' do
          expect(unknown_subject.send(:module_config)).to be_nil
        end

        it 'returns nil for survey_module' do
          expect(unknown_subject.survey_module).to be_nil
        end

        it 'falls back to default PRIVILEGES_MAP' do
          expect(unknown_subject.privileges_map).to eq(Constants::PRIVILEGES_MAP)
        end
      end

      context 'when module_type is nil' do
        it 'returns nil for module_config' do
          expect(subject.send(:module_config)).to be_nil
        end

        it 'returns nil for survey_module' do
          expect(subject.survey_module).to be_nil
        end

        it 'returns default PRIVILEGES_MAP for privileges_map' do
          expect(subject.privileges_map).to eq(Constants::PRIVILEGES_MAP)
        end
      end
    end

    describe '#make_client_request_worker' do
      let(:request_params) do
        {
          body: { survey_id: '123' },
          config_endpoint_key: :adhoc_trigger,
          method: 'post',
          payload: { account_id: @account.id },
          params: { test: 'param' },
          placeholder_url_params: { surveyId: '123' },
          headers: { 'Content-Type' => 'application/json' },
          multipart: false
        }
      end
      let(:mock_response) { double('response', status: 200, body: { success: true }) }

      before do
        allow(subject).to receive(:make_client_request).and_return(mock_response)
        allow(SidekiqWorker).to receive(:enqueue_at)
      end

      context 'when response status is not 429' do
        it 'calls make_client_request with correct parameters' do
          expect(subject).to receive(:make_client_request).with(request_params)
          subject.make_client_request_worker(**request_params)
        end

        it 'returns the response from make_client_request' do
          result = subject.make_client_request_worker(**request_params)
          expect(result).to eq(mock_response)
        end

        it 'does not enqueue retry worker' do
          subject.make_client_request_worker(**request_params)
          expect(SidekiqWorker).not_to have_received(:enqueue_at)
        end
      end

      context 'when response status is 429 (rate limited)' do
        let(:rate_limited_response) { double('response', status: 429, body: { error: 'Rate limited' }, headers: {}) }

        before do
          allow(subject).to receive(:make_client_request).and_return(rate_limited_response)
        end

        it 'calls make_client_request with correct parameters' do
          expect(subject).to receive(:make_client_request).with(**request_params)
          subject.make_client_request_worker(**request_params)
        end

        it 'returns the rate limited response' do
          result = subject.make_client_request_worker(**request_params)
          expect(result).to eq(rate_limited_response)
        end

        context 'when retry-after header is not present' do
          it 'enqueues SurveyServRetryApiWorker with random delay between 1-5 minutes' do
            expected_job_params = request_params.except(:body, :config_endpoint_key, :method, :payload, :params, :placeholder_url_params, :headers, :multipart).merge(
              body: request_params[:body],
              config_endpoint_key: request_params[:config_endpoint_key],
              method: request_params[:method],
              payload: request_params[:payload],
              params: request_params[:params],
              placeholder_url_params: request_params[:placeholder_url_params],
              headers: request_params[:headers],
              multipart: request_params[:multipart],
              retry_count: 0
            )
            freeze_time do
              min_time = 1.minute.from_now
              max_time = 5.minutes.from_now
              expect(SidekiqWorker).to receive(:enqueue_at) do |time, worker_class, params|
                expect(time).to be_between(min_time, max_time)
                expect(worker_class).to eq(Csat::SurveyServRetryApiWorker)
                expect(params).to eq(expected_job_params)
              end
              subject.make_client_request_worker(**request_params)
            end
          end
        end

        context 'when retry-after header is present' do
          let(:rate_limited_response_with_header) { double('response', status: 429, body: { error: 'Rate limited' }, headers: { 'retry-after' => '30' }) }

          before do
            allow(subject).to receive(:make_client_request).and_return(rate_limited_response_with_header)
          end

          it 'enqueues SurveyServRetryApiWorker using retry-after header value with randomization' do
            expected_job_params = request_params.except(:body, :config_endpoint_key, :method, :payload, :params, :placeholder_url_params, :headers, :multipart).merge(
              body: request_params[:body],
              config_endpoint_key: request_params[:config_endpoint_key],
              method: request_params[:method],
              payload: request_params[:payload],
              params: request_params[:params],
              placeholder_url_params: request_params[:placeholder_url_params],
              headers: request_params[:headers],
              multipart: request_params[:multipart],
              retry_count: 0
            )
            freeze_time do
              min_time = 60.seconds.from_now
              max_time = 120.seconds.from_now
              expect(SidekiqWorker).to receive(:enqueue_at) do |time, worker_class, params|
                expect(time).to be_between(min_time, max_time)
                expect(worker_class).to eq(Csat::SurveyServRetryApiWorker)
                expect(params).to eq(expected_job_params)
              end
              subject.make_client_request_worker(**request_params)
            end
          end

          it 'enqueues SurveyServRetryApiWorker using retry-after header value with randomization - Retry-After header is present' do
            rate_limited_response_with_header = double('response', status: 429, body: { error: 'Rate limited' }, headers: { 'Retry-After' => '30' })
            allow(subject).to receive(:make_client_request).and_return(rate_limited_response_with_header)
            expected_job_params = request_params.except(:body, :config_endpoint_key, :method, :payload, :params, :placeholder_url_params, :headers, :multipart).merge(
              body: request_params[:body],
              config_endpoint_key: request_params[:config_endpoint_key],
              method: request_params[:method],
              payload: request_params[:payload],
              params: request_params[:params],
              placeholder_url_params: request_params[:placeholder_url_params],
              headers: request_params[:headers],
              multipart: request_params[:multipart],
              retry_count: 0
            )
            freeze_time do
              min_time = 60.seconds.from_now
              max_time = 120.seconds.from_now
              expect(SidekiqWorker).to receive(:enqueue_at) do |time, worker_class, params|
                expect(time).to be_between(min_time, max_time)
                expect(worker_class).to eq(Csat::SurveyServRetryApiWorker)
                expect(params).to eq(expected_job_params)
              end
              subject.make_client_request_worker(**request_params)
            end
          end
        end

        it 'logs the rate limit scenario' do
          subject.make_client_request_worker(**request_params)
          expect(SidekiqWorker).to have_received(:enqueue_at).once
        end

        context 'when retry count is less than MAX_RETRY_WORKER_COUNT' do
          let(:request_params_with_retry) { request_params.merge(retry_count: 1) }

          it 'enqueues retry job when under retry limit' do
            subject.make_client_request_worker(**request_params_with_retry)
            expect(SidekiqWorker).to have_received(:enqueue_at).once
          end
        end

        context 'when retry count equals or exceeds MAX_RETRY_WORKER_COUNT' do
          let(:request_params_max_retry) { request_params.merge(retry_count: Csat::Constants::MAX_RETRY_WORKER_COUNT) }

          before do
            allow(subject).to receive(:log_with_tags)
          end

          it 'does not enqueue retry job when retry limit reached' do
            subject.make_client_request_worker(**request_params_max_retry)
            expect(SidekiqWorker).not_to have_received(:enqueue_at)
          end

          it 'logs maximum retry exceeded message' do
            expected_log_message = "SurveyServ API rate limit exceeded, maximum retries (#{Csat::Constants::MAX_RETRY_WORKER_COUNT}) reached, job failed for account #{Account.current.id}, status: 429, body:{error: \"Rate limited\"}, config_endpoint_key: #{request_params_max_retry[:config_endpoint_key]}, payload: #{request_params_max_retry[:payload]}, params: #{request_params_max_retry[:params]}, placeholder_url_params: #{request_params_max_retry[:placeholder_url_params]}"
            subject.make_client_request_worker(**request_params_max_retry)
            expect(subject).to have_received(:log_with_tags).with(expected_log_message)
          end

          it 'still returns the rate limited response' do
            result = subject.make_client_request_worker(**request_params_max_retry)
            expect(result).to eq(rate_limited_response)
          end
        end
      end
    end
  end
end
