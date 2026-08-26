# frozen_string_literal: true

require_relative '../../../../../spec_helper'

RSpec.describe Communication::Channels::Zoom::OauthUrlGenerator do

  let(:params) do
    {
      request_id: 'test',
      host: @account.host,
      redirect_url: 'https://example.com'
    }
  end

  describe '#call' do
    before do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(:true)
      allow_any_instance_of(Rails.env.class).to receive(:development?).and_return(true)
      allow_any_instance_of(IntegrationServices::Services::Freshchannel::InstallTokenGenerator).to receive(:call).and_return('some random token')
      @portal = @account.main_portal
      @account.make_current
      User.first.make_current
    end

    it 'redirect url should include state, client_id and redirect_uri' do
      url = described_class.new(**params).call
      expect(url).to include('state=some random token')
      expect(url).to include("client_id=#{SERVICE_BOT_CONFIG[:zoom][:app_id]}")
      expect(url).to include("redirect_uri=#{"#{SERVICE_BOT_CONFIG[:zoom][:host]}#{Communication::ZoomConstants::ENDPOINTS[:collab_callback]}"}")
    end

    it 'without redirect url should not include redirect_url query params' do
      oauth_url_generator = described_class.new(
        request_id: 'test',
        host: @account.host,
        redirect_url: nil
      )
      expect(oauth_url_generator.send(:call).include?('?redirect_url=')).to be false
    end
  end
end
