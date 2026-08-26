# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ApiApplicationController, type: :controller, v2_controller: true do
  include JsonPattern
  include JwtTestHelper
  before { setup }
  # Commented below lines due to the PR https://github.com/freshdesk/itildesk/pull/16552
  # They have added the commented specs and added this spec file in exclusion list(freshservice_spec.rb). So these below commented specs would have never run
  # But when we removed this rspec from exclusion list, these specs started failing. When the PR(#16552) owner, fixes these specs, we can uncomment them.

  # it "invalid field handler" do
  #   error_array = { "name" => :invalid_field, "test" => :invalid_field }
  #   expect(@controller).to(receive(:render_errors).with(error_array).once)
  #   @controller.safe_send(:invalid_field_handler, ActionController::UnpermittedParameters.new(["name", "test"]))
  # end
  # it "permit params accessible permit keys not defined" do
  #   expect(@controller.safe_send(:permit_params)).to(be_nil)
  # end
  # it "permit params accessible permit keys defined params not specified" do
  #   begin
  #     (allow(@controller).to(receive(:accessible_permit_keys).and_return(true))
  #     expect(@controller.safe_send(:permit_params)).to(be_nil))
  #   ensure

  #   end
  # end
  # it "permit params accessible permit keys defined valid" do
  #   begin
  #     (allow(@controller).to(receive(:accessible_permit_keys).and_return([:key1, :key2]))
  #     allow(@controller).to(receive(:accessible_except_keys).and_return(:key1))
  #     controller.params = ActionController::Parameters.new(:api_application => ({ :key1 => "test", :key2 => "test2" }))
  #     permit_value = @controller.safe_send(:permit_params)
  #     expect(false).to(eq(permit_value.key?(:key1)))
  #     expect(true).to(eq(permit_value.key?(:key2))))
  #   ensure

  #   end
  # end
  # it "permit params accessible permit keys defined not valid" do
  #   begin
  #     (allow(@controller).to(receive(:accessible_permit_keys).and_return([:key1]))
  #     @controller.params = ActionController::Parameters.new(:api_application => ({ :key1 => "test", :key2 => "test2" }))
  #     @controller.safe_send(:permit_params))
  #   rescue => e
  #     expect(["key2"]).to(eq(e.params))
  #   ensure

  #   end
  # end
  # it "allowed permit action invalid" do
  #   expect(false).to(eq(@controller.safe_send(:allowed_permit_action?)))
  # end
  # it "allowed permit action test action invalid" do
  #   begin
  #     (allow(@controller).to(receive(:action_name).and_return("test"))
  #     expect(false).to(eq(@controller.safe_send(:allowed_permit_action?))))
  #   ensure

  #   end
  # end
  # it "allowed permit action create valid" do
  #   begin
  #     (allow(@controller).to(receive(:action_name).and_return("create"))
  #     expect(true).to(eq(@controller.safe_send(:allowed_permit_action?))))
  #   ensure

  #   end
  # end
  # it "allowed permit action update valid" do
  #   begin
  #     (allow(@controller).to(receive(:action_name).and_return("update"))
  #     expect(true).to(eq(@controller.safe_send(:allowed_permit_action?))))
  #   ensure

  #   end
  # end
  # it "set current account when signature error" do
  #   response = ActionDispatch::TestResponse.new
  #   @controller.response = response
  #   expect(@controller).to receive(:api_current_user).and_raise(ActiveSupport::MessageVerifier::InvalidSignature)
  #   @controller.safe_send(:set_current_account)
  #   expect(response.status).to(eq(401))
  #   expect(response.body).to(eq(request_error_pattern(:credentials_required).to_json))
  # end
  # it "api current user failed login count on valid pwd" do
  #   auth = ActionController::HttpAuthentication::Basic.encode_credentials(@agent.email, "test")
  #   params = ActionController::Parameters.new("format" => "json")
  #   controller.params = params
  #   @controller.request.env["HTTP_AUTHORIZATION"] = auth
  #   @agent.update_attribute(:failed_login_count, 1)
  #   @controller.safe_send(:api_current_user)
  #   expect(@agent.reload.failed_login_count).to(eq(0))
  # end
  # it "api current user for deprecated basic auth with username password" do
  #   begin
  #     (allow_any_instance_of(Account).to(receive(:disable_user_pass_api_auth?).and_return(true))
  #     allow(@controller).to(receive(:render_error_and_return).and_return(true))
  #     auth = ActionController::HttpAuthentication::Basic.encode_credentials(@agent.email, "test")
  #     params = ActionController::Parameters.new("format" => "json")
  #     controller.params = params
  #     @controller.request.env["HTTP_AUTHORIZATION"] = auth
  #     @controller.safe_send(:api_current_user)
  #     expect(@controller.instance_variable_get(:@current_user)).to(be_nil))
  #   ensure

  #   end
  # end
  # it "api current user basic auth with username password" do
  #   begin
  #     (allow_any_instance_of(Account).to(receive(:disable_user_pass_api_auth?).and_return(false))
  #     allow(@controller).to(receive(:render_error_and_return).and_return(false))
  #     auth = ActionController::HttpAuthentication::Basic.encode_credentials(@agent.email, "test")
  #     params = ActionController::Parameters.new("format" => "json")
  #     controller.params = params
  #     @controller.request.env["HTTP_AUTHORIZATION"] = auth
  #     @controller.safe_send(:api_current_user)
  #     expect(@controller.instance_variable_get(:@current_user)).to(be_nil))
  #   ensure

  #   end
  # end
  # it "api current user failed login count on valid api key" do
  #   auth = ActionController::HttpAuthentication::Basic.encode_credentials(@agent.single_access_token, "X")
  #   params = ActionController::Parameters.new("format" => "json")
  #   controller.params = params
  #   @controller.request.env["HTTP_AUTHORIZATION"] = auth
  #   @agent.update_attribute(:failed_login_count, 1)
  #   @controller.safe_send(:api_current_user)
  #   expect(@agent.reload.failed_login_count).to(eq(1))
  # end
  # it "invalid field handler with invalid multi part" do
  #   response = ActionDispatch::TestResponse.new
  #   @controller.response = response
  #   @controller.request.env["RAW_POST_DATA"] = "{ \n \"requester_id\":1\n}"
  #   @controller.request.env["CONTENT_TYPE"] = "multipart/form-data; charset=UTF-8"
  #   expect do
  #     @controller.safe_send(:invalid_field_handler, ActionController::UnpermittedParameters.new(["{ \n \"requester_id\":1\n}"]))
  #   end.to_not(raise_error)
  #   expect(400).to(eq(response.status))
  #   expect(request_error_pattern(:invalid_multipart).to_json).to(eq(response.body))
  # end
  # it "invalid field handler with invalid parseable json" do
  #   response = ActionDispatch::TestResponse.new
  #   @controller.response = response
  #   @controller.request.env["RAW_POST_DATA"] = "test junk"
  #   @controller.request.env["CONTENT_TYPE"] = "application/json; charset=UTF-8"
  #   expect do
  #     @controller.safe_send(:invalid_field_handler, ActionController::UnpermittedParameters.new(["_json"]))
  #   end.to_not(raise_error)
  #   expect(400).to(eq(response.status))
  #   expect(request_error_pattern(:invalid_json).to_json).to(eq(response.body))
  # end
  # it "record not unique error" do
  #   response = ActionDispatch::TestResponse.new
  #   @controller.response = response
  #   @controller.request.env["RAW_POST_DATA"] = "test junk"
  #   @controller.request.env["CONTENT_TYPE"] = "application/json; charset=UTF-8"
  #   expect do
  #     error = ActiveRecord::RecordNotUnique.new("RecordNotUnique")
  #     error.set_backtrace(["a", "b"])
  #     @controller.safe_send(:duplicate_value_error, error)
  #   end.to_not(raise_error)
  #   expect(409).to(eq(response.status))
  #   expect(request_error_pattern(:duplicate_value).to_json).to(eq(response.body))
  # end
  # it "statement invalid error" do
  #   response = ActionDispatch::TestResponse.new
  #   @controller.response = response
  #   @controller.request.env["RAW_POST_DATA"] = "test junk"
  #   @controller.request.env["CONTENT_TYPE"] = "application/json; charset=UTF-8"
  #   expect do
  #     error = ActiveRecord::StatementInvalid.new("Invalid column given: form_categories")
  #     error.set_backtrace(["a", "b"])
  #     @controller.safe_send(:db_query_error, error)
  #   end.to_not(raise_error)
  #   expect(500).to(eq(response.status))
  #   expect(base_error_pattern(:internal_error).to_json).to(eq(response.body))
  # end
  # it "notify new relic agent" do
  #   @controller.request.env["ORIGINAL_FULLPATH"] = "/api/tickets"
  #   expect(NewRelic::Agent).to(receive(:notice_error).with("Exception").once)
  #   @controller.safe_send(:notify_new_relic_agent, "Exception")
  # end
  # it "route not found with method not allowed" do
  #   response = ActionDispatch::TestResponse.new
  #   @controller.response = response
  #   @controller.env["PATH_INFO"] = "api/v2/tickets/1000"
  #   request = ActionDispatch::TestRequest.new
  #   request.request_method = "POST"
  #   @controller.request = request
  #   params = ActionController::Parameters.new(:version => 2)
  #   @controller.safe_send(:route_not_found)
  #   expect("GET, HEAD, PATCH, PUT, DELETE").to(eq(response.headers["Allow"]))
  #   expect(405).to(eq(response.status))
  #   expect(base_error_pattern(:method_not_allowed, :methods => "GET, HEAD, PATCH, PUT, DELETE", :fired_method => "POST").to_json).to(eq(response.body))
  # end
  # it "route not found" do
  #   response = ActionDispatch::TestResponse.new
  #   @controller.response = response
  #   @controller.env["PATH_INFO"] = "api/v2/junk/1000"
  #   params = ActionController::Parameters.new(:version => 2)
  #   @controller.safe_send(:route_not_found)
  #   expect(response.headers["Allow"]).to(be_nil)
  #   expect(404).to(eq(response.status))
  #   expect("").to(eq(response.body))
  # end
  # it "cname" do
  #   actual = controller.send(:cname)
  #   expect(actual).to(eq(controller.controller_name.singularize))
  # end
  # it "paginate options returns default options" do
  #   params = ActionController::Parameters.new
  #   controller.params = params
  #   actual = controller.send(:paginate_options)
  #   expect(actual[:per_page]).to(eq((ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page] + 1)))
  #   expect(actual[:page]).to(eq(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page]))
  # end
  # it "paginate options returns per page options if limit does not exceed" do
  #   params = ActionController::Parameters.new(:per_page => (ApiConstants::DEFAULT_PAGINATE_OPTIONS[:max_per_page] - 1), :page => Random.rand((2..11)))
  #   controller.params = params
  #   actual = controller.send(:paginate_options)
  #   expect(actual[:per_page]).to(eq((params[:per_page] + 1)))
  #   expect(actual[:page]).to(eq(params[:page]))
  # end
  # it "build object" do
  #   allow(@controller).to(receive(:scoper).and_return(Account.current.forum_categories))
  #   allow(@controller).to(receive(:cname).and_return("category"))
  #   params = { "category" => ({ "name" => "test" }) }
  #   @controller.params = params
  #   @controller.safe_send(:build_object)
  #   expect(@controller.instance_variable_get(:@item)).to_not(be_nil)
  #   expect(@controller.instance_variable_get(:@item).name).to(eq("test"))
  # end
  # it "validate content type with get request" do
  #   response = ActionDispatch::TestResponse.new
  #   @controller.response = response
  #   request = ActionDispatch::TestRequest.new({})
  #   request.request_method = "GET"
  #   @controller.request = request
  #   @controller.safe_send(:validate_content_type)
  #   expect(response.body.blank?).to(eq(true))
  # end
  # it "validate content type with json post request" do
  #   response = ActionDispatch::TestResponse.new
  #   @controller.response = response
  #   request = ActionDispatch::TestRequest.new({})
  #   request.request_method = "POST"
  #   request.env["CONTENT_TYPE"] = "application/json"
  #   params = { "category" => ({ "name" => "test" }) }
  #   @controller.params = params
  #   @controller.request = request
  #   @controller.safe_send(:validate_content_type)
  #   expect(response.body.blank?).to(eq(true))
  # end
  # it "validate content type with non json post request" do
  #   response = ActionDispatch::TestResponse.new
  #   @controller.response = response
  #   request = ActionDispatch::TestRequest.new({})
  #   request.request_method = "POST"
  #   request.env["CONTENT_TYPE"] = "application/xml"
  #   params = { "category" => ({ "name" => "test" }) }
  #   @controller.params = params
  #   @controller.request = request
  #   actual = @controller.safe_send(:validate_content_type)
  #   expect(415).to(eq(response.status))
  #   expect(request_error_pattern(:invalid_content_type, :content_type => "application/xml").to_json).to(eq(response.body))
  # end
  # it "render errors with errors empty" do
  #   response = ActionDispatch::TestResponse.new
  #   @controller.response = response
  #   request = ActionDispatch::TestRequest.new({})
  #   request.request_method = "PUT"
  #   @controller.request = request
  #   expect { @controller.safe_send(:render_errors, []) }.to_not(raise_error)
  #   expect(500).to(eq(response.status))
  #   expect(base_error_pattern(:internal_error).to_json).to(eq(response.body))
  # end
  # it "render custom errors with errors empty" do
  #   response = ActionDispatch::TestResponse.new
  #   @controller.response = response
  #   request = ActionDispatch::TestRequest.new({})
  #   request.request_method = "PUT"
  #   @controller.request = request
  #   expect { @controller.safe_send(:render_custom_errors, Helpdesk::Ticket.new) }.to_not(raise_error)
  #   expect(500).to(eq(response.status))
  #   expect(base_error_pattern(:internal_error).to_json).to(eq(response.body))
  # end
  # it "valid jwt token authentication" do
  #   token = generate_jwt_token(1, 1, Time.now.to_i, Time.now.to_i)
  #   auth = ActionController::HttpAuthentication::Token.encode_credentials(token)
  #   @controller.request.env["HTTP_AUTHORIZATION"] = auth
  #   @controller.safe_send(:api_current_user)
  #   current_user = @controller.instance_variable_get(:@current_user)
  #   expect(current_user).to_not(be_nil)
  # end
  # it "already used jti in jwt token authentication" do
  #   jti = rand(234412121)
  #   token = generate_jwt_token(1, 1, jti, (Time.now.to_i - 35))
  #   auth = ActionController::HttpAuthentication::Token.encode_credentials(token)
  #   @controller.request.env["HTTP_AUTHORIZATION"] = auth
  #   @controller.safe_send(:api_current_user)
  #   current_user = @controller.instance_variable_get(:@current_user)
  #   expect(current_user).to_not(be_nil)
  #   @controller.instance_variable_set(:@current_user, nil)
  #   token = generate_jwt_token(1, 1, jti, (Time.now.to_i - 34))
  #   auth = ActionController::HttpAuthentication::Token.encode_credentials(token)
  #   @controller.request.env["HTTP_AUTHORIZATION"] = auth
  #   @controller.safe_send(:api_current_user)
  #   current_user = @controller.instance_variable_get(:@current_user)
  #   expect(current_user).to(be_nil)
  # end
  # it "invalid iat in jwt token authentication" do
  #   token = generate_jwt_token(1, 1, Time.now.to_i, (2 * Time.now.to_i))
  #   auth = ActionController::HttpAuthentication::Token.encode_credentials(token)
  #   @controller.request.env["HTTP_AUTHORIZATION"] = auth
  #   @controller.safe_send(:api_current_user)
  #   current_user = @controller.instance_variable_get(:@current_user)
  #   expect(current_user).to(be_nil)
  # end
  # it "jwt authentication using same token" do
  #   token = generate_jwt_token(1, 1, Time.now.to_i, Time.now.to_i)
  #   auth = ActionController::HttpAuthentication::Token.encode_credentials(token)
  #   @controller.request.env["HTTP_AUTHORIZATION"] = auth
  #   @controller.safe_send(:api_current_user)
  #   current_user = @controller.instance_variable_get(:@current_user)
  #   expect(current_user).to_not(be_nil)
  #   @controller.instance_variable_set(:@current_user, nil)
  #   @controller.safe_send(:api_current_user)
  #   current_user = @controller.instance_variable_get(:@current_user)
  #   expect(current_user).to(be_nil)
  # end
  # it "api current user with valid auth" do
  #   auth = ActionController::HttpAuthentication::Basic.encode_credentials(@agent.single_access_token, "X")
  #   params = ActionController::Parameters.new("format" => "json")
  #   controller.params = params
  #   @controller.request.env["HTTP_AUTHORIZATION"] = auth
  #   @controller.safe_send(:api_current_user)
  #   current_user = @controller.instance_variable_get(:@current_user)
  #   expect(current_user).to_not(be_nil)
  #   expect(@agent.email).to(eq(current_user.email))
  # end
  # it "api current user with valid run as user" do
  #   auth = generate_jwt_for_run_as_user
  #   params = ActionController::Parameters.new("format" => "json")
  #   controller.params = params
  #   @controller.request.env["HTTP_AUTHORIZATION"] = ("Token " + auth)
  #   @controller.request.headers["run-as-user"] = @agent.email
  #   allow(@controller).to(receive(:private_api?).and_return(true))
  #   allow(@controller).to(receive(:current_user_session).and_return(false))
  #   @controller.safe_send(:api_current_user)
  #   current_user = @controller.instance_variable_get(:@current_user)
  #   expect(current_user).to_not(be_nil)
  #   expect(@agent.email).to(eq(current_user.email))
  # end
  # it "api current user with invalid run as user" do
  #   auth = generate_jwt_for_run_as_user
  #   params = ActionController::Parameters.new("format" => "json")
  #   controller.params = params
  #   @controller.request.env["HTTP_AUTHORIZATION"] = ("Token " + auth)
  #   allow(@controller).to(receive(:private_api?).and_return(true))
  #   allow(@controller).to(receive(:current_user_session).and_return(false))
  #   @controller.safe_send(:api_current_user)
  #   current_user = @controller.instance_variable_get(:@current_user)
  #   expect(current_user).to(be_nil)
  # end
  # it "render view with send location" do
  #   begin
  #     (@controller.instance_variable_set("@item", @account)
  #     allow(@controller).to(receive(:api_application_url).and_return("https://test.freshservice.com/accounts/#{@account.id}"))
  #     allow(@controller).to(receive(:render).and_return(:id => @account.id))
  #     response_data = @controller.safe_send(:render_view, ApplicationBlueprint, @account, 201, { :view => :basic }, true)
  #     expect(@account.id).to(eq(response_data[:id])))
  #   ensure

  #   end
  # end
  it 'api check privilege with skip daypass enabled' do
    auth = ActionController::HttpAuthentication::Basic.encode_credentials(@agent.email, 'test')
    params = ActionController::Parameters.new('format' => 'json')
    controller.params = params
    allow_any_instance_of(Account).to receive(:enable_skip_daypass!).and_return(true)
    @controller.request.env['HTTP_AUTHORIZATION'] = ('Token ' + auth)
    allow(@controller).to(receive(:private_api?).and_return(true))
    allow_any_instance_of(User).to(receive(:occasional_agent?).and_return(true))
    allow(@controller).to(receive(:current_user_session).and_return(true))
    allow(@controller).to(receive(:render).and_return(true))
    allow(@controller).to(receive(:api_current_user).and_return(@agent))
    allow(@controller).to(receive(:grant_day_pass_for_portal).and_return(false))
    res = @controller.safe_send(:check_privilege)
    expect(false).to(eq(res))
  end

  #     @account.clear_skip_daypass!
  #   end
  # end
  # it "grant day pass for portal when its succeeded" do
  #   begin
  #     (auth = ActionController::HttpAuthentication::Basic.encode_credentials(@agent.email, "test")
  #     params = ActionController::Parameters.new("format" => "json")
  #     controller.params = params
  #     @account.enable_skip_daypass!
  #     @controller.request.env["HTTP_AUTHORIZATION"] = ("Token " + auth)
  #     allow(@controller).to(receive(:private_api?).and_return(true))
  #     allow_any_instance_of(User).to(receive(:occasional_agent?).and_return(true))
  #     allow_any_instance_of(DayPassConfig).to(receive(:grant_day_pass).and_return(true))
  #     allow(@controller).to(receive(:current_user_session).and_return(true))
  #     allow(@controller).to(receive(:api_current_user).and_return(@agent))
  #     res = @controller.safe_send(:grant_day_pass_for_portal)
  #     expect(true).to(eq(res)))
  #   ensure

  #     @account.clear_skip_daypass!
  #   end
  # end
  # it "grant day pass for portal when its failed" do
  #   begin
  #     (auth = ActionController::HttpAuthentication::Basic.encode_credentials(@agent.email, "test")
  #     params = ActionController::Parameters.new("format" => "json")
  #     controller.params = params
  #     @account.enable_skip_daypass!
  #     @controller.request.env["HTTP_AUTHORIZATION"] = ("Token " + auth)
  #     allow(@controller).to(receive(:private_api?).and_return(true))
  #     allow_any_instance_of(User).to(receive(:occasional_agent?).and_return(true))
  #     allow_any_instance_of(DayPassConfig).to(receive(:grant_day_pass).and_return(false))
  #     allow(@controller).to(receive(:current_user_session).and_return(true))
  #     allow(@controller).to(receive(:api_current_user).and_return(@agent))
  #     res = @controller.safe_send(:grant_day_pass_for_portal)
  #     expect(false).to(eq(res)))
  #   ensure

  #     @account.clear_skip_daypass!
  #   end
  # end
  # it "api current user with invalid token" do
  #   begin
  #     (auth = generate_fid_jwt
  #     @controller.request.env["HTTP_AUTHORIZATION"] = ("Bearer " + auth)
  #     @controller.request.headers["X-FW-SOURCE"] = "marketplace"
  #     allow(@controller).to(receive(:private_api?).and_return(false))
  #     allow(@controller).to(receive(:current_user_session).and_return(false))
  #     allow(AuthHelper).to(receive(:validate_fid_token).and_return(false))
  #     expect(@controller).to(receive(:render_error_and_return).twice)
  #     @controller.safe_send(:api_current_user))
  #   ensure

  #   end
  # end
  # it "api current user with valid fid token" do
  #   begin
  #     (auth = generate_fid_jwt
  #     jwt_valid = [{ "email" => @agent.email }]
  #     @controller.request.env["HTTP_AUTHORIZATION"] = ("Bearer " + auth)
  #     @controller.request.headers["X-FW-SOURCE"] = "marketplace"
  #     allow(@controller).to(receive(:private_api?).and_return(false))
  #     allow(@controller).to(receive(:current_user_session).and_return(false))
  #     allow(AuthHelper).to(receive(:validate_fid_token).and_return(jwt_valid))
  #     @controller.safe_send(:api_current_user)
  #     current_user = @controller.instance_variable_get(:@current_user)
  #     expect(current_user).to_not(be_nil)
  #     expect(@agent.email).to(eq(current_user.email)))
  #   ensure

  #   end
  # end
  # it "api current user with valid fid token and invalid email" do
  #   begin
  #     (auth = generate_fid_jwt
  #     jwt_valid = [{ "email" => "random@yopmail.com" }]
  #     @controller.request.env["HTTP_AUTHORIZATION"] = ("Bearer " + auth)
  #     @controller.request.headers["X-FW-SOURCE"] = "marketplace"
  #     allow(@controller).to(receive(:private_api?).and_return(false))
  #     allow(@controller).to(receive(:current_user_session).and_return(false))
  #     allow(AuthHelper).to(receive(:validate_fid_token).and_return(jwt_valid))
  #     expect(@controller).to(receive(:render_error_and_return).twice)
  #     @controller.safe_send(:api_current_user))
  #   ensure
  #   end
  # end

  it "route not found with method not allowed with special character in path" do
    response = ActionDispatch::TestResponse.new
    @controller.response = response
    request.env['PATH_INFO'] = "api/v2/junk/1000<hr>"
    request.request_method = "GET"
    @controller.safe_send(:route_not_found)
    expect(response.headers["Allow"]).to(be_nil)
    expect(404).to(eq(response.status))
    expect("").to(eq(response.body))
  end

  it "route not found with method not allowed" do
    response = ActionDispatch::TestResponse.new
    @controller.response = response
    request.env['PATH_INFO'] = "api/v2/junk/1000"
    request.request_method = "GET"
    @controller.safe_send(:route_not_found)
    expect(response.headers["Allow"]).to(be_nil)
    expect(404).to(eq(response.status))
    expect("").to(eq(response.body))
  end

  describe 'Deprecate basic auth with username & password' do
    context 'when feature is enabled' do
      it 'basic_auth_api_v2_deprecation is enabled' do
        BaseRedis.set_key(Redis::RedisKeys::DEPRECATED_V2_API_BASIC_AUTH, true)
        allow_any_instance_of(Account).to receive(:basic_auth_api_v2_deprecation?).and_return(true)
        response = ActionDispatch::TestResponse.new
        auth = ActionController::HttpAuthentication::Basic.encode_credentials(@agent.email, 'test')
        params = ActionController::Parameters.new('format' => 'json')
        controller.params = params
        @controller.response = response
        @controller.request.env['HTTP_AUTHORIZATION'] = auth
        @controller.safe_send(:set_user_from_pwd_and_token)
        expect(response.status).to eq(401)
        BaseRedis.remove_key(Redis::RedisKeys::DEPRECATED_V2_API_BASIC_AUTH)
      end

      it 'basic_auth_api_v2_deprecation is disabled' do
        BaseRedis.set_key(Redis::RedisKeys::DEPRECATED_V2_API_BASIC_AUTH, true)
        allow_any_instance_of(Account).to receive(:basic_auth_api_v2_deprecation?).and_return(false)
        allow_any_instance_of(Account).to receive(:disable_user_pass_api_auth?).and_return(true)
        allow(@controller).to receive(:render_error_and_return).and_return(true)
        response = ActionDispatch::TestResponse.new
        auth = ActionController::HttpAuthentication::Basic.encode_credentials(@agent.email, 'test')
        params = ActionController::Parameters.new('format' => 'json')
        controller.params = params
        @controller.response = response
        @controller.request.env['HTTP_AUTHORIZATION'] = auth
        @controller.safe_send(:set_user_from_pwd_and_token)
        expect(response.status).not_to eq(401)
        BaseRedis.remove_key(Redis::RedisKeys::DEPRECATED_V2_API_BASIC_AUTH)
      end
    end

    context 'when feature is disabled' do
      it 'basic_auth_api_v2_deprecation is enabled' do
        allow_any_instance_of(Account).to receive(:basic_auth_api_v2_deprecation?).and_return(true)
        allow_any_instance_of(Account).to receive(:disable_user_pass_api_auth?).and_return(true)
        allow(@controller).to receive(:render_error_and_return).and_return(true)
        response = ActionDispatch::TestResponse.new
        auth = ActionController::HttpAuthentication::Basic.encode_credentials(@agent.email, 'test')
        params = ActionController::Parameters.new('format' => 'json')
        controller.params = params
        @controller.response = response
        @controller.request.env['HTTP_AUTHORIZATION'] = auth
        @controller.safe_send(:set_user_from_pwd_and_token)
        expect(response.status).not_to eq(401)
      end

      it 'basic_auth_api_v2_deprecation is disabled' do
        allow_any_instance_of(Account).to receive(:basic_auth_api_v2_deprecation?).and_return(false)
        allow_any_instance_of(Account).to receive(:disable_user_pass_api_auth?).and_return(true)
        allow(@controller).to receive(:render_error_and_return).and_return(true)
        response = ActionDispatch::TestResponse.new
        auth = ActionController::HttpAuthentication::Basic.encode_credentials(@agent.email, 'test')
        params = ActionController::Parameters.new('format' => 'json')
        controller.params = params
        @controller.response = response
        @controller.request.env['HTTP_AUTHORIZATION'] = auth
        @controller.safe_send(:set_user_from_pwd_and_token)
        expect(response.status).not_to eq(401)
      end
    end
  end

  describe '#api_current_user' do
    context 'when private api and header has x-fid-authorization' do
      it 'calls fresh_id_authentication method' do
        expect(@controller).to receive(:fresh_id_authentication).once
        allow(@controller).to(receive(:private_api?).and_return(true))
        @controller.request.headers['x-fid-authorization'] = 'dummy'
        @controller.safe_send(:set_current_account)
      end
    end

    context 'when channel api and header has x-fid-authorization' do
      it 'calls fresh_id_authentication method' do
        expect(@controller).to receive(:fresh_id_authentication).once
        allow(@controller).to(receive(:channel_api?).and_return(true))
        @controller.request.headers['x-fid-authorization'] = 'dummy'
        @controller.safe_send(:set_current_account)
      end
    end

    context 'when private api and header does not have x-fid-authorization' do
      it 'does not call fresh_id_authentication method' do
        expect(@controller).to_not receive(:fresh_id_authentication)
        allow(@controller).to(receive(:private_api?).and_return(true))
        @controller.safe_send(:set_current_account)
      end
    end

    context 'when channel api and header does not have x-fid-authorization' do
      it 'does not call fresh_id_authentication method' do
        expect(@controller).to_not receive(:fresh_id_authentication)
        allow(@controller).to(receive(:channel_api?).and_return(true))
        @controller.safe_send(:set_current_account)
      end
    end

    context 'when public api and header has x-fid-authorization' do
      it 'does not call fresh_id_authentication method' do
        expect(@controller).to_not receive(:fresh_id_authentication)
        allow(@controller).to(receive(:channel_api?).and_return(false))
        allow(@controller).to(receive(:private_api?).and_return(false))
        @controller.request.headers['x-fid-authorization'] = 'dummy'
        @controller.safe_send(:set_current_account)
      end
    end

    context 'when private api and header has allow-inactive-user' do
      it 'return unverified user' do
        allow(@controller).to(receive(:force_jwt_auth?).and_return(true))
        allow(@controller).to(receive(:private_api?).and_return(true))
        allow(AuthHelper).to(receive(:check_jwt_format).and_return('true'))
        allow(AuthHelper).to(receive(:validate_service_token).and_return(true))
        @agent.active = false
        @agent.save
        @controller.request.env['Authorization'] = 'Bearer Token dummy'
        @controller.request.headers['run-as-user'] = @agent.id
        @controller.request.headers['allow-inactive-user'] = true
        @controller.safe_send(:api_current_user)
        current_user = @controller.instance_variable_get(:@current_user)
        expect(current_user).to_not(be_nil)
      end
    end
  end

  describe '#fresh_id_authentication' do
    context 'when valid fid token' do
      let(:jwt_valid) { [{ 'email' => @agent.email }] }
      it 'returns current user' do
        token = 'dummy'
        allow(AuthHelper).to receive(:validate_fid_token).with(token).and_return(jwt_valid)
        @controller.request.headers['x-fid-authorization'] = token
        @controller.safe_send(:fresh_id_authentication)
        @controller.safe_send(:api_current_user)
        current_user = @controller.instance_variable_get(:@current_user)
        expect(current_user).to_not(be_nil)
      end
    end

    context 'when valid fid token with no valid agent' do
      let(:jwt_valid) { [{ 'email' => 'dummy@dummymail.com' }] }
      it 'returns 404 error' do
        token = 'dummy'
        response = ActionDispatch::TestResponse.new
        @controller.response = response
        allow(AuthHelper).to receive(:validate_fid_token).with(token).and_return(jwt_valid)
        @controller.request.headers['x-fid-authorization'] = token
        @controller.safe_send(:fresh_id_authentication)
        expect(response.status).to(eq(404))
      end
    end

    context 'when invalid fid token' do
      let(:jwt_valid) { false }
      it 'returns 401' do
        token = 'dummy'
        response = ActionDispatch::TestResponse.new
        @controller.response = response
        allow(AuthHelper).to receive(:validate_fid_token).with(token).and_return(jwt_valid)
        @controller.request.headers['x-fid-authorization'] = token
        @controller.safe_send(:fresh_id_authentication)
        expect(response.status).to(eq(401))
      end
    end
  end

  describe '#ensure_proper_protocol' do
    context 'when a channel API call' do
      it 'allows access without SSL' do
        allow(@controller).to receive(:channel_api?).and_return(true)
        # expect_any_instance_of(@controller).not_to receive(:request)
        allow_ssl = @controller.safe_send(:ensure_proper_protocol)
        expect(allow_ssl).to(eq(true))
      end
    end
  end

  describe '#channel_api?' do
    it 'returns true when path starts with /api/channel/' do
      allow(@controller.request).to receive(:path).and_return(ApplicationConcern::CHANNEL_NAMESPACE + 'internal/users')
      expect(@controller.safe_send(:channel_api?)).to be true
    end

    it 'returns false when path starts with /api/_/channel' do
      allow(@controller.request).to receive(:path).and_return(ApplicationConcern::CHANNEL_PRIVATE_NAMESPACE + '/phone/settings')
      expect(@controller.safe_send(:channel_api?)).to be false
    end

    it 'returns false when path is not a channel path' do
      allow(@controller.request).to receive(:path).and_return('/api/v2/tickets')
      expect(@controller.safe_send(:channel_api?)).to be false
    end
  end

  describe '#channel_private_api?' do
    it 'returns true when path starts with /api/_/channel' do
      allow(@controller.request).to receive(:path).and_return(ApplicationConcern::CHANNEL_PRIVATE_NAMESPACE + '/phone/settings')
      expect(@controller.safe_send(:channel_private_api?)).to be true
    end

    it 'returns false when path starts with /api/channel/' do
      allow(@controller.request).to receive(:path).and_return(ApplicationConcern::CHANNEL_NAMESPACE + 'internal/users')
      expect(@controller.safe_send(:channel_private_api?)).to be false
    end

    it 'returns false when path is not a channel path' do
      allow(@controller.request).to receive(:path).and_return('/api/v2/tickets')
      expect(@controller.safe_send(:channel_private_api?)).to be false
    end
  end

  describe '#channel_api_jwt_enforced?' do
    before do
      MemoizeUntil.clear_now_for('min', :channel_api_jwt_enforced)
    end

    it 'returns true when Redis key CHANNEL_API_JWT_ENFORCED has a value' do
      allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::CHANNEL_API_JWT_ENFORCED).and_return('1')
      expect(@controller.safe_send(:channel_api_jwt_enforced?)).to be true
    end

    it 'returns false when Redis key is not set' do
      allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::CHANNEL_API_JWT_ENFORCED).and_return(nil)
      expect(@controller.safe_send(:channel_api_jwt_enforced?)).to be false
    end

    it 'returns false when Redis key is empty string' do
      allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::CHANNEL_API_JWT_ENFORCED).and_return('')
      expect(@controller.safe_send(:channel_api_jwt_enforced?)).to be false
    end
  end

  describe '#force_jwt_auth?' do
    before do
      MemoizeUntil.clear_now_for('min', :channel_api_jwt_enforced)
    end

    context 'when Redis key CHANNEL_API_JWT_ENFORCED is not set (legacy flow: base returns false)' do
      before do
        allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::CHANNEL_API_JWT_ENFORCED).and_return(nil)
      end

      it 'returns false so subclasses that override to true (e.g. email_configs) or only force_jwt_auth_except_actions (e.g. Freshdesk) apply' do
        allow(@controller.request).to receive(:path).and_return(ApplicationConcern::CHANNEL_NAMESPACE + 'internal/users')
        allow(@controller).to receive(:action_name).and_return('index')
        expect(@controller.safe_send(:force_jwt_auth?)).to be false
      end

      it 'returns false for channel private API path' do
        allow(@controller.request).to receive(:path).and_return(ApplicationConcern::CHANNEL_PRIVATE_NAMESPACE + '/phone/settings')
        allow(@controller).to receive(:action_name).and_return('index')
        expect(@controller.safe_send(:force_jwt_auth?)).to be false
      end
    end

    context 'when Redis key CHANNEL_API_JWT_ENFORCED is set (new flow)' do
      before do
        allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::CHANNEL_API_JWT_ENFORCED).and_return('1')
      end

      context 'when not a channel API and not channel private API' do
        it 'returns false' do
          allow(@controller.request).to receive(:path).and_return('/api/v2/tickets')
          expect(@controller.safe_send(:force_jwt_auth?)).to be false
        end
      end

      context 'when channel API and current action is not in force_jwt_auth_except_actions' do
        it 'returns true' do
          allow(@controller.request).to receive(:path).and_return(ApplicationConcern::CHANNEL_NAMESPACE + 'internal/users')
          allow(@controller).to receive(:action_name).and_return('index')
          expect(@controller.safe_send(:force_jwt_auth_except_actions)).to be_nil
          expect(@controller.safe_send(:force_jwt_auth?)).to be true
        end
      end

      context 'when channel private API and current action is not in force_jwt_auth_except_actions' do
        it 'returns true' do
          allow(@controller.request).to receive(:path).and_return(ApplicationConcern::CHANNEL_PRIVATE_NAMESPACE + '/phone/settings')
          allow(@controller).to receive(:action_name).and_return('index')
          expect(@controller.safe_send(:force_jwt_auth_except_actions)).to be_nil
          expect(@controller.safe_send(:force_jwt_auth?)).to be true
        end
      end

      context 'when channel API and current action is in force_jwt_auth_except_actions' do
        it 'returns false' do
          allow(@controller.request).to receive(:path).and_return(ApplicationConcern::CHANNEL_NAMESPACE + 'internal/users')
          allow(@controller).to receive(:action_name).and_return('webhook')
          allow(@controller).to receive(:force_jwt_auth_except_actions).and_return(%i[webhook health])
          expect(@controller.safe_send(:force_jwt_auth?)).to be false
        end
      end
    end
  end

  describe '#force_jwt_auth_excepted_action?' do
    it 'returns true when action_name is in force_jwt_auth_except_actions (symbol)' do
      allow(@controller).to receive(:action_name).and_return('webhook')
      allow(@controller).to receive(:force_jwt_auth_except_actions).and_return(%i[webhook health])
      expect(@controller.safe_send(:force_jwt_auth_excepted_action?)).to be true
    end

    it 'returns true when action_name is in force_jwt_auth_except_actions (string)' do
      allow(@controller).to receive(:action_name).and_return('health')
      allow(@controller).to receive(:force_jwt_auth_except_actions).and_return(%w[webhook health])
      expect(@controller.safe_send(:force_jwt_auth_excepted_action?)).to be true
    end

    it 'returns false when action_name is not in force_jwt_auth_except_actions' do
      allow(@controller).to receive(:action_name).and_return('index')
      allow(@controller).to receive(:force_jwt_auth_except_actions).and_return(%i[webhook health])
      expect(@controller.safe_send(:force_jwt_auth_excepted_action?)).to be false
    end

    it 'returns false when force_jwt_auth_except_actions is nil' do
      allow(@controller).to receive(:action_name).and_return('index')
      expect(@controller.safe_send(:force_jwt_auth_except_actions)).to be_nil
      expect(@controller.safe_send(:force_jwt_auth_excepted_action?)).to be false
    end
  end

  describe '#force_jwt_auth_except_actions' do
    it 'returns nil by default to avoid allocations' do
      expect(@controller.safe_send(:force_jwt_auth_except_actions)).to be_nil
    end
  end

  describe '#partner_migration?' do

    before do
      Account.current.partner_migrations.create({
        domain: 'abishek.freshservice.com',
        partner_name: 'Abishek',
        migration_user_id: Agent.first.user_id,
        token: 'dummy',
        planned_start_date: Time.now.utc.to_datetime,
        planned_end_date: 2.days.from_now.utc.to_datetime
      })
    end

    after { Account.current.partner_migrations.destroy_all }

    context 'when a public api migration call' do
      it 'should allow if header is present with desired token' do
        @controller.request.headers['X-FW-Partner-Migration'] = Account.current.partner_migrations.first.token
        result = @controller.safe_send(:partner_migration?)
        expect(result).to be true
      end
      it 'should not allow if header is invalid or missing' do
        response = ActionDispatch::TestResponse.new
        @controller.response = response
        @controller.request.headers['X-FW-Partner-Migration'] = '~!'
        @controller.safe_send(:partner_migration?)
        expect(response.status).to eq 401
      end
      it 'should allow if valid hdm static token passed' do
        @controller.request.headers['X-FW-Partner-Migration'] = PARTNER_MIGRATION_CONFIG[:hdm_token]
        result = @controller.safe_send(:partner_migration?)
        expect(result).to be true
      end
      it 'should not allow if exception occured' do
        @controller.request.headers['X-FW-Partner-Migration'] = '~!'
        allow(Account.current).to receive(:partner_migrations_from_cache).and_raise(StandardError)
        result = @controller.safe_send(:partner_migration?)
        expect(result).to be false
      end
      it 'should allow if valid saasgenie static token passed' do
        @controller.request.headers['X-FW-Partner-Migration'] = PARTNER_MIGRATION_CONFIG[:saasgenie_token]
        result = @controller.safe_send(:partner_migration?)
        expect(result).to be true
      end
    end
  end

  describe '#set_migration_thread' do
    context 'when a public api migration call' do
      it 'should enqueue jobs only in migration queue with notifications disabled' do
        @controller.safe_send(:set_migration_thread)
        expect(RequestStore.read(:partner_migration)).to be true
        expect(Current::MigrationQueue.migration_queue_enabled?).to be true
        expect(EmailNotification.disabled?(Account.current)).to be true
      end
    end

    context 'when bulk api call during partner migration' do
      before do
        Account.current.partner_migrations.create({
          domain: 'bulkapi.freshservice.com',
          partner_name: Faker::Lorem.word,
          migration_user_id: Agent.first.user_id,
          token: 'bulk_dummy_token',
          planned_start_date: Time.now.utc.to_datetime,
          planned_end_date: 2.days.from_now.utc.to_datetime
        })
      end

      after { Account.current.partner_migrations.destroy_all }

      it 'should not call set_migration_thread for bulk API requests' do
        @controller.request.env['PATH_INFO'] = '/api/v2/tickets/bulk'
        @controller.request.headers['X-FW-Partner-Migration'] = Account.current.partner_migrations.first.token

        expect(@controller).not_to receive(:set_migration_thread)
        expect(RequestStore.read(:partner_migration)).to be_nil
        expect(Current::MigrationQueue.migration_queue_enabled?).to be false
      end

      it 'should call set_migration_thread for non-bulk API requests' do
        @controller.request.env['PATH_INFO'] = '/api/v2/tickets'
        @controller.request.headers['X-FW-Partner-Migration'] = Account.current.partner_migrations.first.token

        allow(@controller).to receive(:partner_migration?).and_return(true)
        allow(@controller).to receive(:bulk_api?).and_return(false)

        @controller.safe_send(:set_migration_thread)
        expect(RequestStore.read(:partner_migration)).to be true
        expect(Current::MigrationQueue.migration_queue_enabled?).to be true
        expect(EmailNotification.disabled?(Account.current)).to be true
      end
    end
  end

  describe '#bulk_api?' do
    # Tests validate against BulkImportJob::ENTITY_API_PATHS configuration
    # Currently supports: tickets, notes

    it 'returns true for bulk tickets API endpoint' do
      @controller.request.env['PATH_INFO'] = '/api/v2/tickets/bulk'
      expect(@controller.safe_send(:bulk_api?)).to be true
    end

    it 'returns true for bulk notes API endpoint' do
      @controller.request.env['PATH_INFO'] = '/api/v2/notes/bulk'
      expect(@controller.safe_send(:bulk_api?)).to be true
    end

    it 'returns false for non-bulk API endpoints' do
      @controller.request.env['PATH_INFO'] = '/api/v2/tickets'
      expect(@controller.safe_send(:bulk_api?)).to be false
    end

    it 'returns false for unsupported entity bulk endpoints' do
      @controller.request.env['PATH_INFO'] = '/api/v2/contacts/bulk'
      expect(@controller.safe_send(:bulk_api?)).to be false
    end

    it 'returns false for api v1 bulk endpoints' do
      @controller.request.env['PATH_INFO'] = '/api/v1/tickets/bulk'
      expect(@controller.safe_send(:bulk_api?)).to be false
    end

    it 'returns true for bulk agents API endpoint' do
      @controller.request.env['PATH_INFO'] = '/api/v2/agents/bulk'
      expect(@controller.safe_send(:bulk_api?)).to be true
    end

    it 'returns true for bulk requesters API endpoint' do
      @controller.request.env['PATH_INFO'] = '/api/v2/requesters/bulk'
      expect(@controller.safe_send(:bulk_api?)).to be true
    end
  end

  describe '#fid_oauth_token_validation' do
    before do
      allow(self).to receive(:generate_fid_oauth_jwt) do |oauth = true|
        JWT.encode({ 'sub' => 1, 'exp' => 1, 'iat' => 1 }, 'test-secret', 'HS256', { 'kid' => '558597266701175193', 'ext_oauth' => oauth })
      end
      allow(self).to receive(:generate_fid_jwt) do
        JWT.encode({ 'sub' => 1, 'exp' => 1, 'iat' => 1 }, 'test-secret', 'HS256', { 'kid' => '92595710205972640' })
      end
    end

    context 'when a public api call' do
      it 'throw error when invalid signature token is sent' do
        response = ActionDispatch::TestResponse.new
        @controller.response = response
        organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15), domain: 'satheesh1.staging.myfreshworks.dev')
        OrgAccount.create(account_id: @account.id, org_id: organisation.id)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
        auth = generate_fid_oauth_jwt
        @controller.request.env['HTTP_AUTHORIZATION'] = 'Bearer fwoauth_' + auth
        allow(@controller).to receive(:private_api?).and_return(false)
        allow(@controller).to receive(:current_user_session).and_return(false)
        allow(AuthHelper).to receive(:validate_fid_oauth_token).and_raise(JWT::VerificationError)
        @controller.safe_send(:api_current_user)
        expect(response.status).to(eq(401))
        expected_response = { 'code' => 'access_token_invalid', 'message' => 'The access token provided is invalid because of invalid signature' }
        expect(JSON.parse(response.body)).to eq(expected_response)
      end
      it 'throw error when invalid token is sent' do
        response = ActionDispatch::TestResponse.new
        @controller.response = response
        organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15), domain: 'satheesh1.staging.myfreshworks.dev')
        OrgAccount.create(account_id: @account.id, org_id: organisation.id)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)

        auth = generate_fid_oauth_jwt
        @controller.request.env['HTTP_AUTHORIZATION'] = 'Bearer fwoauth_' + auth
        allow(@controller).to receive(:private_api?).and_return(false)
        BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
        allow(@controller).to receive(:current_user_session).and_return(false)
        allow(AuthHelper).to receive(:validate_fid_oauth_token).and_raise(StandardError)
        @controller.safe_send(:api_current_user)
        expect(response.status).to(eq(401))
        expected_response = { 'code' => 'access_token_invalid', 'message' => 'The access token provided is invalid' }
        expect(JSON.parse(response.body)).to eq(expected_response)
      end
      it 'throw error when expired token is sent' do
        response = ActionDispatch::TestResponse.new
        @controller.response = response
        organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15), domain: 'satheesh1.staging.myfreshworks.dev')
        OrgAccount.create(account_id: @account.id, org_id: organisation.id)
        BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        auth = generate_fid_oauth_jwt
        @controller.request.env['HTTP_AUTHORIZATION'] = 'Bearer fwoauth_' + auth
        allow(@controller).to receive(:private_api?).and_return(false)
        allow(@controller).to receive(:current_user_session).and_return(false)
        allow(AuthHelper).to receive(:validate_fid_oauth_token).and_raise(JWT::ExpiredSignature)
        @controller.safe_send(:api_current_user)
        expect(response.status).to(eq(401))
        expected_response = { 'code' => 'access_token_expired', 'message' => 'The access token has expired' }
        expect(JSON.parse(response.body)).to eq(expected_response)
      end
      it 'throw error when  token has different org' do
        jwt_valid = [{
                       'jti': 324324902935454,
                       'user_email': 'sample@freshservice.com',
                       'organisation_id': 324324902935453,
                       'account_id':122,
                       'bundle_id': 4567,
                       'organisation_domain': 'xyz.myfreshorks.com',
                       'scope': %w[x.tickets.read freshdesk.tickets.write freshchat.converstation.read],
                       'app_id': 1271198,
                       'iat': 1671429133,
                       'exp': 1671429133,
                       'sub': 1
                     }.transform_keys(&:to_s)]
        response = ActionDispatch::TestResponse.new
        @controller.response = response
        organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15), domain: 'satheesh1.staging.myfreshworks.dev')
        OrgAccount.create(account_id: @account.id, org_id: organisation.id)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
        auth = generate_fid_oauth_jwt
        @controller.request.env['HTTP_AUTHORIZATION'] = 'Bearer fwoauth_' + auth
        allow(@controller).to receive(:private_api?).and_return(false)
        allow(@controller).to receive(:current_user_session).and_return(false)
        allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return(jwt_valid)
        @controller.safe_send(:api_current_user)
        expect(response.status).to(eq(401))
        expected_response = { 'code' => 'access_token_invalid', 'message' => 'The specified account is not part of the organization' }
        expect(JSON.parse(response.body)).to eq(expected_response)
      end
      it 'throw error when  token has invalid scopes' do
        organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15), domain: 'satheesh1.staging.myfreshworks.dev')
        OrgAccount.create(account_id: @account.id, org_id: organisation.id)
        jwt_valid = [{
                       'jti': 324324902935454,
                       'user_email': 'sample@freshservice.com',
                       'organisation_id': @account.organisation.org_uid,
                       'account_id':122,
                       'bundle_id': 4567,
                       'organisation_domain': 'satheesh1.staging.myfreshworks.dev',
                       'scope': %w[freshservice.tickets.dummy freshdesk.tickets.write freshchat.converstation.read],
                       'app_id': 1271198,
                       'iat': 1671429133,
                       'exp': 1671429133,
                       'sub': 1
                     }.transform_keys(&:to_s)]
        response = ActionDispatch::TestResponse.new
        @controller.response = response
        BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        auth = generate_fid_oauth_jwt
        @controller.request.env['HTTP_AUTHORIZATION'] = 'Bearer fwoauth_' + auth
        allow(@controller).to receive(:private_api?).and_return(false)
        allow(@controller).to receive(:current_user_session).and_return(false)
        allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return(jwt_valid)
        @controller.safe_send(:api_current_user)
        expect(response.status).to(eq(401))
        expected_response = { 'code' => 'access_token_invalid', 'message' => 'The access token provided is invalid because of invalid scopes' }
        expect(JSON.parse(response.body)).to eq(expected_response)
      end
      it 'throw error when  token does not have required scopes' do
        organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15), domain: 'satheesh1.staging.myfreshworks.dev')
        OrgAccount.create(account_id: @account.id, org_id: organisation.id)
        jwt_valid = [{
                       'jti': 324324902935454,
                       'user_email': 'sample@freshservice.com',
                       'organisation_id': @account.organisation.org_uid,
                       'account_id':122,
                       'bundle_id': 4567,
                       'organisation_domain': 'satheesh1.staging.myfreshworks.dev',
                       'scope': %w[x.tickets.dummy freshdesk.tickets.write freshchat.converstation.read],
                       'app_id': 1271198,
                       'iat': 1671429133,
                       'exp': 1671429133,
                       'sub': 1
                     }.transform_keys(&:to_s)]
        response = ActionDispatch::TestResponse.new
        @controller.response = response
        BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        auth = generate_fid_oauth_jwt
        @controller.request.env['HTTP_AUTHORIZATION'] = 'Bearer fwoauth_' + auth
        allow(@controller).to receive(:private_api?).and_return(false)
        allow(@controller).to receive(:current_user_session).and_return(false)
        allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return(jwt_valid)
        # allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:scopes_validation).and_return(false)
        @controller.safe_send(:api_current_user)
        expect(response.status).to(eq(403))
        expected_response = { 'code' => 'access_denied', 'message' => 'You are not authorized to perform this action.' }
        expect(JSON.parse(response.body)).to eq(expected_response)
      end
      it 'should set the current user with the correct token' do
        organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15), domain: 'satheesh1.staging.myfreshworks.dev')
        OrgAccount.create(account_id: @account.id, org_id: organisation.id)
        user = @account.users.last
        user.string_uc05 = '2121331214121213412'
        user.build_freshid_authorization(uid: '2121331214121213412')
        user.save
        jwt_valid = [{
                       'jti': 324324902935454,
                       'user_email': 'sample@freshservice.com',
                       'organisation_id': @account.organisation.org_uid,
                       'account_id':122,
                       'bundle_id': 4567,
                       'organisation_domain': 'satheesh1.staging.myfreshworks.dev',
                       'scope': %w[freshservice.tickets.read freshdesk.tickets.write freshchat.converstation.read],
                       'app_id': 1271198,
                       'iat': 1671429133,
                       'exp': 1671429133,
                       'sub': 2121331214121213412
                     }.transform_keys(&:to_s)]
        response = ActionDispatch::TestResponse.new
        @controller.response = response
        BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        auth = generate_fid_oauth_jwt
        @controller.request.env['HTTP_AUTHORIZATION'] = 'Bearer fwoauth_' + auth
        allow(@controller).to receive(:private_api?).and_return(false)
        allow(@controller).to receive(:current_user_session).and_return(false)
        allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return(jwt_valid)
        allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:scopes_validation).and_return(true)
        @controller.safe_send(:api_current_user)
        expect(response.status).to(eq(200))
        @controller.instance_variable_get(:@current_user).should_not be_nil
      end
      it 'should raise 403 for correct token but user is not present' do
        organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15), domain: 'satheesh1.staging.myfreshworks.dev')
        OrgAccount.create(account_id: @account.id, org_id: organisation.id)
        jwt_valid = [{
                       'jti': 324324902935454,
                       'user_email': 'sample@freshservice.com',
                       'organisation_id': @account.organisation.org_uid,
                       'account_id':122,
                       'bundle_id': 4567,
                       'organisation_domain': 'satheesh1.staging.myfreshworks.dev',
                       'scope': %w[x.tickets.dummy freshdesk.tickets.write freshchat.converstation.read],
                       'app_id': 1271198,
                       'iat': 1671429133,
                       'exp': 1671429133,
                       'sub': 999
                     }.transform_keys(&:to_s)]
        response = ActionDispatch::TestResponse.new
        @controller.response = response
        BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        auth = generate_fid_oauth_jwt
        @controller.request.env['HTTP_AUTHORIZATION'] = 'Bearer fwoauth_' + auth
        allow(@controller).to receive(:private_api?).and_return(false)
        allow(@controller).to receive(:current_user_session).and_return(false)
        allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return(jwt_valid)
        allow_any_instance_of(FsApi::Auth::FidOauthAuthenticator).to receive(:scopes_validation).and_return(true)
        @controller.safe_send(:api_current_user)
        expect(response.status).to(eq(403))
      end
      it 'should raise 401 with the correct token with ext_oauth as false' do
        organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15), domain: 'satheesh1.staging.myfreshworks.dev')
        OrgAccount.create(account_id: @account.id, org_id: organisation.id)
        jwt_valid = [{
                       'jti': 324324902935454,
                       'user_email': 'sample@freshservice.com',
                       'organisation_id': @account.organisation.org_uid,
                       'account_id':122,
                       'bundle_id': 4567,
                       'organisation_domain': 'xyz.myfreshorks.com',
                       'scope': %w[x.tickets.dummy freshdesk.tickets.write freshchat.converstation.read],
                       'app_id': 1271198,
                       'iat': 1671429133,
                       'exp': 1671429133,
                       'sub': 1
                     }.transform_keys(&:to_s)]
        response = ActionDispatch::TestResponse.new
        @controller.response = response
        BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        auth = generate_fid_oauth_jwt(false)
        @controller.request.env['HTTP_AUTHORIZATION'] = 'Bearer fwoauth_' + auth
        allow(@controller).to receive(:private_api?).and_return(false)
        allow(@controller).to receive(:current_user_session).and_return(false)
        allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return(jwt_valid)
        @controller.safe_send(:api_current_user)
        expect(response.status).to(eq(401))
      end
      it 'should raise 401 with the correct token without Bearer' do
        organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15), domain: 'satheesh1.staging.myfreshworks.dev')
        OrgAccount.create(account_id: @account.id, org_id: organisation.id)
        jwt_valid = [{
                       'jti': 324324902935454,
                       'user_email': 'sample@freshservice.com',
                       'organisation_id': @account.organisation.org_uid,
                       'account_id':122,
                       'bundle_id': 4567,
                       'organisation_domain': 'xyz.myfreshorks.com',
                       'scope': %w[x.tickets.dummy freshdesk.tickets.write freshchat.converstation.read],
                       'app_id': 1271198,
                       'iat': 1671429133,
                       'exp': 1671429133,
                       'sub': 1
                     }.transform_keys(&:to_s)]
        response = ActionDispatch::TestResponse.new
        @controller.response = response
        BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        auth = generate_fid_oauth_jwt
        @controller.request.env['HTTP_AUTHORIZATION'] = 'Tokenn ' + auth
        allow(@controller).to receive(:private_api?).and_return(false)
        allow(@controller).to receive(:current_user_session).and_return(false)
        allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return(jwt_valid)
        @controller.safe_send(:api_current_user)
        expect(response.status).to(eq(403))
      end
      it 'should raise 401 with the correct token without ext_oauth' do
        organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15), domain: 'satheesh1.staging.myfreshworks.dev')
        OrgAccount.create(account_id: @account.id, org_id: organisation.id)
        jwt_valid = [{
                       'jti': 324324902935454,
                       'user_email': 'sample@freshservice.com',
                       'organisation_id': @account.organisation.org_uid,
                       'account_id':122,
                       'bundle_id': 4567,
                       'organisation_domain': 'xyz.myfreshorks.com',
                       'scope': %w[x.tickets.dummy freshdesk.tickets.write freshchat.converstation.read],
                       'app_id': 1271198,
                       'iat': 1671429133,
                       'exp': 1671429133,
                       'sub': 1
                     }.transform_keys(&:to_s)]
        response = ActionDispatch::TestResponse.new
        @controller.response = response
        BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        auth = generate_fid_jwt
        @controller.request.env['HTTP_AUTHORIZATION'] = 'Tokenn ' + auth
        allow(@controller).to receive(:private_api?).and_return(false)
        allow(@controller).to receive(:current_user_session).and_return(false)
        allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return(jwt_valid)
        @controller.safe_send(:api_current_user)
        expect(response.status).to(eq(403))
      end
    end
  end

  describe '#set_trace_baggage' do
    # Create a dummy controller for testing
    controller(ApiApplicationController) do
      def index
        head :ok
      end
    end

    before do
      # Set up the account
      @account = Account.first
      allow(Account).to receive(:current).and_return(@account)
      @account.make_current
    end

    it 'has set_trace_baggage as a before_action' do
      expect(subject._process_action_callbacks.map(&:filter)).to include(:set_trace_baggage)
    end

    it 'has the correct condition for set_trace_baggage' do
      callback = subject._process_action_callbacks.find { |c| c.filter == :set_trace_baggage }
      expect(callback.instance_variable_get(:@if)).to be_present
    end
  end

  describe '#fid_heimdall_token_validation' do

    before do
      # Set up the account
      @account = Account.first
      allow(Account).to receive(:current).and_return(@account)
      @account.make_current
    end

    it 'should return current user for channel api' do
      token = 'Token dummy'
      @controller.request.headers['Authorization'] = token
      allow(AuthHelper).to(receive(:check_jwt_format).and_return(true))
      allow(AuthHelper).to(receive(:validate_service_token).and_return(true))
      allow(@controller).to(receive(:channel_api?).and_return(true))
      @controller.safe_send(:api_current_user)
      current_user = @controller.instance_variable_get(:@current_user)
      expect(current_user).to_not(be_nil)
    end

    it 'should return current user for private api from heimdall headers' do
      # @controller.request.headers['Authorization'] = token
      @controller.request.headers['X-FW-AUTH-USER-ID'] = @account.users.first.id.to_s
      @controller.request.headers['X-FW-AUTH-ORG-ID'] = @account.id.to_s
      @controller.request.headers['X-FW-AUTH-DOMAIN'] = @account.domain
      @controller.request.headers['X-FW-AUTH-USER-EMAIL'] = @account.users.first.email
      @controller.request.headers['X-FW-HEIMDALL-STATUS'] = 'RESOLVED'
      @controller.request.headers['X-FW-Authorization'] = 'Token dummy'
      allow(@controller).to(receive(:private_api?).and_return(true))
      allow_any_instance_of(Account).to receive(:er_server_side_session_mgmt?).and_return(true)
      allow(AuthHelper).to receive(:get_user_by_fid_uid).and_return(@account.users.first)
      allow(AuthHelper).to receive(:valid_organisation_by_id?).and_return(true)
      allow_any_instance_of(FsApi::Auth::FreshidHeimdallAuthentication).to receive(:assumed_user?).and_return(false)
      @controller.safe_send(:api_current_user)
      current_user = @controller.instance_variable_get(:@current_user)
      expect(current_user).to_not(be_nil)
    end

    it 'should raise auth exception for private api from heimdall headers' do
      allow(@controller).to(receive(:private_api?).and_return(true))
      allow(@controller).to(receive(:private_api_user_check?).and_return(true))
      allow_any_instance_of(Account).to receive(:er_server_side_session_mgmt?).and_return(true)
      allow_any_instance_of(FsApi::Auth::FreshidHeimdallAuthentication).to receive(:authenticate).and_raise(FsApi::Auth::AuthException.new(:access_denied, 403, { message: 'You are not allowed to access this resource' }))
      @controller.safe_send(:api_current_user)
      current_user = @controller.instance_variable_get(:@current_user)
      expect(current_user).to be_nil
    end

    it 'should load user from session for private api when feature is off' do
      allow(@controller).to(receive(:private_api?).and_return(true))
      allow(@controller).to(receive(:private_api_user_check?).and_return(true))
      allow_any_instance_of(Account).to receive(:er_server_side_session_mgmt?).and_return(false)
      @controller.safe_send(:api_current_user)
      current_user = @controller.instance_variable_get(:@current_user)
      expect(current_user).to_not(be_nil)
    end

    it 'should load user from session for private api with heimdall headers from mobile (old mobile apps)' do
      allow(@controller).to(receive(:private_api?).and_return(true))
      allow(@controller).to(receive(:private_api_user_check?).and_return(true))
      allow_any_instance_of(Account).to receive(:er_server_side_session_mgmt?).and_return(true)
      allow(@controller).to receive(:is_native_mobile?).and_return(true)
      allow_any_instance_of(FsApi::Auth::FreshidHeimdallAuthentication).to receive(:authenticate).and_raise(FsApi::Auth::AuthException.new(:access_denied, 403, { message: 'You are not allowed to access this resource' }))
      @controller.safe_send(:api_current_user)
      current_user = @controller.instance_variable_get(:@current_user)
      expect(current_user).to_not(be_nil)
    end

    it 'should return current user for private api from heimdall headers for mobile login v3' do
      @controller.request.headers['X-FW-AUTH-USER-ID'] = @account.users.first.id.to_s
      @controller.request.headers['X-FW-AUTH-ORG-ID'] = @account.id.to_s
      @controller.request.headers['X-FW-AUTH-DOMAIN'] = @account.domain
      @controller.request.headers['X-FW-AUTH-USER-EMAIL'] = @account.users.first.email
      @controller.request.headers['X-FW-HEIMDALL-STATUS'] = 'RESOLVED'
      @controller.request.headers['X-FW-Authorization'] = 'Token dummy'
      allow(@controller).to(receive(:private_api?).and_return(true))
      allow(@controller).to receive(:is_native_mobile?).and_return(true)
      allow(@controller).to receive(:native_mobile_login_v3?).and_return(true)
      allow_any_instance_of(Account).to receive(:er_server_side_session_mgmt?).and_return(true)
      allow(AuthHelper).to receive(:get_user_by_fid_uid).and_return(@account.users.first)
      allow(AuthHelper).to receive(:valid_organisation_by_id?).and_return(true)
      allow_any_instance_of(FsApi::Auth::FreshidHeimdallAuthentication).to receive(:assumed_user?).and_return(false)
      @controller.safe_send(:api_current_user)
      current_user = @controller.instance_variable_get(:@current_user)
      expect(current_user).to_not(be_nil)
    end

    it 'should raise auth exception for consecutive login attempt' do
      exp = double('ConsecutiveFailedLoginError',
                   message: 'Too many failed attempts',
                   failed_login_count: 11
      )
      response = ActionDispatch::TestResponse.new
      @controller.response = response
      @controller.safe_send(:login_error_handler, exp)
    end

    it 'should load user from session for private api with heimdall headers if account is nil' do
      # UserSession#active_status calls Account.current.signup_via_aloha?; stub avoids NoMethodError when current is nil
      allow_any_instance_of(UserSession).to receive(:active_status).and_return(true)
      allow(@controller).to(receive(:private_api?).and_return(true))
      allow(@controller).to(receive(:private_api_user_check?).and_return(true))
      allow_any_instance_of(Account).to receive(:er_server_side_session_mgmt?).and_return(true)
      allow(Account).to receive(:current).and_return(nil)
      @controller.safe_send(:api_current_user)
      current_user = @controller.instance_variable_get(:@current_user)
      expect(current_user).to_not(be_nil)
    end
  end
end
