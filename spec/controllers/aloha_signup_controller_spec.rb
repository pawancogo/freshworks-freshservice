# frozen_string_literal: true

require 'spec_helper'

RSpec.describe AlohaSignupController, type: :controller do
  # Global spec_helper enables render_views; this controller only renders JSON/head — skipping
  # template resolution avoids unnecessary work on every example.
  render_views false

  let(:valid_bearer_token) { 'valid.jwt.token' }

  let(:base_create_params) do
    {
      user: { locale: 'en' },
      misc: { k: 'v' }
    }
  end

  let(:signup_user) { instance_double(User, perishable_token: 'perishable-token-xyz') }
  let(:signup_agent) { instance_double(Agent, user: signup_user) }
  let(:agents_collection) { instance_double('AgentsRelation', first: signup_agent) }
  let(:signup_account) do
    instance_double(Account, agents: agents_collection, full_domain: 'acme.example.test')
  end

  before do
    allow(Rails.logger).to receive(:info)
  end

  describe 'POST #create' do
    before do
      allow(Sharding).to receive(:select_latest_shard).and_yield
      request.headers['Authorization'] = "Bearer #{valid_bearer_token}"
      allow(AuthHelper).to receive(:validate_fid_token).with(valid_bearer_token).and_return(true)
      allow(controller).to receive(:http_accept_language).and_return(
        double(compatible_language_from: 'en')
      )
    end

    context 'when Authorization bearer token is missing' do
      before do
        request.env.delete('HTTP_AUTHORIZATION')
      end

      it 'returns unauthorized and does not run signup' do
        expect(AlohaSignup::ProcessAlohaSignup).not_to receive(:call)
        post :create, params: base_create_params
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context 'when Authorization bearer token is blank after parsing' do
      before do
        request.env.delete('HTTP_AUTHORIZATION')
        request.headers['Authorization'] = 'Bearer '
      end

      it 'returns unauthorized' do
        expect(AlohaSignup::ProcessAlohaSignup).not_to receive(:call)
        post :create, params: base_create_params
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context 'when JWT validation fails' do
      before do
        allow(AuthHelper).to receive(:validate_fid_token).and_return(false)
      end

      it 'returns unauthorized' do
        expect(AlohaSignup::ProcessAlohaSignup).not_to receive(:call)
        post :create, params: base_create_params
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context 'when JWT validation succeeds' do
      let(:response_json) { { 'ok' => true, 'signup' => 'payload' } }

      before do
        allow(AlohaSignup::ProcessAlohaSignup).to receive(:call).and_return(process_result)
        allow(AlohaSignupResponseBlueprint).to receive(:render_as_json).and_return(response_json)
        # Arguments to render_as_json are evaluated before the stub runs; avoid real URL helper work.
        allow(controller).to receive(:signup_complete_url).and_return(
          'https://acme.example.test/signup/complete?token=perishable-token-xyz'
        )
      end

      context 'when signup returns an account with no error message' do
        let(:process_result) { [signup_account, nil] }

        it 'renders signup success JSON' do
          post :create, params: base_create_params

          expect(response).to have_http_status(:ok)
          expect(JSON.parse(response.body)).to eq(response_json)

          expect(AlohaSignupResponseBlueprint).to have_received(:render_as_json) do |account, **opts|
            expect(account).to eq(signup_account)
            expect(opts[:view]).to eq(:signup_success)
            expect(opts[:locale]).to eq('en')
            expect(opts[:misc].with_indifferent_access[:k]).to eq('v')
            expect(opts[:redirect_url]).to include('token=perishable-token-xyz')
            expect(opts[:redirect_url]).to include('acme.example.test')
          end
        end
      end

      context 'when signup returns no account' do
        let(:process_result) { [nil, 'domain taken'] }

        it 'returns unprocessable entity with errors' do
          post :create, params: base_create_params

          expect(response).to have_http_status(:unprocessable_entity)
          body = JSON.parse(response.body)
          expect(body['success']).to eq(false)
          expect(body['errors']).to eq('domain taken')
        end
      end

      context 'when signup returns an error message even if account is present' do
        let(:process_result) { [signup_account, 'still invalid'] }

        it 'returns unprocessable entity' do
          post :create, params: base_create_params

          expect(response).to have_http_status(:unprocessable_entity)
          body = JSON.parse(response.body)
          expect(body['success']).to eq(false)
          expect(body['errors']).to eq('still invalid')
        end
      end

      context 'when signup returns a blank error string' do
        let(:process_result) { [signup_account, ''] }

        it 'treats blank error as success' do
          post :create, params: base_create_params
          expect(response).to have_http_status(:ok)
        end
      end
    end
  end

  describe '#authorized?' do
    it 'returns true for create without a logged-in user' do
      allow(controller).to receive(:action_name).and_return('create')
      expect(controller.send(:authorized?)).to eq(true)
    end

    it 'returns true for fid_create without a logged-in user' do
      allow(controller).to receive(:action_name).and_return('fid_create')
      expect(controller.send(:authorized?)).to eq(true)
    end

    it 'delegates to AuthenticationSystem for other actions' do
      allow(controller).to receive(:action_name).and_return('show')
      allow(controller).to receive(:current_user).and_return(nil)
      expect(controller.send(:authorized?)).to be_nil
    end
  end

  describe '#select_shard' do
    before do
      allow(Rails.logger).to receive(:info)
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new(account_id: account_id))
    end

    let(:account_id) { '999' }
    let(:fetched_account) { instance_double(Account) }

    context 'when shard selection succeeds' do
      before do
        allow(Sharding).to receive(:select_shard_of).with(account_id).and_yield
        allow(Account).to receive(:fetch_by_id).with(account_id).and_return(fetched_account)
        allow(fetched_account).to receive(:make_current)
      end

      it 'selects shard, sets current account, yields, and logs' do
        ran = false
        controller.select_shard { ran = true }
        expect(ran).to be(true)
        expect(fetched_account).to have_received(:make_current)
      end
    end

    context 'when shard selection raises' do
      before do
        allow(Sharding).to receive(:select_shard_of).and_raise(StandardError.new('shard error'))
      end

      it 'logs the error and re-raises' do
        expect(Rails.logger).to receive(:info).with(/Error on shard select aloha fid callback/)
        expect do
          controller.select_shard { :noop }
        end.to raise_error(StandardError, 'shard error')
      end
    end
  end

  describe '#select_latest_shard' do
    it 'delegates to Sharding.select_latest_shard' do
      ran = false
      expect(Sharding).to receive(:select_latest_shard).and_yield
      controller.send(:select_latest_shard) { ran = true }
      expect(ran).to be(true)
    end
  end
end
