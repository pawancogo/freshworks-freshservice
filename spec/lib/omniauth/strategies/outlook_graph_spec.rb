# frozen_string_literal: true
require 'spec_helper'

describe OmniAuth::Strategies::Outlook do
  let(:app) { ->() { [200, {}, ["OK"]] } }
  subject(:strategy) { described_class.new(app, 'CLIENT_ID', 'CLIENT_SECRET') }

  describe '#authorize_params' do
    let(:reply_email) { Faker::Internet.email }

    let(:base_params) do
      {
        'reply_email' => reply_email,
        'path' => '/admin/email_configs/new'
      }
    end

    let(:mock_request) do
      instance_double('ActionDispatch::Request',
                      params: request_params,
                      referer: "#{AppConfig[:integrations_url][Rails.env]}/admin/email_configs/new")
    end

    before do
      allow(strategy).to receive(:request).and_return(mock_request)
      allow(strategy).to receive(:session).and_return({})
    end

    context "when scope is 'incoming_and_outgoing'" do
      let(:request_params) { base_params.merge('scope' => 'incoming_and_outgoing', 'connection_type' => 'ms-graph') }

      it 'includes full MS Graph scopes (read & write)' do
        params = strategy.authorize_params

        (OmniAuth::Strategies::Outlook::MS_GRAPH_SCOPE +
          OmniAuth::Strategies::Outlook::MS_GRAPH_MAIL_SEND_SCOPE +
          OmniAuth::Strategies::Outlook::MS_GRAPH_MAIL_RECEIVE_SCOPE +
          OmniAuth::Strategies::Outlook::MS_GRAPH_MAIL_EDIT_SCOPE).each do |scope|
          expect(params[:scope]).to include(scope)
        end
      end
    end

    context "when scope is 'outgoing_only'" do
      let(:request_params) { base_params.merge('scope' => 'outgoing_only', 'connection_type' => 'ms-graph') }

      it 'includes only MS Graph read scopes' do
        params = strategy.authorize_params
        (OmniAuth::Strategies::Outlook::MS_GRAPH_SCOPE +
          OmniAuth::Strategies::Outlook::MS_GRAPH_MAIL_SEND_SCOPE).each do |scope|
          expect(params[:scope]).to include(scope)
        end
      end
    end

    context "when scope is 'incoming_and_outgoing' in non graph" do
      let(:request_params) { base_params.merge('scope' => 'incoming_and_outgoing') }

      it 'includes (read & write)' do
        params = strategy.authorize_params
        expect(params[:scope]).to eq(OmniAuth::Strategies::Outlook::IMAP_AND_SMTP_SCOPE)
      end
    end

    context "when scope is 'outgoing_only' in non graph" do
      let(:request_params) { base_params.merge('scope' => 'outgoing_only') }

      it 'includes only read scopes' do
        params = strategy.authorize_params
        expect(params[:scope]).to eq(OmniAuth::Strategies::Outlook::SMTP_SCOPE)
      end
    end
  end
end
