# frozen_string_literal: true

require 'rails_helper'

module Csat
  RSpec.describe SurveyServRetryApiWorker, type: :worker do
    let(:worker) { described_class.new }
    let(:mock_response) { instance_double('Faraday::Response', status: 200, body: 'success') }

    let(:args) do
      {
        body: { survey_id: '123' },
        config_endpoint_key: 'adhoc_trigger',
        method: 'post',
        payload: { account_id: @account.id },
        params: { test: 'param' },
        placeholder_url_params: { surveyId: '123' },
        headers: { 'Content-Type' => 'application/json' },
        multipart: false
      }
    end

    before do
      allow(worker).to receive(:make_client_request_worker).and_return(mock_response)
      allow(worker).to receive(:log_with_tags)
    end

    describe 'sidekiq options' do
      it 'has correct queue configuration' do
        expect(described_class.sidekiq_options_hash['queue']).to eq(:survey_sync)
      end

      it 'does not have automatic retry configured' do
        expect(described_class.sidekiq_options_hash['retry']).to eq(0)
      end
    end

    describe '#perform' do
      it 'calls make_client_request_worker with correct parameters including retry_count' do
        expect(worker).to receive(:make_client_request_worker).with(
          body: args[:body],
          config_endpoint_key: args[:config_endpoint_key],
          method: args[:method],
          payload: args[:payload],
          params: args[:params],
          placeholder_url_params: args[:placeholder_url_params],
          headers: args[:headers],
          multipart: args[:multipart],
          retry_count: 1
        )
        worker.perform(args)
      end

      it 'does not raise any errors' do
        expect { worker.perform(args) }.not_to raise_error
      end

      it 'logs processing information with retry count' do
        args_copy = args.deep_dup
        args_copy.deep_symbolize_keys!
        expected_log_message = "SurveyServRetryApiWorker :: Processing retry attempt 0 for account :: #{Account.current.id} :: args: #{args_copy}"
        worker.perform(args)
        expect(worker).to have_received(:log_with_tags).with(expected_log_message)
      end

      context 'when args contain existing retry_count' do
        let(:args_with_retry) { args.merge(retry_count: 2) }

        it 'passes incremented retry_count to make_client_request_worker' do
          expect(worker).to receive(:make_client_request_worker).with(
            hash_including(retry_count: 3)
          )
          worker.perform(args_with_retry)
        end

        it 'logs correct retry attempt number' do
          args_copy = args_with_retry.deep_dup
          args_copy.deep_symbolize_keys!
          expected_log_message = "SurveyServRetryApiWorker :: Processing retry attempt 2 for account :: #{Account.current.id} :: args: #{args_copy}"
          worker.perform(args_with_retry)
          expect(worker).to have_received(:log_with_tags).with(expected_log_message)
        end
      end

      context 'with 4xx client error response' do
        let(:client_error_response) { instance_double('Faraday::Response', status: 400, body: 'Bad request') }

        before do
          allow(worker).to receive(:make_client_request_worker).and_return(client_error_response)
        end

        it 'logs error details for 4xx responses' do
          args_copy = args.deep_dup
          args_copy.deep_symbolize_keys!
          expected_log_message = "acc:#{Account.current.id}, status: 400, body:Bad request, args: #{args_copy}"
          worker.perform(args)
          expect(worker).to have_received(:log_with_tags).with(expected_log_message)
        end
      end

      context 'with successful response (status 200)' do
        let(:success_response) { instance_double('Faraday::Response', status: 200, body: 'success') }

        before do
          allow(worker).to receive(:make_client_request_worker).and_return(success_response)
        end

        it 'does not log 4xx error messages' do
          worker.perform(args)
          expect(worker).not_to have_received(:log_with_tags).with(/acc:.*status: 200/)
        end
      end

      context 'with 5xx server error response' do
        let(:server_error_response) { instance_double('Faraday::Response', status: 500, body: 'Internal server error') }

        before do
          allow(worker).to receive(:make_client_request_worker).and_return(server_error_response)
        end

        it 'does not log error details for 5xx responses' do
          worker.perform(args)
          expect(worker).not_to have_received(:log_with_tags).with(/acc:.*status: 500/)
        end
      end
    end
  end
end
