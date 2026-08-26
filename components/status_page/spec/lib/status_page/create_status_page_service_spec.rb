# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe StatusPage::CreateStatusPageService do
  include WorkspacesHelper

  before do
    allow_any_instance_of(Account).to receive(:organisation_from_cache).and_return(Organisation.new(org_uid: Faker::Number.number(digits: 6), domain: Faker::Internet.domain_name, name: Faker::Company.name))
  end

  describe '#perform' do
    context 'with ESM feature' do

      let(:primary_ws) { Workspace.primary_workspace }

      it 'should create status page config without flags' do
        response_data = status_page_response_data
        params = status_page_request_body[:status_page]
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(response_data)
        allow_any_instance_of(described_class).to receive(:status_page_temp_flags).and_return(nil)
        described_class.new(primary_workspace, params).perform
        parsed_response = JSON.parse(response_data.body)
        config = Config.status_page_config(primary_workspace)
        expect(config[:status_pages][0][:id]).to eq(parsed_response['status_page']['id'])
        expect(config[:status_pages][0][:name]).to eq(parsed_response['status_page']['name'])
        expect(config[:status_pages][0][:domain]).to eq(parsed_response['status_page']['domain'])
      ensure
        Config.destroy_status_page!
      end

      it 'should create status page config with flags' do
        response_data = status_page_response_data
        params = status_page_request_body[:status_page]
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(response_data)
        allow_any_instance_of(described_class).to receive(:status_page_temp_flags).and_return({ status_page_flags: true })
        described_class.new(primary_workspace, params).perform
        parsed_response = JSON.parse(response_data.body)
        config = Config.status_page_config(primary_workspace)
        expect(config[:status_pages][0][:id]).to eq(parsed_response['status_page']['id'])
        expect(config[:status_pages][0][:name]).to eq(parsed_response['status_page']['name'])
        expect(config[:status_pages][0][:domain]).to eq(parsed_response['status_page']['domain'])
      ensure
        Config.destroy_status_page!
      end

      it 'should create status page config when a status page already exists' do
        save_status_page_config
        existing_config = Config.status_page_config(primary_workspace)
        parsed_response_data = JSON.parse(status_page_response_data.body)
        parsed_response_data['status_page']['account']['id'] = existing_config[:account_id]
        params = status_page_request_body[:status_page]
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(OpenStruct.new.tap { |hash| hash.body = parsed_response_data.to_json })
        described_class.new(primary_workspace, params).perform
        expect(existing_config[:status_pages][1][:id]).to eq(parsed_response_data['status_page']['id'])
        expect(existing_config[:status_pages][1][:name]).to eq(parsed_response_data['status_page']['name'])
        expect(existing_config[:status_pages][1][:domain]).to eq(parsed_response_data['status_page']['domain'])
      ensure
        Config.destroy_status_page!
      end
    end
  end

  describe '#account_params' do
    it 'includes freshid_account_id in the payload' do
      expect(described_class.new(Account.current, {}).send(:account_params)).to have_key(:freshid_account_id)
    end

    it 'includes email_config in the payload' do
      payload = described_class.new(Account.current, {}).send(:payload)
      expect(payload).to have_key(:email_config)
      primary_email_config = Workspace.primary_workspace.primary_email_config
      expect(payload[:email_config]).to eq({
                                             id: primary_email_config.id,
                                             reply_email: primary_email_config.reply_email,
                                             custom_mailbox: !!primary_email_config.custom_mailbox,
                                             primary_role: primary_email_config.primary_role
                                           })
    end
  end

  describe '#payload' do
    it 'includes organisation details in the payload' do
      expect(described_class.new(Account.current, {}).send(:payload)).to have_key(:organisation)
    end
  end
end
