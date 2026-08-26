require 'spec_helper'
require_relative(Rails.root.join("spec/support/workspaces_helper.rb"))
RSpec.describe ApiEmailConfigsController, type: :controller, v2_controller: true do
  include EmailConfigsTestHelper
  include WorkspacesHelper
  include ControllerTestHelper
  before { setup }
  before { stub_private_api }

  def wrap_cname(params)
    { :api_email_config => params }
  end
  def workspace_display_id
    @account.workspaces.primary_workspace.display_id
  end
  it "index wihout privilege" do
    user = create_dummy_customer
    @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, "X")
    get(:index, controller_params)
    assert_response(403)
  end
  it "index with reply ticket privilege" do
    user = user_with_assigned_ticket_privilege(["manage_tickets", "reply_ticket"])
    @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, "X")
    get(:index, controller_params)
    assert_response(200)
    expected_results = @account.all_email_configs.reorder(:to_email).each_with_object([]) do |ec, arr|
      (arr << email_config_pattern(ec, false, false))
    end
    match_json(:email_configs => expected_results)
  end
  it "index with forward ticket privilege" do
    user = user_with_assigned_ticket_privilege(["manage_tickets", "forward_ticket"])
    @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, "X")
    get(:index, controller_params)
    assert_response(200)
    expected_results = @account.all_email_configs.reorder(:to_email).each_with_object([]) do |ec, arr|
      (arr << email_config_pattern(ec, false, false))
    end
    match_json(:email_configs => expected_results)
  end
  it "index" do
    get(:index, controller_params)
    assert_response(200)
    expected_results = @account.all_email_configs.reorder(:to_email).each_with_object([]) do |ec, arr|
      (arr << email_config_pattern(ec, false, false))
    end
    match_json(:email_configs => expected_results)
  end
  it "index with workspace filter" do
    begin
      (stub_private_api

      create_email_config(:workspace_id => workspace_display_id)
      user = user_with_assigned_ticket_privilege(["manage_tickets", "forward_ticket"])
      user.user_roles.each do |user_role|
        RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: workspace_display_id}).call
      end
      login_as(user)
      allow(@controller).to(receive(:check_privilege).and_return(true))
      get(:index, controller_params(:workspace_id => workspace_display_id))
      assert_response(200)
      expected_results = @account.all_email_configs.reorder(:to_email).where(:workspace_id => workspace_display_id).each_with_object([]) do |ec, arr|
        (arr << email_config_pattern(ec, false, false))
      end
      match_json(:email_configs => expected_results))
    ensure
      (stub_public_api
      )
    end
  end
  it "index with invalid workspace id" do
    begin
      (stub_private_api

      user = user_with_assigned_ticket_privilege(["manage_tickets", "forward_ticket"])
      user.user_roles.each do |user_role|
        RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: workspace_display_id}).call
      end
      login_as(user)
      get(:index, controller_params(:workspace_id => 999999999))
      assert_response(403))
    ensure
      (stub_public_api
      )
    end
  end

  context 'with filter params' do
    context 'with invalid params' do
      shared_examples 'bad request' do |params, field, value, params_hash = {}|
        it 'should return 400' do
          get :index, params: controller_params(params)[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern(field, value, params_hash)])
        end
      end

      include_examples 'bad request', { invalid_param: Faker::Name.name }, 'invalid_param', 'invalid_field'
      include_examples 'bad request', { query_hash: Faker::Number.number }, 'query_hash', 'invalid_value'
      include_examples 'bad request', { query_hash: [Faker::Number.number.to_i] }, 'query_hash', 'invalid_value'
      include_examples 'bad request', { query_hash: [{ condition: 'primary_role', operator: 'is', value: nil }].to_json }, 'value', 'blank'
      include_examples 'bad request', { query_hash: [{ condition: 'primary_role', operator: 'is' }].to_json }, 'value', 'missing_field'
      include_examples 'bad request', { query_hash: [{ condition: nil, operator: 'is', value: true }].to_json }, 'condition', 'blank'
      include_examples 'bad request', { query_hash: [{ operator: 'is', value: true }].to_json }, 'condition', 'missing_field'
      include_examples 'bad request', { query_hash: [{ condition: 'primary_role', operator: nil, value: true }].to_json }, 'operator', 'blank'
      include_examples 'bad request', { query_hash: [{ condition: 'primary_role', value: true }].to_json }, 'operator', 'missing_field'
      include_examples 'bad request', { query_hash: [{ condition: Faker::Lorem.word, operator: 'is', value: true }].to_json }, 'condition', 'not_included', { list: EmailConfigFilterConstants::CONDITION_TYPES.join(',') }
      include_examples 'bad request', { query_hash: [{ condition: 'primary_role', operator: Faker::Lorem.word, value: true }].to_json }, 'operator', 'not_included', { list: EmailConfigFilterConstants::OPERATORS_LIST.join(',') }
      include_examples 'bad request', { query_hash: [{ condition: 'primary_role', operator: 'is', value: Faker::Lorem.word }].to_json }, 'value', 'datatype_mismatch', { given_data_type: 'String', expected_data_type: 'Boolean', prepend_msg: :input_received }
    end

    context 'with valid params' do
      context 'when primary_role is given' do
        context 'when value is true' do
          it 'should return primary role email configs' do
            query_hash = [{ condition: 'primary_role', operator: 'is', value: true }].to_json
            get :index, params: controller_params(query_hash: query_hash)[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['email_configs'].size).to eq(1)
          end
        end

        context 'when value is false' do
          before do
            3.times { create_email_config }
          end

          it 'should return non primary role email configs' do
            query_hash = [{ condition: 'primary_role', operator: 'is', value: false }].to_json
            get :index, params: controller_params(query_hash: query_hash)[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['email_configs'].size).to eq(3)
          end
        end
      end

      context 'when active is given' do
        context 'when value is true' do
          it 'should return active email configs' do
            query_hash = [{ condition: 'active', operator: 'is', value: true }].to_json
            get :index, params: controller_params(query_hash: query_hash)[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['email_configs'].size).to eq(1)
          end
        end

        context 'when value is false' do
          before do
            email_configs = 3.times.map { create_email_config }
            email_configs.each { |ec| ec.update(active: false) }
          end

          it 'should return inactive email configs' do
            query_hash = [{ condition: 'active', operator: 'is', value: false }].to_json
            get :index, params: controller_params(query_hash: query_hash)[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['email_configs'].size).to eq(3)
          end
        end
      end
    end

    context 'with multiple conditions' do
      before do
        3.times { create_email_config }
      end

      it 'should return email configs matching all conditions' do
        query_hash = [
          { condition: 'primary_role', operator: 'is', value: false },
          { condition: 'active', operator: 'is', value: true }
        ].to_json
        get :index, params: controller_params(query_hash: query_hash)[:params]
        expect(response).to have_http_status(:ok)
        expect(parsed_response['email_configs'].size).to eq(3)
      end
    end
  end

  it 'returns email configs within paginated limit' do
    3.times { create_email_config }
    stub_const('EmailConfigFilterConstants::PER_PAGE_LIMIT', 2)
    get :index, params: controller_params[:params]
    expect(response).to have_http_status(:ok)
    expect(parsed_response['email_configs'].size).to eq(2)
  end

  it 'returns email configs within paginated limit' do
    501.times { create_email_config }
    get :index, params: controller_params[:params]
    expect(response).to have_http_status(:ok)
    expect(parsed_response['email_configs'].size).to eq(EmailConfigFilterConstants::PER_PAGE_LIMIT)
  end

  describe 'public api' do
    it 'returns email configs within paginated limit' do
      stub_public_api
      (1 + EmailConfigFilterConstants::PER_PAGE_LIMIT).times { create_email_config }
      get :index, params: controller_params[:params].merge({workspace_ids: 2})
      expect(response).to have_http_status(:ok)
      expect(parsed_response['email_configs'].size).to eq(EmailConfigFilterConstants::PER_PAGE_LIMIT)
    end

    it 'returns email configs within paginated limit' do
      stub_public_api
      3.times { create_email_config }
      stub_const('EmailConfigFilterConstants::PER_PAGE_LIMIT', 2)
      get :index, params: controller_params[:params]
      expect(response).to have_http_status(:ok)
      expect(parsed_response['email_configs'].size).to eq(2)
    end
  end

  context 'Authentication System - Private API with basic auth' do
    before do
      allow(Rails.env).to receive(:test?).and_return(false)
    end

    it 'restrict for production' do
      stub_private_api
      allow(Rails.env).to receive(:production?).and_return(true)
      allow(Rails.env).to receive(:staging?).and_return(false)
      allow(EnvHelper).to receive(:ci?).and_return(false)
      user = user_with_assigned_ticket_privilege(%w('manage_tickets' 'forward_ticket'))
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
      get :index, params: controller_params[:params]
      assert_response(403)
    end

    it 'allow for staging' do
      stub_private_api
      allow(EnvHelper).to receive(:ci?).and_return(false)
      allow(EnvHelper).to receive(:staging?).and_return(true)
      user = user_with_assigned_ticket_privilege(%w('manage_tickets' 'forward_ticket'))
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
      get :index, params: controller_params[:params]
      assert_response(200)
    end

    it 'allow for test env' do
      stub_private_api
      allow(EnvHelper).to receive(:ci?).and_return(false)
      allow(EnvHelper).to receive(:staging?).and_return(false)
      allow(Rails.env).to receive(:test?).and_return(true)
      user = user_with_assigned_ticket_privilege(%w('manage_tickets' 'forward_ticket'))
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
      get :index, params: controller_params[:params]
      assert_response(200)
    end
  end

  private

  def user_with_assigned_ticket_privilege(p_list = ["manage_tickets"])
    role = create_role(:name => Faker::Name.name, :privilege_list => p_list, :modules_scope => ({ :assigned_tickets => 2 }))
    add_agent(@account, :name => Faker::Name.name, :active => 1, :role_ids => ([role.id]))
  end
end
