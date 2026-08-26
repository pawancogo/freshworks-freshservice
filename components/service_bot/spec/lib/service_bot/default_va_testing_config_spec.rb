# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::DefaultVaTestingConfig, type: :service do
  let(:default_config) do
    {
      testing_mode: true,
      testing_group: { start_date: nil }
    }.with_indifferent_access
  end

  let(:config) { { testing_group: { additional_key: 'value' } } }
  let(:platform) { :slack }
  let(:service) { described_class.new(platform, config) }

  describe '#call' do
    context 'when platform is slack' do
      let(:platform) { :slack }
      it 'merges default config with start_date and existing config' do
        result = service.call
        expect(result[:testing_mode]).to be true
        expect(result[:testing_group][:start_date]).to be_within(1.second).of(Time.now.utc)
      end
    end

    context 'when platform is gchat' do
      let(:platform) { :gchat }

      it 'merges default config with start_date and existing config' do
        result = service.call
        expect(result[:testing_mode]).to be true
        expect(result[:testing_group][:start_date]).to be_within(1.second).of(Time.now.utc)
        expect(result[:testing_group][:additional_key]).to eq('value')
      end

      it 'returns a hash with indifferent access' do
        result = service.call
        expect(result).to be_a(ActiveSupport::HashWithIndifferentAccess)
      end
    end

    context 'when platform is ms_teams' do
      let(:platform) { :ms_teams }
      it 'merges default config inside :inputs key' do
        result = service.call
        expect(result[:inputs][:testing_mode]).to be true
        expect(result[:inputs][:testing_group][:start_date]).to be_within(1.second).of(Time.now.utc)
      end
    end

    context 'when platform is portal' do
      let(:platform) { :support_portal }
      it 'merges default config with testing_mode and testing_group' do
        result = service.call
        expect(result[:testing_mode]).to be true
        expect(result[:testing_group][:start_date]).to be_within(1.second).of(Time.now.utc)
        expect(result[:testing_group][:users]).to be_an(Array)
      end
    end

    context 'when platform is unsupported' do
      let(:platform) { :unknown }
      it 'returns nil' do
        expect(service.call).to be_nil
      end
    end
  end

  describe '#default_config_with_start_date' do
    it 'adds the current UTC time to the start_date' do
      result = service.send(:default_config_with_start_date)
      expect(result[:testing_group][:start_date]).to be_within(1.second).of(Time.now.utc)
    end
  end

  describe '#default_portal_config' do
    context 'when User.current is present' do
      let(:current_user) { instance_double(User, id: 123) }

      before do
        allow(User).to receive(:current).and_return(current_user)
      end

      it 'adds the current user id and start_date to testing_group' do
        result = service.send(:default_portal_config)
        expect(result[:testing_mode]).to be true
        expect(result[:testing_group][:start_date]).to be_within(1.second).of(Time.now.utc)
        expect(result[:testing_group][:users]).to eq([123])
      end
    end

    context 'when User.current is nil' do
      before do
        allow(User).to receive(:current).and_return(nil)
      end

      it 'sets users array containing nil and assigns start_date' do
        result = service.send(:default_portal_config)
        expect(result[:testing_group][:start_date]).to be_within(1.second).of(Time.now.utc)
        expect(result[:testing_group][:users]).to eq([nil])
      end
    end
  end

  describe '#default_portal_config' do
    context 'when User.current is present' do
      let(:current_user) { instance_double(User, id: 123) }

      before do
        allow(User).to receive(:current).and_return(current_user)
      end

      it 'adds the current user id and start_date to testing_group' do
        result = service.send(:default_portal_config)
        expect(result[:testing_mode]).to be true
        expect(result[:testing_group][:start_date]).to be_within(1.second).of(Time.now.utc)
        expect(result[:testing_group][:users]).to eq([123])
      end
    end

    context 'when User.current is nil' do
      before do
        allow(User).to receive(:current).and_return(nil)
      end

      it 'sets users array containing nil and assigns start_date' do
        result = service.send(:default_portal_config)
        expect(result[:testing_group][:start_date]).to be_within(1.second).of(Time.now.utc)
        expect(result[:testing_group][:users]).to eq([nil])
      end
    end
  end
end
