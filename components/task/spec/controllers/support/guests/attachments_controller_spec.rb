# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Support::Guests::AttachmentsController, type: :controller do
  describe 'skip_before_action :ensure_proper_fd_domain' do
    before { @routes = Task::Engine.routes }

    it 'skips ensure_proper_fd_domain so attachment upload works from Alternate Service Desk URL' do
      allow(controller).to receive(:decode_jwt_token).and_return(true)
      allow(controller).to receive(:ensure_proper_fd_domain)
      request.env['HTTP_REFERER'] = 'https://alternate.example.com/support/guests/journeys?token=valid_token'
      post :create, params: { attachment: {} }
      expect(controller).not_to have_received(:ensure_proper_fd_domain),
        'Guest attachments must skip ensure_proper_fd_domain so uploads work when portal is opened from Alternate Service Desk URL'
    end
  end

  describe '#validate_token' do
    before do
      allow(controller).to receive(:render_error_and_return)
      allow(controller).to receive(:decode_jwt_token).and_return(true)
    end

    context 'when token is present and valid' do
      it 'does not call render_error_and_return' do
        request.headers['Referer'] = 'http://example.com?token=valid_token'
        controller.validate_token
        expect(controller).not_to have_received(:render_error_and_return)
      end
    end

    context 'when token is blank' do
      it 'calls render_error_and_return' do
        request.headers['Referer'] = nil
        controller.validate_token
        expect(controller).to have_received(:render_error_and_return)
      end
    end

    context 'when token is invalid' do
      it 'calls render_error_and_return' do
        request.headers['Referer'] = 'http://example.com?token=invalid_token'
        allow(controller).to receive(:decode_jwt_token).and_return(false)
        controller.validate_token
        expect(controller).to have_received(:render_error_and_return)
      end
    end
  end
end
