# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::VaTestingBaseNotifier, type: :controller do
  let(:account) { Account.current }
  let(:user) { create_dummy_customer }

  before do
    account.make_current
  end

  describe 'constants' do
    it 'defines GCHAT as gchat' do
      expect(described_class::GCHAT).to eq('gchat')
    end

    it 'defines SLACK as slack' do
      expect(described_class::SLACK).to eq('slack')
    end

    it 'defines MS_TEAMS as ms_teams' do
      expect(described_class::MS_TEAMS).to eq('ms_teams')
    end

    it 'defines SUPPORT_PORTAL as support_portal' do
      expect(described_class::SUPPORT_PORTAL).to eq('support_portal')
    end
  end

  describe '#initialize' do
    it 'stores the params' do
      params = { platform: 'gchat', users: [user.id] }
      notifier = described_class.new(params)
      expect(notifier.instance_variable_get(:@params)).to eq(params)
    end
  end

  describe '#send_email' do
    let(:params) do
      { platform: 'gchat', users: [user.id], channel_name: 'test-channel' }
    end

    it 'sends onboarding email for each user via Itil::Notifier' do
      notifier = described_class.new(params)
      allow(notifier).to receive(:subject).and_return('Test Subject')
      allow(notifier).to receive(:scope_name).and_return('gchat')
      expect(Itil::Notifier).to receive(:send_with_sidekiq).with(
        :va_test_user_onboarding_email,
        account,
        hash_including(
          recipient: user.email,
          body: hash_including(platform: 'Google Chat', user_name: user.name, channel_name: 'test-channel')
        )
      )
      notifier.send_email
    end
  end

  describe '#users (protected)' do
    it 'returns users matching the provided ids' do
      params = { platform: 'gchat', users: [user.id] }
      notifier = described_class.new(params)
      expect(notifier.send(:users)).to include(user)
    end

    it 'returns empty when no matching users' do
      params = { platform: 'gchat', users: [-1] }
      notifier = described_class.new(params)
      expect(notifier.send(:users)).to be_empty
    end
  end

  describe '#platform (protected)' do
    it 'returns the platform from params' do
      params = { platform: 'gchat', users: [user.id] }
      notifier = described_class.new(params)
      expect(notifier.send(:platform)).to eq('gchat')
    end
  end

  describe '#channel_name (protected)' do
    it 'returns the channel_name from params' do
      params = { platform: 'gchat', users: [user.id], channel_name: 'my-channel' }
      notifier = described_class.new(params)
      expect(notifier.send(:channel_name)).to eq('my-channel')
    end
  end

  describe '#platform_name' do
    context 'when platform is slack' do
      let(:params) do
        {
          platform: 'slack',
          users: [user.id]
        }
      end

      it 'returns Slack' do
        notifier = described_class.new(params)
        expect(notifier.send(:platform_name)).to eq('Slack')
      end
    end

    context 'when platform is ms_teams' do
      let(:params) do
        {
          platform: 'ms_teams',
          users: [user.id]
        }
      end

      it 'returns Microsoft Teams' do
        notifier = described_class.new(params)
        expect(notifier.send(:platform_name)).to eq('Microsoft Teams')
      end
    end

    context 'when platform is gchat' do
      let(:params) do
        {
          platform: 'gchat',
          users: [user.id]
        }
      end

      it 'returns Google Chat' do
        notifier = described_class.new(params)
        expect(notifier.send(:platform_name)).to eq('Google Chat')
      end
    end

    context 'when platform is gchat with mixed case' do
      let(:params) do
        {
          platform: 'Gchat',
          users: [user.id]
        }
      end

      it 'returns Google Chat' do
        notifier = described_class.new(params)
        expect(notifier.send(:platform_name)).to eq('Google Chat')
      end
    end

    context 'when platform is nil' do
      let(:params) { { platform: nil, users: [user.id] } }

      it 'returns nil' do
        notifier = described_class.new(params)
        expect(notifier.send(:platform_name)).to be_nil
      end
    end

    context 'when platform is unrecognized' do
      let(:params) { { platform: 'whatsapp', users: [user.id] } }

      it 'returns nil' do
        notifier = described_class.new(params)
        expect(notifier.send(:platform_name)).to be_nil
      end
    end

    context 'when platform is support_portal' do
      let(:params) do
        {
          platform: 'support_portal',
          users: [user.id]
        }
      end

      it 'returns Support Portal' do
        notifier = described_class.new(params)
        expect(notifier.send(:platform_name)).to eq('support_portal')
      end
    end
  end

  describe '#body' do
    let(:params) do
      {
        platform: 'support_portal',
        users: [user.id],
        channel_name: 'test-channel'
      }
    end

    it 'includes platform_name in body' do
      notifier = described_class.new(params)
      body = notifier.send(:body, user)

      expect(body[:platform]).to eq('support_portal')
      expect(body[:user_name]).to eq(user.name)
      expect(body[:channel_name]).to eq('test-channel')
    end
  end

  describe '#options' do
    let(:params) do
      {
        platform: 'support_portal',
        users: [user.id]
      }
    end

    it 'builds options hash with body containing platform_name' do
      notifier = described_class.new(params)
      allow(notifier).to receive(:subject).and_return('Test Subject')
      allow(notifier).to receive(:scope_name).and_return('support_portal')

      options = notifier.send(:options, user)

      expect(options[:body][:platform]).to eq('support_portal')
      expect(options[:body][:user_name]).to eq(user.name)
      expect(options[:subject]).to eq('Test Subject')
      expect(options[:scope]).to eq('support_portal')
    end
  end
end
