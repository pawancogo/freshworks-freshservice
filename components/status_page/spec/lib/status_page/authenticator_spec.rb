# frozen_string_literal: true

require_relative '../../spec_helper'
require_relative '../../helpers/status_page/configs_helper.rb'
require Rails.root.to_s.concat('/spec/api/controllers/channel/iam/shared_examples/required_features.rb')

RSpec.describe StatusPage::Authenticator do
  include StatusPage::ConfigsHelper
  include ControllerHelper
  include WorkspacesHelper

  let(:status_page_id) { Faker::Number.number(digits: 8) }
  let(:private_path) { "/api/_/status/pages/#{status_page_id}" }
  let(:public_path) { "/api/v2/status/pages/#{status_page_id}" }
  let(:workspace_path) { "/api/_/status/ws" } # Any path starts with ws will be considered as workspace path and will skip adding the status page host

  describe '#required_features' do
    include_examples 'required_features', nil, %i[status_page]
  end

  describe '#public_api?' do
    it 'returns false when private API' do
      expect(described_class.new(private_path).public_api?).to be_falsey
    end

    it 'returns true when public API' do
      expect(described_class.new(public_path).public_api?).to be_truthy
    end
  end

  before do
    @account.features.status_page.create unless @account.features_included?(:status_page)
    @account.reload
  end

  describe '#build headers' do
    context 'when config is present' do
      let(:sp_config) { save_status_page_config }
      let(:status_page_id) { sp_config.config[:status_pages].first[:id] }

      context 'for private path' do
        it 'generates jwt for user for workspace' do
          user = add_new_user(@account)
          user.make_current
          headers = described_class.new(private_path).build_headers
          token = headers['authorization'].split[1]
          data = JWT.decode(token, StatusPage::STATUS_PAGE_CONFIG[:api_token]).first
          expect(data['iss']).to be_eql('fs-iam-service')
          expect(data['user_id']).to be_eql(user.id.to_s)
          expect(data['account_id']).to be_eql(@account.id.to_s)
          expect(data['user_name']).to be_eql(user.name)
          expect(headers['host']).to be_eql(sp_config.config[:status_pages].first[:domain])
        end

        context 'when path is workspace status pages' do
          it 'does not modify host' do
            user = add_new_user(@account)
            user.make_current
            headers = described_class.new(workspace_path).build_headers
            expect(headers['host']).to be_nil
          end
        end
      end

      context 'for public path' do
        it 'generates jwt for user' do
          user = add_new_user(@account)
          user.make_current
          headers = described_class.new(public_path).build_headers
          token = headers['authorization'].split[1]
          data = JWT.decode(token, StatusPage::STATUS_PAGE_CONFIG[:api_token]).first
          expect(data['iss']).to be_eql('fs-iam-service')
          expect(data['user_id']).to be_eql(user.id.to_s)
          expect(data['account_id']).to be_eql(@account.id.to_s)
          expect(data['user_name']).to be_eql(user.name)
        end

        context 'when path is status pages list' do
          let(:public_path) { '/api/v2/status/pages' }

          it 'does not modify host' do
            user = add_new_user(@account)
            user.make_current
            headers = described_class.new(public_path).build_headers
            expect(headers['host']).to be_nil
          end
        end
      end
    end

    context 'when config is not present' do
      it 'generates jwt for user and returns empty host for account with esm' do
        allow(Config).to receive(:status_page_config).and_return(nil)
        user = add_new_user(@account)
        user.make_current
        headers = described_class.new(private_path).build_headers
        token = headers['authorization'].split[1]
        data = JWT.decode(token, StatusPage::STATUS_PAGE_CONFIG[:api_token]).first
        expect(data['iss']).to be_eql('fs-iam-service')
        expect(data['user_id']).to be_eql(user.id.to_s)
        expect(data['user_name']).to be_eql(user.name)
        expect(headers['host']).to be_nil
      end
    end
  end
end
