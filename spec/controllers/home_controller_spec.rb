require 'spec_helper'

describe HomeController do
	setup :activate_authlogic

	it "should redirected to support home page unless it is a privileged_user" do
		get :index
		response.should redirect_to "/support/home"
	end

	context 'Test post logout redirect uri' do
		before(:each) do
			allow_any_instance_of(HomeController).to receive(:current_portal).and_return(@portal)
			allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(true)
			allow_any_instance_of(Account).to receive(:freshid_post_logout_redirect?).and_return(true)
			allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({status: true})
			allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
			allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
			stub_user = @account.users.first || @account.system_user_from_cache
			stub_user = double('User', id: 1) if stub_user.blank?
			allow(User).to receive(:current).and_return(stub_user)
			@portal = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: @account.id, portal_url: "test.fs.com" })
      		@portal.save!
			allow(controller).to receive(:current_portal).and_return(@portal)
    end

		it "should redirected to cname support home" do
			get :index, params: { post_logout_redirect_uri: "https://#{@portal.portal_url}/support/home?logged_out=true" }
			response.should redirect_to "https://#{@portal.portal_url}/support/home?logged_out=true"
		end

		it "should redirected to support home with invalid url" do
			get :index, params: { post_logout_redirect_uri: "123" }
			response.should redirect_to "/support/home"

			get :index, params: { post_logout_redirect_uri: "https://dummy.fs.com/support/home?logged_out=true" }
			response.should redirect_to "/support/home"
		end

		it "validate check_session for post_logout_redirect_uri" do
			allow_any_instance_of(Account).to receive(:session_timeout_enabled?).and_return(true)
			allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
			allow_any_instance_of(controller.class).to receive(:web_request?).and_return(true)
			allow(@controller).to receive(:is_native_mobile?).and_return(false)
			login_admin
			session[:expires_at] = Time.zone.now
			get :index
			expect(response.location).to match /^(?=.*[?&]hd=)(?=.*[?&]client_id=).*$/
		end

		it "validate check_session for mobile post_logout_redirect_uri" do
			allow_any_instance_of(Account).to receive(:session_timeout_enabled?).and_return(true)
			allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
			allow_any_instance_of(controller.class).to receive(:web_request?).and_return(true)
			allow(@controller).to receive(:is_native_mobile?).and_return(true)
			login_admin
			session[:expires_at] = Time.zone.now
			get :index
			response.should redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
		end

		it "validate check_session when request headers include X-PJAX" do
			allow_any_instance_of(Account).to receive(:session_timeout_enabled?).and_return(true)
			allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
			allow_any_instance_of(controller.class).to receive(:web_request?).and_return(true)
			login_admin
			session[:expires_at] = Time.zone.now
			request.headers['x-pjax'] = 'true'
			get :index
			expect(response).to have_http_status(:unauthorized)
		end

		it "validate check_session when request format is JSON" do
			allow_any_instance_of(Account).to receive(:session_timeout_enabled?).and_return(true)
			allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
			allow_any_instance_of(controller.class).to receive(:web_request?).and_return(true)
			login_admin
			session[:expires_at] = Time.zone.now
			request.headers['Content-Type'] = 'application/json'
			get :index, format: :json
			expect(response).to have_http_status(:unauthorized)
		end

		it "validate check_session when request is an XHR and not HTML" do
			allow_any_instance_of(Account).to receive(:session_timeout_enabled?).and_return(true)
			allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
			allow_any_instance_of(controller.class).to receive(:web_request?).and_return(true)
			login_admin
			session[:expires_at] = Time.zone.now
			request.headers['X-Requested-With'] = 'XMLHttpRequest' # Simulate an XHR request
			allow(request).to receive(:format).and_return(double(html?: false))
			get :index
			expect(response).to have_http_status(:unauthorized)
		end
  end

	it "should redirected to helpdesk_dashboard page" do
		login_admin
		get :index
		response.should redirect_to "/helpdesk/dashboard"
	end
end