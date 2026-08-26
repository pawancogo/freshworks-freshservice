# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Support::Guests::LocationsController, type: :controller do
  describe '#current_user' do
    before do
      allow(controller).to receive(:set_user_from_token).and_return('mock_user')
      controller.instance_variable_set(:@current_user, 'default_user')
    end

    context 'when referer contains a token' do
      it 'calls set_user_from_token with the token' do
        request.headers['Referer'] = 'http://example.com?token=valid_token'
        expect(controller.current_user).to eq('mock_user')
        expect(controller).to have_received(:set_user_from_token).with('valid_token')
      end
    end

    context 'when referer does not contain a token' do
      it 'calls super to get the user' do
        request.headers['Referer'] = 'http://example.com'
        expect(controller.current_user).to eq('default_user')
        expect(controller).not_to have_received(:set_user_from_token)
      end
    end

    context 'when referer is nil' do
      it 'calls super to get the user' do
        request.headers['Referer'] = nil
        expect(controller.current_user).to eq('default_user')
        expect(controller).not_to have_received(:set_user_from_token)
      end
    end
  end
end
