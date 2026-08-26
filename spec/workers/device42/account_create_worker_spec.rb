# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Device42::AccountCreateWorker, type: :worker do
  let(:worker) { described_class.new }
  let(:onboard_tenant_route) { Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:onboard_tenant] }
  let(:args) { { account_id: @account.id, current_user_id: 1 } }

  before do
    @account.make_current
  end

  context 'when API call succeeds TC-61804203' do
    let(:api_response) { { 'status' => 'ok' } }
    let(:api_client) { double('ApiClientService') }

    before do
      allow(Itam::Utils::ApiClientService).to receive(:new).and_return(api_client)
      allow(api_client).to receive(:post).and_return(api_response)
      allow(Rails.logger).to receive(:info)
    end

    it 'logs the incoming args' do
      worker.perform(args)
      expect(Rails.logger).to have_received(:info).with("ItimService AccountCreateWorker:: #{args.inspect}")
    end

    it 'calls ApiClientService#post with onboard_tenant route and payload' do
      worker.perform(args)
      expect(api_client).to have_received(:post).with(
        { tenant_name: @account.full_domain, account_id: @account.id }.to_json,
        onboard_tenant_route
      )
    end

    context 'when sandbox_account is true in args' do
      let(:source_id) { 99_999 }
      let(:args) { { account_id: @account.id, current_user_id: 1, sandbox_account: true, source_account_id: source_id } }

      it 'includes parent_account_id from source_account_id in payload' do
        worker.perform(args)
        expect(api_client).to have_received(:post).with(
          { tenant_name: @account.full_domain, account_id: @account.id, parent_account_id: source_id }.to_json,
          onboard_tenant_route
        )
      end
    end
  end

  context 'when API call raises an exception' do
    let(:api_client) { double('ApiClientService') }
    let(:exception) { StandardError.new('API failed') }

    before do
      allow(Itam::Utils::ApiClientService).to receive(:new).and_return(api_client)
      allow(api_client).to receive(:post).and_raise(exception)
      allow(Rails.logger).to receive(:info)
      allow(Rails.logger).to receive(:error)
      allow(NewRelic::Agent).to receive(:notice_error)
    end

    it 'logs the error message' do
      begin
        worker.perform(args)
      rescue StandardError
        # expected re-raise
      end
      expect(Rails.logger).to have_received(:error).with(
        "Error while D42 Account Create | Message: #{exception.inspect}"
      )
    end

    it 'notifies NewRelic with the exception and description' do
      begin
        worker.perform(args)
      rescue StandardError
        # expected re-raise
      end
      expect(NewRelic::Agent).to have_received(:notice_error).with(
        exception,
        { description: 'Error occoured in D42 AccountCreateWorker' }
      )
    end

    it 're-raises the exception' do
      expect { worker.perform(args) }.to raise_error(StandardError, 'API failed')
    end
  end

  describe '#payload sandbox_account condition' do
    let(:api_client) { double('ApiClientService') }
    let(:api_response) { { 'status' => 'ok' } }

    before do
      allow(Itam::Utils::ApiClientService).to receive(:new).and_return(api_client)
      allow(api_client).to receive(:post).and_return(api_response)
      allow(Rails.logger).to receive(:info)
    end

    context 'when sandbox_account is true' do
      let(:source_id) { 99_999 }
      let(:args) { { account_id: @account.id, current_user_id: 1, sandbox_account: true, source_account_id: source_id } }

      it 'includes parent_account_id from source_account_id in payload' do
        worker.perform(args)
        expect(api_client).to have_received(:post).with(
          { tenant_name: @account.full_domain, account_id: @account.id, parent_account_id: source_id }.to_json,
          onboard_tenant_route
        )
      end
    end

    context 'when sandbox_account is false' do
      let(:args) { { account_id: @account.id, current_user_id: 1, sandbox_account: false, source_account_id: 99_999 } }

      it 'does not include parent_account_id in payload' do
        worker.perform(args)
        expect(api_client).to have_received(:post).with(
          { tenant_name: @account.full_domain, account_id: @account.id }.to_json,
          onboard_tenant_route
        )
      end
    end

    context 'when sandbox_account is not provided' do
      let(:args) { { account_id: @account.id, current_user_id: 1 } }

      it 'does not include parent_account_id in payload' do
        worker.perform(args)
        expect(api_client).to have_received(:post).with(
          { tenant_name: @account.full_domain, account_id: @account.id }.to_json,
          onboard_tenant_route
        )
      end
    end
  end
end
