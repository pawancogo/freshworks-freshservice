# frozen_string_literal: true
require 'spec_helper'

module Csat
  describe TenantWorker, type: :worker do

    setup :activate_authlogic

    it { is_expected.to be_retryable 2 }

    it { is_expected.to be_processed_in :survey_sync }

    it 'should create tenant account in survey serv' do
      allow_any_instance_of(Proxy).to receive(:call).and_return(Struct.new(:status).new(201))
      expect(SidekiqWorker).to receive(:enqueue).with(Csat::FixtureWorker, hash_including({ workspace_id: WorkspaceStrategies::Helpers::SurveyHelper.fetch('seed_workspace_id') }))
      response = TenantWorker.new.perform({ action: :account_create, account_id: @account.id, org_id: Faker::Number.number(digits: 18) })
      expect(response).to eql({success: true})
    end

    it 'should create tenant account in survey serv and not seed data' do
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      allow_any_instance_of(Proxy).to receive(:call).and_return(Struct.new(:status).new(201))
      response = TenantWorker.new.perform({ action: :account_create, account_id: @account.id, org_id: Faker::Number.number(digits: 18) })
      expect(response).to eql({success: true})
    end

    it 'should not create tenant account with organisation in survey serv - failure' do
      freshid_account_id = Faker::Number.number(digits: 18)
      organisation = Organisation.create(name: Faker::Lorem.word, msp_org: true, org_uid: Faker::Number.number(digits: 18))
      OrgAccount.create(account_id: @account.id, org_id: organisation.id, freshid_account_id: freshid_account_id)
      allow_any_instance_of(Proxy).to receive(:call).and_return(proxy_obj(status: 400, body: {}))
      TenantWorker.new.perform({ action: :account_create, account_id: @account.id })
    rescue => e
      expect(e.message).to be_eql("Tenant creation failed for Account: #{current_account.id}, organisation_id: #{current_account.organisation.id}, status: 400, body: {}")
    ensure
      organisation.destroy
      @account.clear_organisation_from_cache
    end

    it 'should not create tenant account in survey serv - exception' do
      allow_any_instance_of(Proxy).to receive(:call).and_return(proxy_obj(status: 500))
      TenantWorker.new.perform({ action: :account_create, account_id: @account.id })
    rescue => e
      expect(e.message).to be_eql("Tenant creation failed for Account: #{current_account.id}, organisation_id: #{current_account.organisation&.id}, status: 500, body: ")
    end

    it 'should delete tenant account in survey serv' do
      allow_any_instance_of(Proxy).to receive(:call).and_return(Struct.new(:status).new(202))
      response = TenantWorker.new.perform({ action: :account_delete, account_id: @account.id })
      expect(response).to eql({success: true})
    end

    it 'should delete tenant account in survey serv if current account is not set' do
      allow(Account).to receive(:current).and_return(nil)
      allow_any_instance_of(Proxy).to receive(:call).and_return(Struct.new(:status).new(202))
      response = TenantWorker.new.perform({ action: :account_delete, account_id: @account.id })
      expect(response).to eql({success: true})
    end

    it 'should not delete tenant account in survey serv - failure' do
      allow_any_instance_of(Proxy).to receive(:call).and_return(proxy_obj(status: 400, body: {}))
      response = TenantWorker.new.perform({ action: :account_delete, account_id: @account.id })
      expect(response).to eql({success: false})
    end

    it 'should delete user session in survey serv' do
      allow_any_instance_of(Proxy).to receive(:call).and_return(Struct.new(:status).new(200))
      response = TenantWorker.new.perform({ action: :delete_user_session, account_id: @account.id, user_id: @agent.id })
      expect(response).not_to be_nil
    end

    it 'should not delete user session in survey serv when exception is raised' do
      allow_any_instance_of(Proxy).to receive(:call).and_return(proxy_obj(status: 500))
      TenantWorker.new.perform({ action: :delete_user_session, account_id: @account.id, user_id: @agent.id })
    rescue => e
      expect(e.message).to be_eql('service_unavailable')
    end

    context '#account_domain_update' do
      it 'should not update tenant account in survey serv - when tenant is not created' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(proxy_obj(status: 400, body: {}))
        response = TenantWorker.new.perform({ action: :account_domain_update, account_id: @account.id })
        expect(response).to eql({success: false})
      end

      it 'should update tenant account in survey serv - when tenant is created' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(proxy_obj(status: 200, body: {}))
        response = TenantWorker.new.perform({ action: :account_domain_update, account_id: @account.id })
        expect(response).to eql({success: true})
      end

      it 'should verify tenant update - fails' do
        allow_any_instance_of(Proxy).to receive(:call) do |_instance|
          @call_count ||= 0
          @call_count += 1
          status = (@call_count == 2) ? 400 : 200
          proxy_obj(status: status, body: {})
        end
        response = TenantWorker.new.perform({ action: :account_domain_update, account_id: @account.id })
        expect(response).to eql({success: false})
      end
    end

    context '#org_transfer' do
      let(:old_organisation) { Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Number.number(digits: 18)) }

      before do
        OrgAccount.create(account_id: @account.id, org_id: old_organisation.id) if @account.organisation.nil?
        @account.clear_organisation_from_cache
      end

      it 'should not transfer organisation in survey serv - when transfer fails' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(proxy_obj(status: 400, body: {}))
        response = TenantWorker.new.perform({ action: :org_transfer, account_id: @account.id, org_id: old_organisation.id })
        expect(response).to eql({success: false})
      end

      it 'should transfer organisation in survey serv - when transfer succeeds' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(proxy_obj(status: 200, body: {}))
        response = TenantWorker.new.perform({ action: :org_transfer, account_id: @account.id, org_id: old_organisation.id })
        expect(response).to eql({success: true})
      end

      it 'should handle org transfer with non-200 status code' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(proxy_obj(status: 500, body: { error: 'Internal Server Error' }))
        TenantWorker.new.perform({ action: :org_transfer, account_id: @account.id, org_id: old_organisation.id })
      rescue => e
        expect(e.message).to be_eql('service_unavailable')
      end

      it 'should handle org transfer when new organisation is nil' do
        allow_any_instance_of(Account).to receive(:organisation).and_return(nil)
        allow_any_instance_of(Proxy).to receive(:call).and_return(proxy_obj(status: 200, body: {}))
        response = TenantWorker.new.perform({ action: :org_transfer, account_id: @account.id, org_id: old_organisation.id })
        expect(response).to eql({success: true})
      end
    end

    private

    def proxy_obj(status: , body: nil)
      Faraday::Response.new(status: status, body: body)
    end
  end
end
