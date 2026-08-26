# frozen_string_literal: true
require 'spec_helper'

describe OmniAuth::Strategies::Gmail, type: :strategy do
  setup :activate_authlogic

  let(:fresh_strategy) { Class.new(OmniAuth::Strategies::Gmail) }

  before do
    OmniAuth.config.test_mode = true
  end

  after do
    OmniAuth.config.test_mode = false
  end

  describe '#gmail authorisation' do
    subject { fresh_strategy }

    it 'gmail strategy initialized with symbolized client_options' do
      instance = subject.new('abc', 'def', client_options: {
        'authorize_url' => 'https://accounts.google.com/o/oauth2/auth',
        'site' => 'https://accounts.google.com',
        'token_url' => 'https://oauth2.googleapis.com/token'
      })
      expect(instance.client.options[:authorize_url]).to eq('https://accounts.google.com/o/oauth2/auth')
      expect(instance.client.options[:token_url]).to eq('https://oauth2.googleapis.com/token')
    end

    it 'includes top-level options that are marked as :authorize_options' do
      scope = 'https://mail.google.com https://www.googleapis.com/auth/userinfo.email https://www.googleapis.com/auth/userinfo.profile '
      state = SecureRandom.hex(24)
      instance = subject.new('abc', 'def', authorize_options: [:scope, :access_type, :state, :prompt],
        scope: scope,
        access_type: 'offline',
        state: state,
        approval_prompt: 'force')

      mock_request = double('request')
      mock_session = {}
      allow(instance).to receive(:request).and_return(mock_request)
      allow(instance).to receive(:session).and_return(mock_session)
      allow(mock_request).to receive(:params).and_return({})
      allow(mock_request).to receive(:referer).and_return('https://example.com')

      expect(instance.authorize_params['access_type']).to eq('offline')
      expect(instance.authorize_params['approval_prompt']).to eq('force')
      expect(instance.authorize_params['scope']).to eq(scope)
    end
  end

  describe '#authorize_params' do
    let(:instance) { fresh_strategy.new('client_id', 'client_secret') }
    let(:mock_request) { double('request') }
    let(:mock_session) { {} }

    before do
      allow(instance).to receive(:request).and_return(mock_request)
      allow(instance).to receive(:session).and_return(mock_session)
      allow(instance).to receive(:super).and_return({})
    end

    context 'when request has referer' do
      it 'sets session return_to with referer origin' do
        allow(mock_request).to receive(:referer).and_return('https://example.com/some/path')
        allow(mock_request).to receive(:params).and_return({
          'path' => '/callback',
          'scope' => 'test_scope',
          'reply_email' => 'test@example.com'
        })

        params = instance.authorize_params

        expect(params['scope']).to eq('https://mail.google.com https://www.googleapis.com/auth/userinfo.email https://www.googleapis.com/auth/userinfo.profile ')
        expect(params['access_type']).to eq('offline')
        expect(params['approval_prompt']).to eq('force')
        expect(mock_session[:return_to]).to eq('https://example.com/callback?scope=test_scope&reply_email=test@example.com')
      end
    end

    context 'when request referer is nil' do
      it 'uses host param as fallback for session return_to' do
        allow(mock_request).to receive(:referer).and_return(nil)
        allow(mock_request).to receive(:params).and_return({
          'host' => 'https://fallback.com',
          'path' => '/auth',
          'scope' => 'gmail_scope',
          'reply_email' => 'reply@test.com'
        })

        instance.authorize_params

        expect(mock_session[:return_to]).to eq('https://fallback.com/auth?scope=gmail_scope&reply_email=reply@test.com')
      end
    end

    context 'when request has state param' do
      it 'sets omniauth.state in session when request has state' do
        allow(mock_request).to receive(:referer).and_return('https://test.com')
        allow(mock_request).to receive(:params).and_return({
          'state' => 'request_state',
          'path' => '/test',
          'scope' => 'test',
          'reply_email' => 'test@test.com'
        })

        instance.authorize_params

        expect(mock_session).to have_key('omniauth.state')
        expect(mock_session['omniauth.state']).to be_present
      end
    end

    context 'when request does not have state param' do
      it 'does not set omniauth.state in session' do
        allow(mock_request).to receive(:referer).and_return('https://test.com')
        allow(mock_request).to receive(:params).and_return({
          'path' => '/test',
          'scope' => 'test',
          'reply_email' => 'test@test.com'
        })

        params = instance.authorize_params

        expect(params['scope']).to eq('https://mail.google.com https://www.googleapis.com/auth/userinfo.email https://www.googleapis.com/auth/userinfo.profile ')
        expect(params['access_type']).to eq('offline')
        expect(params['approval_prompt']).to eq('force')
      end
    end
  end

  describe '#info' do
    let(:instance) { fresh_strategy.new('client_id', 'client_secret') }
    let(:mock_raw_info) do
      {
        'id' => '123456789',
        'name' => 'John Doe',
        'given_name' => 'John',
        'family_name' => 'Doe',
        'email' => 'john@example.com',
        'verified_email' => true,
        'picture' => 'https://example.com/avatar.jpg'
      }
    end

    before do
      allow(instance).to receive(:raw_info).and_return(mock_raw_info)
    end

    it 'returns user info with pruned empty values' do
      info_result = instance.info

      expect(info_result[:name]).to eq('John Doe')
      expect(info_result[:email]).to eq('john@example.com')
      expect(info_result[:first_name]).to eq('John')
      expect(info_result[:last_name]).to eq('Doe')
      expect(info_result[:image]).to eq('https://example.com/avatar.jpg')
    end

    context 'when email is not verified' do
      before do
        mock_raw_info['verified_email'] = false
      end

      it 'returns nil for email when not verified' do
        info_result = instance.info
        expect(info_result[:email]).to be_nil
      end
    end

    context 'when some fields are empty' do
      before do
        mock_raw_info['family_name'] = ''
        mock_raw_info['picture'] = nil
      end

      it 'prunes empty and nil values from info hash' do
        info_result = instance.info
        expect(info_result).not_to have_key(:last_name)
        expect(info_result).not_to have_key(:image)
      end
    end
  end

  describe '#extra' do
    let(:instance) { fresh_strategy.new('client_id', 'client_secret') }
    let(:mock_raw_info) { { 'id' => '123', 'email' => 'test@example.com' } }

    before do
      allow(instance).to receive(:raw_info).and_return(mock_raw_info)
    end

    context 'when skip_info? is false' do
      before do
        allow(instance).to receive(:skip_info?).and_return(false)
      end

      it 'includes raw_info in extra hash' do
        extra_result = instance.extra
        expect(extra_result[:raw_info]).to eq(mock_raw_info)
      end
    end

    context 'when skip_info? is true' do
      before do
        allow(instance).to receive(:skip_info?).and_return(true)
      end

      it 'does not include raw_info in extra hash' do
        extra_result = instance.extra
        expect(extra_result).not_to have_key(:raw_info)
      end
    end
  end

  describe '#raw_info' do
    let(:instance) { fresh_strategy.new('client_id', 'client_secret') }
    let(:mock_access_token) { double('access_token') }
    let(:mock_response) { double('response') }
    let(:expected_user_info) do
      {
        'id' => '109293672601996696066',
        'email' => 'admin@example.com',
        'verified_email' => true,
        'name' => 'Admin User',
        'given_name' => 'Admin',
        'family_name' => 'User',
        'picture' => 'https://example.com/avatar.jpg',
        'locale' => 'en'
      }
    end

    before do
      allow(instance).to receive(:access_token).and_return(mock_access_token)
      allow(mock_access_token).to receive(:get).with('https://www.googleapis.com/oauth2/v1/userinfo').and_return(mock_response)
      allow(mock_response).to receive(:parsed).and_return(expected_user_info)
    end

    it 'fetches user info from Google API and memoizes result' do
      result1 = instance.raw_info
      expect(result1).to eq(expected_user_info)

      result2 = instance.raw_info
      expect(result2).to eq(expected_user_info)

      expect(mock_access_token).to have_received(:get).once
    end
  end

  describe '#callback_url' do
    let(:instance) { fresh_strategy.new('client_id', 'client_secret') }

    context 'when redirect_uri option is provided' do
      before do
        instance.options[:redirect_uri] = 'https://custom.example.com/auth/callback'
      end

      it 'returns the custom redirect_uri' do
        expect(instance.send(:callback_url)).to eq('https://custom.example.com/auth/callback')
      end
    end

    context 'when redirect_uri option is not provided' do
      before do
        allow(instance).to receive(:full_host).and_return('https://example.com')
        allow(instance).to receive(:script_name).and_return('/app')
        allow(instance).to receive(:callback_path).and_return('/auth/gmail/callback')
      end

      it 'constructs callback URL from host, script name and callback path' do
        expect(instance.send(:callback_url)).to eq('https://example.com/app/auth/gmail/callback')
      end
    end
  end

  describe '#request_has_approval_prompt' do
    let(:instance) { fresh_strategy.new('client_id', 'client_secret') }
    let(:mock_request) { double('request') }

    before do
      allow(instance).to receive(:request).and_return(mock_request)
    end

    context 'when request has env, params, and approval_prompt' do
      before do
        allow(mock_request).to receive(:env).and_return({})
        allow(mock_request).to receive(:params).and_return({ 'approval_prompt' => 'force' })
      end

      it 'returns the approval_prompt value' do
        expect(instance.send(:request_has_approval_prompt)).to eq('force')
      end
    end

    context 'when request params is nil' do
      before do
        allow(mock_request).to receive(:env).and_return({})
        allow(mock_request).to receive(:params).and_return(nil)
      end

      it 'returns nil' do
        expect(instance.send(:request_has_approval_prompt)).to be_nil
      end
    end

    context 'when request env is nil' do
      before do
        allow(mock_request).to receive(:env).and_return(nil)
      end

      it 'returns nil' do
        expect(instance.send(:request_has_approval_prompt)).to be_nil
      end
    end
  end

  describe '#prune!' do
    let(:instance) { fresh_strategy.new('client_id', 'client_secret') }

    context 'when hash contains nil values' do
      it 'removes nil values' do
        hash = { name: 'John', email: nil, age: 30 }
        instance.send(:prune!, hash)
        expect(hash).to eq({ name: 'John', age: 30 })
      end
    end

    context 'when hash contains empty string values' do
      it 'removes empty string values' do
        hash = { name: 'John', email: '', city: 'NYC' }
        instance.send(:prune!, hash)
        expect(hash).to eq({ name: 'John', city: 'NYC' })
      end
    end

    context 'when hash contains empty array values' do
      it 'removes empty array values' do
        hash = { name: 'John', tags: [], scores: [1, 2, 3] }
        instance.send(:prune!, hash)
        expect(hash).to eq({ name: 'John', scores: [1, 2, 3] })
      end
    end

    context 'when hash contains nested hashes' do
      it 'recursively prunes nested hashes' do
        hash = {
          user: {
            name: 'John',
            email: nil,
            profile: {
              bio: '',
              avatar: 'pic.jpg',
              tags: []
            }
          },
          count: 5
        }
        instance.send(:prune!, hash)
        expect(hash).to eq({
          user: {
            name: 'John',
            profile: {
              avatar: 'pic.jpg'
            }
          },
          count: 5
        })
      end
    end

    context 'when hash becomes empty after pruning' do
      it 'returns empty hash' do
        hash = { name: nil, email: '', tags: [] }
        instance.send(:prune!, hash)
        expect(hash).to eq({})
      end
    end
  end

  describe '#verified_email' do
    let(:instance) { fresh_strategy.new('client_id', 'client_secret') }

    context 'when email is verified' do
      before do
        allow(instance).to receive(:raw_info).and_return({
          'email' => 'verified@example.com',
          'verified_email' => true
        })
      end

      it 'returns the email address' do
        expect(instance.send(:verified_email)).to eq('verified@example.com')
      end
    end

    context 'when email is not verified' do
      before do
        allow(instance).to receive(:raw_info).and_return({
          'email' => 'unverified@example.com',
          'verified_email' => false
        })
      end

      it 'returns nil' do
        expect(instance.send(:verified_email)).to be_nil
      end
    end

    context 'when verified_email field is missing' do
      before do
        allow(instance).to receive(:raw_info).and_return({
          'email' => 'test@example.com'
        })
      end

      it 'returns nil when verified_email is falsy' do
        expect(instance.send(:verified_email)).to be_nil
      end
    end
  end
end
