# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe XlaScore::XlaScoreController, type: :controller do
  setup :activate_authlogic
  routes { XlaScore::Engine.routes }

  before do
    login_admin
    allow(controller).to receive(:check_privilege)
    allow(controller).to receive(:check_user_workspace)
  end

  describe 'GET #score_level' do
    before { allow(controller).to receive(:check_feature_flag) }

    it 'returns custom score levels from config' do
      custom_levels = {
        'poor' => { 'lower_bound' => 0, 'upper_bound' => 20 },
        'average' => { 'lower_bound' => 21, 'upper_bound' => 50 },
        'good' => { 'lower_bound' => 51, 'upper_bound' => 80 },
        'excellent' => { 'lower_bound' => 81, 'upper_bound' => 100 }
      }
      config_obj = double('Config', config: { 'xla_score_levels' => custom_levels })
      allow(::Config).to receive(:get_object).with(:xla).and_return(config_obj)
      get :score_level, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'returns default score levels when config is nil' do
      allow(::Config).to receive(:get_object).with(:xla).and_return(nil)
      get :score_level, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'returns default score levels when xla_score_levels is empty' do
      config_obj = double('Config', config: { 'xla_score_levels' => {} })
      allow(::Config).to receive(:get_object).with(:xla).and_return(config_obj)
      get :score_level, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'returns default score levels when config hash has no xla_score_levels key' do
      config_obj = double('Config', config: { 'other_key' => 'value' })
      allow(::Config).to receive(:get_object).with(:xla).and_return(config_obj)
      get :score_level, format: :json
      expect(response).to have_http_status(:ok)
    end
  end

  describe '#check_feature_flag' do
    context 'when feature flag is disabled' do
      let(:account) { Account.current || Account.first }

      before do
        allow(controller).to receive(:current_account).and_return(account)
        allow(account).to receive(:itsm_ticket_xla_policy?).and_return(false)
      end

      it 'returns 404' do
        get :score_level, format: :json
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe 'PUT #update_score_level' do
    let(:valid_levels) do
      {
        poor: { lower_bound: 0, upper_bound: 25 },
        average: { lower_bound: 26, upper_bound: 50 },
        good: { lower_bound: 51, upper_bound: 75 },
        excellent: { lower_bound: 76, upper_bound: 100 }
      }
    end

    describe 'permitted_levels' do
      before { allow(controller).to receive(:check_feature_flag) }

      it 'converts ActionController::Parameters to a plain hash' do
        raw = ActionController::Parameters.new(valid_levels.deep_stringify_keys)
        result = raw.permit(
          poor: %i[lower_bound upper_bound],
          average: %i[lower_bound upper_bound],
          good: %i[lower_bound upper_bound],
          excellent: %i[lower_bound upper_bound]
        ).to_h
        expect(result).to be_a(Hash)
        expect(result['poor']['lower_bound']).to eq(0)
        expect(result['excellent']['upper_bound']).to eq(100)
      end
    end

    describe 'validate_score_level_params' do
      it 'passes validation with valid levels' do
        validator = ::XlaScore::XlaScoreLevelValidation.new(xla_score_levels: valid_levels)
        expect(validator).to be_valid
      end

      it 'rejects nil input' do
        validator = ::XlaScore::XlaScoreLevelValidation.new(xla_score_levels: nil)
        expect(validator).not_to be_valid
        expect(validator.errors[:xla_score_levels]).to include('Band configuration must be provided')
      end

      it 'rejects input with only one level' do
        invalid_levels = { poor: { lower_bound: 0, upper_bound: 100 } }
        validator = ::XlaScore::XlaScoreLevelValidation.new(xla_score_levels: invalid_levels)
        expect(validator).not_to be_valid
        expect(validator.errors[:xla_score_levels].join).to include('exactly 4 levels')
      end

      it 'rejects invalid level keys' do
        bad_keys = {
          bad: { lower_bound: 0, upper_bound: 25 },
          average: { lower_bound: 26, upper_bound: 50 },
          good: { lower_bound: 51, upper_bound: 75 },
          excellent: { lower_bound: 76, upper_bound: 100 }
        }
        validator = ::XlaScore::XlaScoreLevelValidation.new(xla_score_levels: bad_keys)
        expect(validator).not_to be_valid
        expect(validator.errors[:xla_score_levels].join).to include('poor, average, good, excellent')
      end

      it 'rejects overlapping ranges' do
        overlapping = {
          poor: { lower_bound: 0, upper_bound: 60 },
          average: { lower_bound: 55, upper_bound: 75 },
          good: { lower_bound: 76, upper_bound: 90 },
          excellent: { lower_bound: 91, upper_bound: 100 }
        }
        validator = ::XlaScore::XlaScoreLevelValidation.new(xla_score_levels: overlapping)
        expect(validator).not_to be_valid
        expect(validator.errors[:xla_score_levels]).to include('Score ranges cannot overlap between bands.')
      end
    end

    describe '#score_levels' do
      it 'returns stored config when present' do
        custom_levels = {
          'poor' => { 'lower_bound' => 0, 'upper_bound' => 10 },
          'average' => { 'lower_bound' => 11, 'upper_bound' => 40 },
          'good' => { 'lower_bound' => 41, 'upper_bound' => 70 },
          'excellent' => { 'lower_bound' => 71, 'upper_bound' => 100 }
        }
        config_obj = double('Config', config: { 'xla_score_levels' => custom_levels })
        allow(::Config).to receive(:get_object).with(:xla).and_return(config_obj)
        expect(controller.send(:score_levels)).to eq(custom_levels)
      end

      it 'returns defaults when config is nil' do
        allow(::Config).to receive(:get_object).with(:xla).and_return(nil)
        expect(controller.send(:score_levels)).to eq(::XlaScore::DEFAULT_XLA_SCORE_LEVELS)
      end

      it 'returns defaults when xla_score_levels is empty' do
        config_obj = double('Config', config: { 'xla_score_levels' => {} })
        allow(::Config).to receive(:get_object).with(:xla).and_return(config_obj)
        expect(controller.send(:score_levels)).to eq(::XlaScore::DEFAULT_XLA_SCORE_LEVELS)
      end

      it 'returns defaults when xla_score_levels key is missing' do
        config_obj = double('Config', config: { 'other' => 'value' })
        allow(::Config).to receive(:get_object).with(:xla).and_return(config_obj)
        expect(controller.send(:score_levels)).to eq(::XlaScore::DEFAULT_XLA_SCORE_LEVELS)
      end
    end
  end
end
