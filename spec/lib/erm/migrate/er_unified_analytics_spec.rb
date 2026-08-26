# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Erm::Migrate::ErUnifiedAnalytics, type: :unit do
  let(:account) { @account }
  let(:success_response) { double('Net::HTTPResponse', code: '200', body: '') }
  let(:instance) { described_class.new }

  before do
    allow(described_class).to receive(:new).and_return(instance)
    allow(instance).to receive(:sleep)
  end

  def response_with_headers(code:, body: '', retry_after: nil)
    response = double('Net::HTTPResponse', code: code, body: body)
    allow(response).to receive(:[]).with('retry-after').and_return(retry_after)
    allow(response).to receive(:[]).with('Retry-After').and_return(nil)
    response
  end

  describe '.execute!' do
    context 'when freddy_insights_feature is disabled' do
      before { allow(Account.current).to receive(:freddy_insights_feature?).and_return(false) }

      it 'short-circuits before instantiating and returns true' do
        expect(described_class).not_to receive(:new)
        expect(instance).not_to receive(:update_analytics_restrictions)
        expect(described_class.execute!).to be true
      end

      it 'logs that execution was skipped' do
        expect(Rails.logger).to receive(:info)
          .with(/execute! skipped for account #{account.id}.*freddy_insights_feature not enabled/)
        described_class.execute!
      end
    end

    context 'when freddy_insights_feature is enabled' do
      before { allow(Account.current).to receive(:freddy_insights_feature?).and_return(true) }

      it 'PATCHes with NEW_INSIGHTS_EXPERIENCE=true and returns true on success' do
        expected_payload = {
          featureConfig: { pages: { landing: { NEW_INSIGHTS_EXPERIENCE: true } } }
        }
        expect(instance).to receive(:update_analytics_restrictions).with(expected_payload).and_return(success_response)

        expect(described_class.execute!).to be true
      end

      it 'logs success after the patch succeeds' do
        allow(instance).to receive(:update_analytics_restrictions).and_return(success_response)

        expect(Rails.logger).to receive(:info).with(/execute! succeeded for account #{account.id}/)
        described_class.execute!
      end

      context 'when the API is rate limited (429)' do
        it 'sleeps for the retry-after value and returns true on eventual success' do
          call_count = 0
          allow(instance).to receive(:update_analytics_restrictions) do
            call_count += 1
            (call_count < 2) ? response_with_headers(code: '429', retry_after: '2') : success_response
          end

          expect(instance).to receive(:sleep).with(2).once
          expect(described_class.execute!).to be true
          expect(call_count).to eq(2)
        end

        it 'falls back to the default 429 delay when retry-after is missing' do
          call_count = 0
          allow(instance).to receive(:update_analytics_restrictions) do
            call_count += 1
            (call_count < 2) ? response_with_headers(code: '429', retry_after: nil) : success_response
          end

          expect(instance).to receive(:sleep)
            .with(described_class::RETRY_DELAY_ON_429_SECONDS_DEFAULT).once
          expect(described_class.execute!).to be true
        end

        it 'returns false after exhausting MAX_RETRIES' do
          allow(instance).to receive(:update_analytics_restrictions)
            .and_return(response_with_headers(code: '429', retry_after: '2'))

          expect(instance).to receive(:sleep).with(2)
            .exactly(described_class::MAX_RETRIES - 1).times
          expect(Rails.logger).to receive(:error).with(/execute! failed for account #{account.id}.*429/)
          expect(described_class.execute!).to be false
        end
      end

      context 'when the API returns a non-429 error' do
        it 'sleeps for RETRY_DELAY_SECONDS and returns true on eventual success' do
          call_count = 0
          allow(instance).to receive(:update_analytics_restrictions) do
            call_count += 1
            (call_count < 2) ? response_with_headers(code: '500', body: 'boom') : success_response
          end

          expect(instance).to receive(:sleep)
            .with(described_class::RETRY_DELAY_SECONDS).once
          expect(described_class.execute!).to be true
        end

        it 'returns false after exhausting MAX_RETRIES and logs the error' do
          allow(instance).to receive(:update_analytics_restrictions)
            .and_return(response_with_headers(code: '500', body: 'boom'))

          expect(instance).to receive(:sleep)
            .with(described_class::RETRY_DELAY_SECONDS)
            .exactly(described_class::MAX_RETRIES - 1).times
          expect(Rails.logger).to receive(:error).with(/execute! failed for account #{account.id}.*boom/)
          expect(described_class.execute!).to be false
        end
      end

      context 'when a network error occurs' do
        it 'sleeps for RETRY_DELAY_SECONDS and returns true on eventual success' do
          call_count = 0
          allow(instance).to receive(:update_analytics_restrictions) do
            call_count += 1
            raise Errno::ECONNREFUSED if call_count < 2

            success_response
          end

          expect(instance).to receive(:sleep)
            .with(described_class::RETRY_DELAY_SECONDS).once
          expect(described_class.execute!).to be true
        end

        it 'returns false after exhausting MAX_RETRIES' do
          allow(instance).to receive(:update_analytics_restrictions).and_raise(Errno::ECONNREFUSED)

          expect(instance).to receive(:sleep)
            .with(described_class::RETRY_DELAY_SECONDS)
            .exactly(described_class::MAX_RETRIES - 1).times
          expect(Rails.logger).to receive(:error).with(/execute! failed for account #{account.id}/)
          expect(described_class.execute!).to be false
        end
      end
    end
  end

  describe '.pre_rollback!' do
    it 'PATCHes with NEW_INSIGHTS_EXPERIENCE=false and returns true on success' do
      expected_payload = {
        featureConfig: { pages: { landing: { NEW_INSIGHTS_EXPERIENCE: false } } }
      }
      expect(instance).to receive(:update_analytics_restrictions).with(expected_payload).and_return(success_response)

      expect(described_class.pre_rollback!).to be true
    end

    it 'runs unconditionally and does not check freddy_insights_feature?' do
      allow(Account.current).to receive(:freddy_insights_feature?).and_return(false)
      expect(instance).to receive(:update_analytics_restrictions).and_return(success_response)

      expect(described_class.pre_rollback!).to be true
    end

    it 'logs success after the patch succeeds' do
      allow(instance).to receive(:update_analytics_restrictions).and_return(success_response)

      expect(Rails.logger).to receive(:info).with(/pre_rollback! succeeded for account #{account.id}/)
      described_class.pre_rollback!
    end

    context 'when the API is rate limited (429)' do
      it 'sleeps for the retry-after value and returns true on eventual success' do
        call_count = 0
        allow(instance).to receive(:update_analytics_restrictions) do
          call_count += 1
          (call_count < 2) ? response_with_headers(code: '429', retry_after: '3') : success_response
        end

        expect(instance).to receive(:sleep).with(3).once
        expect(described_class.pre_rollback!).to be true
      end

      it 'returns false after exhausting MAX_RETRIES' do
        allow(instance).to receive(:update_analytics_restrictions)
          .and_return(response_with_headers(code: '429', retry_after: '2'))

        expect(instance).to receive(:sleep).with(2)
          .exactly(described_class::MAX_RETRIES - 1).times
        expect(Rails.logger).to receive(:error).with(/pre_rollback! failed for account #{account.id}/)
        expect(described_class.pre_rollback!).to be false
      end
    end

    context 'when a network error occurs' do
      it 'returns false after exhausting MAX_RETRIES and logs the error' do
        allow(instance).to receive(:update_analytics_restrictions).and_raise(Errno::ECONNREFUSED)

        expect(instance).to receive(:sleep)
          .with(described_class::RETRY_DELAY_SECONDS)
          .exactly(described_class::MAX_RETRIES - 1).times
        expect(Rails.logger).to receive(:error).with(/pre_rollback! failed for account #{account.id}/)
        expect(described_class.pre_rollback!).to be false
      end
    end
  end

  describe 'HTTP response handling (via .execute!)' do
    let(:http_double) { double('Net::HTTP') }

    before do
      allow(Account.current).to receive(:freddy_insights_feature?).and_return(true)
      allow(Net::HTTP).to receive(:new).and_return(http_double)
      allow(http_double).to receive(:use_ssl=)
      allow(WorkspaceStrategies::Helpers::Analytics).to receive(:fetch)
        .with('client_name').and_return('freshservice')
      allow(WorkspaceStrategies::Helpers::Analytics).to receive(:fetch)
        .with('client_secret').and_return('fake-secret')
    end

    context 'when the response is 200' do
      it 'returns true without sleeping' do
        allow(http_double).to receive(:request).and_return(response_with_headers(code: '200'))

        expect(instance).not_to receive(:sleep)
        expect(described_class.execute!).to be true
      end
    end

    context 'when the response is 429 with a retry-after header' do
      it 'parses retry-after and sleeps for that many seconds between retries' do
        allow(http_double).to receive(:request).and_return(response_with_headers(code: '429', retry_after: '2'))

        expect(instance).to receive(:sleep).with(2)
          .exactly(described_class::MAX_RETRIES - 1).times
        expect(described_class.execute!).to be false
      end
    end

    context 'when the response is 429 without a retry-after header' do
      it 'falls back to the default 429 delay' do
        allow(http_double).to receive(:request).and_return(response_with_headers(code: '429', retry_after: nil))

        expect(instance).to receive(:sleep)
          .with(described_class::RETRY_DELAY_ON_429_SECONDS_DEFAULT)
          .exactly(described_class::MAX_RETRIES - 1).times
        expect(described_class.execute!).to be false
      end
    end

    context 'when the response is 429 with an invalid (zero) retry-after' do
      it 'falls back to the default 429 delay' do
        allow(http_double).to receive(:request).and_return(response_with_headers(code: '429', retry_after: '0'))

        expect(instance).to receive(:sleep)
          .with(described_class::RETRY_DELAY_ON_429_SECONDS_DEFAULT)
          .exactly(described_class::MAX_RETRIES - 1).times
        expect(described_class.execute!).to be false
      end
    end

    context 'when the response is a 5xx error' do
      it 'retries with RETRY_DELAY_SECONDS and returns false after exhausting retries' do
        allow(http_double).to receive(:request)
          .and_return(response_with_headers(code: '500', body: 'server err'))

        expect(instance).to receive(:sleep)
          .with(described_class::RETRY_DELAY_SECONDS)
          .exactly(described_class::MAX_RETRIES - 1).times
        expect(described_class.execute!).to be false
      end
    end
  end
end
