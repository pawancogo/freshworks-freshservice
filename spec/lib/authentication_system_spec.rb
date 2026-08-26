# frozen_string_literal: true
require 'rails_helper'

describe AuthenticationSystem, type: :controller do
  controller(ApplicationController) do
    include AuthenticationSystem
  end

  let(:user) { double('User', mobile_jwt_secret_v2: 'secret_v2', mobile_jwt_secret: 'secret', mobile_persistent_token: true, password_expired?: false, present?: true) }
  let(:request_headers) { {} }

  before do
    allow(controller).to receive(:request).and_return(double(headers: request_headers))
    allow(controller).to receive(:decode_auth_credentials).and_return(['token.mock_token'])
    allow(controller).to receive(:fetch_mobile_user).and_return(user)
  end

  describe '#handle_mobile_authentication' do
    context 'when Mobile-Login-V2 header is true' do
      it 'uses mobile_jwt_secret_v2 if conditions are met' do
        expect(user).to receive(:mobile_jwt_secret_v2)
        request.headers['Mobile-Login-V2'] = 'true'
        controller.send(:handle_mobile_authentication, request, {})
      end

      it 'does not use mobile_jwt_secret_v2 if user is not present' do
        allow(user).to receive(:present?).and_return(false)
        expect(user).not_to receive(:mobile_jwt_secret_v2)
        request.headers['Mobile-Login-V2'] = 'true'
        controller.send(:handle_mobile_authentication, request, {})
      end

      it 'does not use mobile_jwt_secret_v2 if mobile_persistent_token is not present' do
        allow(user).to receive(:mobile_persistent_token).and_return(nil)
        expect(user).not_to receive(:mobile_jwt_secret_v2)
        request.headers['Mobile-Login-V2'] = 'true'
        controller.send(:handle_mobile_authentication, request, {})
      end

      it 'does not use mobile_jwt_secret_v2 if password is expired' do
        allow(user).to receive(:password_expired?).and_return(true)
        expect(user).not_to receive(:mobile_jwt_secret_v2)
        request.headers['Mobile-Login-V2'] = 'true'
        controller.send(:handle_mobile_authentication, request, {})
      end
    end

    context 'when Mobile-Login-V2 header is not true' do
      it 'uses mobile_jwt_secret if conditions are met' do
        expect(user).to receive(:mobile_jwt_secret)
        controller.send(:handle_mobile_authentication, request, {})
      end

      it 'does not use mobile_jwt_secret if user is not present' do
        allow(user).to receive(:present?).and_return(false)
        expect(user).not_to receive(:mobile_jwt_secret)
        controller.send(:handle_mobile_authentication, request, {})
      end

      it 'does not use mobile_jwt_secret if password is expired' do
        allow(user).to receive(:password_expired?).and_return(true)
        expect(user).not_to receive(:mobile_jwt_secret)
        controller.send(:handle_mobile_authentication, request, {})
      end
    end
  end

  describe '#mark_agent_unavailable' do
    let(:account) { Account.first }
    let(:agent_instance) { instance_double('Agent', available?: true) }

    let(:user) { instance_double('User', id: 1, agent?: true, agent: agent_instance, current_login_at: Time.current) }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(User).to receive(:current).and_return(user)
      allow(RequestStore).to receive(:[]).with(:web_request).and_return(true)
      allow(account).to receive(:features_included?).with(:round_robin).and_return(true)
      allow(account).to receive(:nullify_current_login?).and_return(false)
    end

    it 'enqueues agent removal when round robin is enabled and agent is available' do
      expect(SidekiqWorker).to receive(:enqueue).with(
        Helpdesk::ToggleAgentFromAllGroups,
        hash_including(account_id: 1, user_id: 1, add_to_rr_redis: false)
      )
      controller.send(:mark_agent_unavailable)
    end

    it 'does not enqueue if Account.current is nil' do
      allow(Account).to receive(:current).and_return(nil)
      expect(SidekiqWorker).not_to receive(:enqueue)
      controller.send(:mark_agent_unavailable)
    end

    it 'does not enqueue if round_robin flag is off' do
      allow(account).to receive(:features_included?).with(:round_robin).and_return(false)
      expect(SidekiqWorker).not_to receive(:enqueue)
      controller.send(:mark_agent_unavailable)
    end

    it 'does not enqueue if User.current is nil' do
      allow(User).to receive(:current).and_return(nil)
      expect(SidekiqWorker).not_to receive(:enqueue)
      controller.send(:mark_agent_unavailable)
    end

    context 'when nullify_current_login? is true' do
      before { allow(account).to receive(:nullify_current_login?).and_return(true) }

      it 'calls update_login_time_for_rr and enqueues if true' do
        expect(controller).to receive(:update_login_time_for_rr).and_return(true)
        expect(SidekiqWorker).to receive(:enqueue)
        controller.send(:mark_agent_unavailable)
      end

      it 'does not enqueue if update_login_time_for_rr returns false' do
        expect(controller).to receive(:update_login_time_for_rr).and_return(false)
        expect(SidekiqWorker).not_to receive(:enqueue)
        controller.send(:mark_agent_unavailable)
      end
    end
  end

  describe '#update_login_time_for_rr' do
    let(:user) { instance_double('User', current_login_at: Time.current) }

    before do
      stub_const('User', Class.new)
      allow(User).to receive(:current).and_return(user)
      allow(RequestStore).to receive(:[]).with(:web_request).and_return(true)

      allow(user).to receive(:current_login_at=)
      allow(user).to receive(:last_login_at=)
    end

    it 'updates login time and returns true if conditions met' do
      expect(user).to receive(:current_login_at=).with(nil)
      expect(user).to receive(:last_login_at=)
      result = controller.send(:update_login_time_for_rr)
      expect(result).to be true
    end

    it 'returns false if RequestStore[:web_request] is not present' do
      allow(RequestStore).to receive(:[]).with(:web_request).and_return(nil)
      expect(controller.send(:update_login_time_for_rr)).to be false
    end

    it 'returns false if current_login_at is nil' do
      allow(user).to receive(:current_login_at).and_return(nil)
      expect(controller.send(:update_login_time_for_rr)).to be false
    end
  end

  describe '#is_assumed_user?' do
    let(:account) { instance_double('Account') }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(controller).to receive(:instance_variable_get).with(:@current_account).and_return(nil)
    end

    context 'when account is blank' do
      it 'returns false' do
        allow(Account).to receive(:current).and_return(nil)
        expect(controller.send(:is_assumed_user?)).to be false
      end
    end

    context 'when er_server_side_session_mgmt is true' do
      before do
        allow(account).to receive(:er_server_side_session_mgmt?).and_return(true)
      end

      it 'returns false when cookies are not present' do
        allow(controller).to receive(:cookies).and_return(nil)
        expect(controller.send(:is_assumed_user?)).to be false
      end

      it 'returns false when cookies raise an error' do
        allow(controller).to receive(:cookies).and_raise(StandardError.new("undefined method 'generate_key' for nil"))
        expect(controller.send(:is_assumed_user?)).to be false
      end

      it 'returns false when assumed_user cookie is not present' do
        signed_cookies = instance_double('SignedCookies')
        cookies_jar = double('Cookies', signed: signed_cookies)
        allow(controller).to receive(:cookies).and_return(cookies_jar)
        allow(signed_cookies).to receive(:[]).with(:assumed_user).and_return(nil)
        expect(controller.send(:is_assumed_user?)).to be false
      end

      it 'returns true when assumed_user cookie is present' do
        signed_cookies = instance_double('SignedCookies')
        cookies_jar = double('Cookies', signed: signed_cookies, present?: true)
        allow(controller).to receive(:cookies).and_return(cookies_jar)
        allow(signed_cookies).to receive(:[]).with(:assumed_user).and_return(123)
        expect(controller.send(:is_assumed_user?)).to be true
      end
    end

    context 'when er_server_side_session_mgmt is false' do
      before do
        allow(account).to receive(:er_server_side_session_mgmt?).and_return(false)
      end

      it 'returns false when session is not present' do
        allow(controller).to receive(:session).and_return(nil)
        expect(controller.send(:is_assumed_user?)).to be false
      end

      it 'returns false when session raises an error' do
        allow(controller).to receive(:session).and_raise(StandardError)
        expect(controller.send(:is_assumed_user?)).to be false
      end

      it 'returns false when assumed_user key is not in session' do
        session_hash = {}
        allow(controller).to receive(:session).and_return(session_hash)
        expect(controller.send(:is_assumed_user?)).to be false
      end

      it 'returns true when assumed_user key is present in session' do
        session_hash = { assumed_user: 123 }
        allow(controller).to receive(:session).and_return(session_hash)
        expect(controller.send(:is_assumed_user?)).to be true
      end
    end

    context 'in worker context (no HTTP context)' do
      before do
        allow(account).to receive(:er_server_side_session_mgmt?).and_return(true)
      end

      it 'returns false when instantiated outside HTTP context' do
        allow(controller).to receive(:cookies).and_return(nil)
        expect(controller.send(:is_assumed_user?)).to be false
      end
    end
  end

  describe '#store_location' do
    let(:account) { Account.first }
    let(:session_store) { {} }
    let(:mock_request) { double('Request', fullpath: '/helpdesk/tickets', headers: {}) }

    before do
      allow(controller).to receive(:current_account).and_return(account)
      allow(controller).to receive(:request).and_return(mock_request)
      allow(controller).to receive(:session).and_return(session_store)
    end

    context 'when emb_prevent_redirect_for_sub_resources feature is disabled' do
      before { account.clear_emb_prevent_redirect_for_sub_resources! }

      it 'stores the request fullpath in the session regardless of request type' do
        controller.send(:store_location)
        expect(session_store[:return_to]).to eq('/helpdesk/tickets')
      end
    end

    context 'when emb_prevent_redirect_for_sub_resources feature is enabled' do
      before { account.enable_emb_prevent_redirect_for_sub_resources! }
      after  { account.clear_emb_prevent_redirect_for_sub_resources! }

      context 'when the request is a top-level document navigation' do
        before { allow(controller).to receive(:navigational_request?).and_return(true) }

        it 'stores the request fullpath in the session' do
          controller.send(:store_location)
          expect(session_store[:return_to]).to eq('/helpdesk/tickets')
        end
      end

      context 'when the request is not a top-level document navigation (e.g. XHR, iframe)' do
        before { allow(controller).to receive(:navigational_request?).and_return(false) }

        it 'returns early and does not store the location' do
          controller.send(:store_location)
          expect(session_store[:return_to]).to be_nil
        end
      end
    end
  end

  describe '#navigational_request?' do
    let(:mock_request) { double('Request') }

    before { allow(controller).to receive(:request).and_return(mock_request) }

    context 'when Sec-Fetch metadata headers are present (modern browser)' do
      it 'returns true when Sec-Fetch-Mode is navigate and Sec-Fetch-Dest is document' do
        allow(mock_request).to receive(:headers).and_return(
          'Sec-Fetch-Mode' => 'navigate', 'Sec-Fetch-Dest' => 'document'
        )
        expect(controller.send(:navigational_request?)).to be true
      end

      it 'returns false when Sec-Fetch-Mode is navigate but Sec-Fetch-Dest is iframe' do
        allow(mock_request).to receive(:headers).and_return(
          'Sec-Fetch-Mode' => 'navigate', 'Sec-Fetch-Dest' => 'iframe'
        )
        expect(controller.send(:navigational_request?)).to be false
      end

      it 'returns false when Sec-Fetch-Mode is cors' do
        allow(mock_request).to receive(:headers).and_return(
          'Sec-Fetch-Mode' => 'cors', 'Sec-Fetch-Dest' => 'document'
        )
        expect(controller.send(:navigational_request?)).to be false
      end

      it 'returns false when Sec-Fetch-Mode is no-cors' do
        allow(mock_request).to receive(:headers).and_return(
          'Sec-Fetch-Mode' => 'no-cors', 'Sec-Fetch-Dest' => 'empty'
        )
        expect(controller.send(:navigational_request?)).to be false
      end
    end

    context 'when Sec-Fetch metadata headers are absent (older browser fallback)' do
      before { allow(mock_request).to receive(:headers).and_return({}) }

      it 'returns true when Accept header includes text/html' do
        allow(mock_request).to receive(:accepts).and_return(
          [double(to_s: 'text/html'), double(to_s: 'application/xhtml+xml')]
        )
        expect(controller.send(:navigational_request?)).to be true
      end

      it 'returns false when Accept header does not include text/html' do
        allow(mock_request).to receive(:accepts).and_return(
          [double(to_s: 'application/json'), double(to_s: 'text/plain')]
        )
        expect(controller.send(:navigational_request?)).to be false
      end

      it 'returns false when Accept header is empty' do
        allow(mock_request).to receive(:accepts).and_return([])
        expect(controller.send(:navigational_request?)).to be false
      end
    end
  end
end
