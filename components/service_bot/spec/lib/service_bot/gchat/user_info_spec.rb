# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::UserInfo, type: :unit do
  let(:params) { { user_email: 'agent@example.com', channel_type: 'GCHAT' } }
  let(:service) { described_class.new(params: params) }
  let(:channel_user_instance) { instance_double(ServiceBot::Actions::ChannelUser) }

  before do
    allow(ServiceBot::Actions::ChannelUser).to receive(:new).with(params: params).and_return(channel_user_instance)
  end

  describe '#initialize' do
    it 'stores the params' do
      expect(service.instance_variable_get(:@params)).to eq(params)
    end
  end

  describe '#call' do
    context 'when channel returns a valid gchat user response' do
      let(:user_response) do
        {
          data: {
            item: {
              realms: {
                gchat: {
                  profile_image_url: 'https://lh3.googleusercontent.com/a/photo',
                  realm_user_id: '123456789'
                }
              }
            }
          }
        }
      end

      before { allow(channel_user_instance).to receive(:call).and_return(user_response) }

      it 'returns user_image and user_handle' do
        result = service.call
        expect(result[:user_image]).to eq('https://lh3.googleusercontent.com/a/photo')
        expect(result[:user_handle]).to eq('<users/123456789>')
      end
    end

    context 'when channel returns a response with string keys' do
      let(:user_response) do
        {
          'data' => {
            'item' => {
              'realms' => {
                'gchat' => {
                  'profile_image_url' => 'https://example.com/photo.jpg',
                  'realm_user_id' => 'user_abc'
                }
              }
            }
          }
        }
      end

      before { allow(channel_user_instance).to receive(:call).and_return(user_response) }

      it 'handles string keys via with_indifferent_access' do
        result = service.call
        expect(result[:user_image]).to eq('https://example.com/photo.jpg')
        expect(result[:user_handle]).to eq('<users/user_abc>')
      end
    end

    context 'when channel returns blank response' do
      before { allow(channel_user_instance).to receive(:call).and_return(nil) }

      it 'returns empty hash' do
        expect(service.call).to eq({})
      end
    end

    context 'when channel returns empty hash' do
      before { allow(channel_user_instance).to receive(:call).and_return({}) }

      it 'returns empty hash' do
        expect(service.call).to eq({})
      end
    end

    context 'when gchat realm data is missing from response' do
      let(:user_response) do
        { data: { item: { realms: {} } } }
      end

      before { allow(channel_user_instance).to receive(:call).and_return(user_response) }

      it 'returns empty hash' do
        expect(service.call).to eq({})
      end
    end

    context 'when realms key is absent' do
      let(:user_response) do
        { data: { item: {} } }
      end

      before { allow(channel_user_instance).to receive(:call).and_return(user_response) }

      it 'returns empty hash' do
        expect(service.call).to eq({})
      end
    end

    context 'when gchat user has nil profile_image_url' do
      let(:user_response) do
        {
          data: {
            item: {
              realms: {
                gchat: {
                  profile_image_url: nil,
                  realm_user_id: '999'
                }
              }
            }
          }
        }
      end

      before { allow(channel_user_instance).to receive(:call).and_return(user_response) }

      it 'returns nil user_image and formatted user_handle' do
        result = service.call
        expect(result[:user_image]).to be_nil
        expect(result[:user_handle]).to eq('<users/999>')
      end
    end
  end

  describe '#get_user_info_from_channel (private)' do
    it 'delegates to ChannelUser with the stored params' do
      allow(channel_user_instance).to receive(:call).and_return({})
      expect(ServiceBot::Actions::ChannelUser).to receive(:new).with(params: params).and_return(channel_user_instance)
      service.send(:get_user_info_from_channel)
    end
  end

  describe '#build_response (private)' do
    it 'extracts user_image and user_handle from gchat realm data' do
      user_response = {
        data: { item: { realms: { gchat: { profile_image_url: 'https://img.url', realm_user_id: 'uid_42' } } } }
      }
      result = service.send(:build_response, user_response)
      expect(result).to eq(user_image: 'https://img.url', user_handle: '<users/uid_42>')
    end

    it 'returns empty hash when gchat key is nil' do
      user_response = { data: { item: { realms: { gchat: nil } } } }
      expect(service.send(:build_response, user_response)).to eq({})
    end
  end
end
