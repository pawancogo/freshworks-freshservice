# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe StatusPage::Migrations::AccountCreateService, type: :serviceobject do
  let(:organisation_domain) { "#{Faker::Lorem.word}.myfreshworks.dev" }
  let(:fst_account_id) { Faker::Number.number(digits: 8).to_i }
  let(:params) do
    {
      fst_account_id: fst_account_id,
      user_email: Faker::Internet.email,
      user_name: Faker::Name.name,
      account_name: Faker::Company.name,
      org_domain: organisation_domain
    }
  end
  let(:domain) { "#{Faker::Internet.domain_word}.#{AppConfig[:base_domain][Rails.env]}" }
  subject { described_class.new(params) }

  describe '#call' do
    # CI often runs as a non-global pod: DomainGenerator#domain then uses connect_main_pod instead of
    # generate_helpdesk_url, so stubs on generate_helpdesk_url are bypassed and signup validations flake.
    before do
      # Signup validates assigned agent roles against User#check_for_agent_role_validity; a leaked
      # User.current from the suite (without :manage_account) makes save! RecordInvalid.
      User.reset_current
      allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(false)
      allow(Sharding).to receive(:select_latest_shard).and_yield
    end

    let(:access_token) { Random.hex }
    let(:query_params) { {} }
    let(:default_policy_response) do
      {
        'modules' => [
          { 'type' => 'PASSWORD', 'enabled' => true },
          { 'type' => 'GOOGLE', 'enabled' => true },
          { 'type' => 'MAGICLINK', 'enabled' => false },
          { 'type' => 'SSO', 'enabled' => false }
        ]
      }
    end

    after do
      User.reset_current
      @account.make_current
    end

    before do
      User.reset_current
      @account.make_current
    end

    context 'when signup is successful' do
      before do
        allow(DomainGenerator).to receive(:generate_helpdesk_url).and_return({ domain: domain })
        allow_any_instance_of(Account).to receive(:organisation_domain).and_return(organisation_domain)
        allow(Freshid::V2::Auth).to receive(:refresh_client_access_token).and_return(double(credentials: double(access_token: access_token, expires_in: 3600)))
        allow(HTTParty).to receive(:get).with("https://#{organisation_domain}/api/v2/authentications", headers: { 'Authorization' => "Bearer #{access_token}" }, query: query_params).and_return(double(parsed_response: default_policy_response))
      end

      it 'creates an account and returns account id' do
        created_account_id = subject.call
        expect(created_account_id).to eq(Account.last.id)
      end

      context 'when suggested domain is available' do
        it 'creates an account with suggested domain' do
          created_account_id = subject.call
          created_account = Account.find(created_account_id)
          expect(created_account.full_domain).to eq(domain)
        end
      end
    end

    context 'when suggested domain is not available' do
      before do
        allow(DomainGenerator).to receive(:generate_helpdesk_url).and_return({})
      end

      it 'logs the error' do
        expect(Rails.logger).to receive(:error).with(/#{StatusPage::Migrations::Constants::LOG_ERROR} #{described_class.name} - Failed for FST account ID: #{fst_account_id} due to Domain generation failure/)
        subject.call
      end
    end

    context 'when signup fails' do
      before do
        allow_any_instance_of(Signup).to receive(:save!).and_raise(StandardError.new('Error'))
      end

      it 'logs the error' do
        expect(Rails.logger).to receive(:error).with(/#{StatusPage::Migrations::Constants::LOG_ERROR} #{described_class.name} - Failed for FST account ID: #{fst_account_id} due to Error/)
        subject.call
      end
    end
  end
end
