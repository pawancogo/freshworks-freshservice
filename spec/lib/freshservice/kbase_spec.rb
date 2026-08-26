# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Freshservice::Kbase do
  let(:mock_yaml_data) do
    {
      'support_articles' => {
        'email_configs' => {
          'url' => 'https://support.freshservice-dev.com/a/solutions/articles/email-mailboxes',
          'msp_url' => 'https://msp.support.freshservice-dev.com/a/solutions/articles/email-mailboxes',
          'custom_mailbox' => {
            'gmail' => {
              'url' => 'https://support.freshservice-dev.com/a/solutions/articles/custom-mailbox-gmail',
              'msp_url' => 'https://msp.support.freshservice-dev.com/a/solutions/articles/custom-mailbox-gmail'
            }
          }
        },
        'ola' => {
          'know_more' => {
            'url' => 'https://support.freshservice.com/support/solutions/articles/50000004246-setting-up-ola-policies-for-tasks',
            'msp_url' => 'https://msp.support.freshservice.com/en/support/solutions/articles/50000010751-creating-a-task-ola-policy-in-your-service-desk'
          }
        },
        'sla' => {
          'multiple_info' => {
            'url' => 'https://support.freshservice.com/support/solutions/articles/156462',
            'msp_url' => 'https://msp.support.freshservice.com/en/support/solutions/articles/50000010752-setting-default-business-hours'
          }
        }
      }
    }
  end

  before do
    allow(YAML).to receive(:safe_load).and_return(mock_yaml_data)
    allow(MemcacheKeys).to receive(:fetch).and_wrap_original do |_, _k, &block|
      block.call
    end
    allow(BaseRedis).to receive(:get_key).and_return('1')
    allow(BaseRedis).to receive(:incr_key)
  end

  describe '.fetch_meta' do
    it 'returns the kbase object for a valid key and modifiers' do
      result = described_class.fetch_meta(key: 'email_configs', modifiers: %w[custom_mailbox gmail])
      expect(result).to eq(mock_yaml_data['support_articles']['email_configs']['custom_mailbox']['gmail'])
    end

    it 'raises an error if the key is not found' do
      expect { described_class.fetch_meta(key: 'invalid_key') }.to raise_error(RuntimeError, 'Kbase entry not found for key: invalid_key')
    end

    it 'raises an error if the modifiers do not match' do
      expect { described_class.fetch_meta(key: 'email_configs', modifiers: ['invalid_modifier']) }.to raise_error(RuntimeError, 'Kbase entry not found for key: email_configs with modifiers: ["invalid_modifier"]')
    end
  end

  describe '.fetch_link' do
    it 'returns the URL for the current account mode' do
      allow(Account).to receive_message_chain(:current, :mode).and_return('msp')
      result = described_class.fetch_link(key: 'email_configs', modifiers: %w[custom_mailbox gmail])
      expect(result).to eq('https://msp.support.freshservice-dev.com/a/solutions/articles/custom-mailbox-gmail')
    end

    it 'falls back to the default URL if mode-specific URL is not found' do
      allow(Account).to receive_message_chain(:current, :mode).and_return('unknown_mode')
      result = described_class.fetch_link(key: 'email_configs', modifiers: %w[custom_mailbox gmail])
      expect(result).to eq('https://support.freshservice-dev.com/a/solutions/articles/custom-mailbox-gmail')
    end

    it 'falls back to the default URL if mode is nil' do
      allow(Account).to receive(:current).and_return(nil)
      result = described_class.fetch_link(key: 'email_configs', modifiers: %w[custom_mailbox gmail])
      expect(result).to eq('https://support.freshservice-dev.com/a/solutions/articles/custom-mailbox-gmail')
    end
  end

  describe '.clear_cache' do
    it 'increments the Redis cache version key' do
      expect(BaseRedis).to receive(:incr_key).with(Redis::RedisKeys::FRESHSERVICE_KBASE_HELPER_VERSION)

      described_class.clear_cache
    end
  end

  describe 'redis cache version memoized by request store' do
    it 'calls redis at most once per request cycle' do
      expect(BaseRedis).to receive(:get_key).once.and_return('1')
      2.times { described_class.send(:cache_version) }
    end
  end

  # [TC-61744316]: Verify the article link in SLA policy page for Global/Local setting in MSP version
  describe 'SLA Policy OLA Article Link in MSP Version' do
    context 'when accessing SLA policies in MSP mode' do
      before do
        allow(Account).to receive_message_chain(:current, :mode).and_return('msp')
      end

      describe 'OLA article link for Global/Local settings' do
        it 'returns the correct MSP URL for OLA know_more link' do
          result = described_class.fetch_link(key: 'ola', modifiers: ['know_more'])

          expect(result).to eq('https://msp.support.freshservice.com/en/support/solutions/articles/50000010751-creating-a-task-ola-policy-in-your-service-desk')
        end

        it 'verifies the article link matches the expected MSP URL' do
          expected_url = 'https://msp.support.freshservice.com/en/support/solutions/articles/50000010751-creating-a-task-ola-policy-in-your-service-desk'
          actual_url = described_class.fetch_link(key: 'ola', modifiers: ['know_more'])

          expect(actual_url).to match(%r{^https://msp\.support\.freshservice\.com})
          expect(actual_url).to include('50000010751')
          expect(actual_url).to include('creating-a-task-ola-policy-in-your-service-desk')
          expect(actual_url).to eq(expected_url)
        end

        it 'returns the OLA meta data for MSP mode' do
          result = described_class.fetch_meta(key: 'ola', modifiers: ['know_more'])

          expect(result).to be_a(Hash)
          expect(result).to have_key('url')
          expect(result).to have_key('msp_url')
          expect(result['msp_url']).to eq('https://msp.support.freshservice.com/en/support/solutions/articles/50000010751-creating-a-task-ola-policy-in-your-service-desk')
        end

        it 'ensures article content is accessible and relevant to SLA policies' do
          url = described_class.fetch_link(key: 'ola', modifiers: ['know_more'])

          # Verify URL structure indicates it's for task OLA policy
          expect(url).to include('creating-a-task-ola-policy')
          expect(url).to include('service-desk')

          # Verify it's the MSP support domain
          expect(url).to start_with('https://msp.support.freshservice.com')

          # Verify it has the correct article ID
          expect(url).to include('50000010751')
        end
      end

      describe 'SLA multiple_info article link for Global/Local settings' do
        it 'returns the correct MSP URL for SLA multiple_info link' do
          result = described_class.fetch_link(key: 'sla', modifiers: ['multiple_info'])

          expect(result).to eq('https://msp.support.freshservice.com/en/support/solutions/articles/50000010752-setting-default-business-hours')
        end
      end
    end

    context 'when accessing SLA policies in non-MSP mode' do
      before do
        allow(Account).to receive_message_chain(:current, :mode).and_return('itsm')
      end

      it 'returns the default URL for OLA know_more link in non-MSP mode' do
        result = described_class.fetch_link(key: 'ola', modifiers: ['know_more'])

        expect(result).to eq('https://support.freshservice.com/support/solutions/articles/50000004246-setting-up-ola-policies-for-tasks')
      end

      it 'does not return MSP URL when not in MSP mode' do
        result = described_class.fetch_link(key: 'ola', modifiers: ['know_more'])

        expect(result).not_to include('msp.support.freshservice.com')
        expect(result).to start_with('https://support.freshservice.com')
      end
    end

    context 'when account mode is nil' do
      before do
        allow(Account).to receive(:current).and_return(nil)
      end

      it 'falls back to default URL when account is nil' do
        result = described_class.fetch_link(key: 'ola', modifiers: ['know_more'])

        expect(result).to eq('https://support.freshservice.com/support/solutions/articles/50000004246-setting-up-ola-policies-for-tasks')
      end
    end

    context 'error handling for SLA policy article links' do
      it 'raises error when OLA key is not found' do
        expect { described_class.fetch_meta(key: 'invalid_ola_key') }.to raise_error(RuntimeError, 'Kbase entry not found for key: invalid_ola_key')
      end

      it 'raises error when know_more modifier is invalid' do
        expect { described_class.fetch_meta(key: 'ola', modifiers: ['invalid_modifier']) }.to raise_error(RuntimeError, 'Kbase entry not found for key: ola with modifiers: ["invalid_modifier"]')
      end
    end
  end
end
