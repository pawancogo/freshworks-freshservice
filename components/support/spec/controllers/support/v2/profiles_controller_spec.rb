# frozen_string_literal: true

require 'spec_helper'

describe Support::V2::ProfilesController do
  include APIAuthHelper
  include ContactFieldsHelper

  setup :activate_authlogic

  before_all do
    @user = create_dummy_customer
    @user_keys = %w(avatar_id avatar_url password_policy delegation fields)
    @freshid_keys = %w(avatar_id avatar_url delegation freshid_url freshid_fields fields)
  end
  
  before(:each) do
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
  end

  # GET /support/v2/profiles/:id
  describe 'Show Profile' do
    context 'When user is not logged in' do
      it 'should return unauthorized' do
        get :edit, params: { id: @user.id }, format: :json
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context 'When logged_in user is agent' do
      it 'should redirect to agent profile' do
        log_in(@agent)
        get :edit, params: { id: @agent.id }
        expect(response.body).to redirect_to edit_profile_path(@agent)
      end
      it 'secondary email should not important' do
        log_in(@user)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        get :edit, params: { id: @user.id }, format: :json
        expect(response).to have_http_status(:ok)
        json_data = parse_json(response)
        secondary_email = json_data['fields'].find { |field| field['name'] == 'secondary_email' }
        expect(secondary_email['required']).to be false
      end
    end

    context 'When logged_in user is requester' do
      it 'should respond with requester details' do
        log_in(@user)
        get :edit, params: { id: @user.id }, format: :json
        expect(response).to have_http_status(:ok)
        json_data = parse_json(response)
        expect(json_data.keys).to match_array(@user_keys)
      end
    end

    context 'When freshid is enabled' do
      it 'should respond with requester details and freshid fields' do
        allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
        log_in(@user)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        get :edit, params: { id: @user.id }, format: :json
        expect(response).to have_http_status(:ok)
        json_data = parse_json(response)
        expect(json_data.keys).to match_array(@freshid_keys)
      end
    end

    context 'When old_sandbox? is disabled' do
      it 'should return requester freshid fields and non freshid fields along with ordered user_field_group details' do
        log_in(@user)
        basic_information_group = UserFieldGroup.find_by(name: UserFieldGroup::BASIC_INFORMATION_GROUP_NAME)
        additional_information_group = UserFieldGroup.find_by(name: UserFieldGroup::ADDITIONAL_INFORMATION_GROUP_NAME)
        user_field_group = UserFieldGroup.create!(label: 'profile test fg', visibility: UserFieldGroup::visibilities[:all_admins], view_access_role_ids: [], edit_access_role_ids: [])
        create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'profile test', editable_in_signup: 'true', user_field_group_id: user_field_group.id))
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(false)
        get :edit, params: { id: @user.id }, format: :json
        expect(response).to have_http_status(:ok)
        json_data = parse_json(response)
        expect(json_data['freshid_fields'].keys).to match_array(ContactForm::REQUESTER_BASIC_FIELDS)
        expect(json_data['fields'].pluck('name')).to match_array(%w[time_format secondary_email location_id cf_profile_test])
        expect(json_data['user_field_groups'].pluck('name')).to eq([basic_information_group.name, additional_information_group.name, user_field_group.name])
      end
    end
  end

  describe 'show profile for occasional agent' do
    context 'day pass revamp flag enabled' do
      it 'should redirect to agents portal if day pass consumed' do
        allow_any_instance_of(User).to receive(:agent?).and_return(true)
        allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
        allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(true)
        log_in(@agent)
        get :edit, params: { id: @agent.id }
        expect(response.body).to redirect_to edit_profile_path(@agent)
      end
      it 'should redirect to support portal if day pass not consumed' do
        allow_any_instance_of(User).to receive(:agent?).and_return(true)
        allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
        allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
        log_in(@agent)
        get :edit, params: { id: @agent.id }
        expect(response.body).not_to redirect_to edit_profile_path(@agent)
      end
      it 'should redirect to support portal if day pass not consumed' do
        allow_any_instance_of(User).to receive(:agent?).and_return(true)
        allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
        allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
        log_in(@agent)
        allow_any_instance_of(User).to receive(:current).and_return(nil)
        get :edit, params: { id: @agent.id }
        expect(response.body).not_to redirect_to edit_profile_path(@agent)
      end
      it 'should not redirect to agents portal if day pass consumed and is_native_mobile' do
        allow_any_instance_of(User).to receive(:agent?).and_return(true)
        allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
        allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(true)
        log_in(@agent)
        allow(controller).to receive(:is_native_mobile?).and_return(true)
        allow_any_instance_of(User).to receive(:current).and_return(nil)
        get :edit, params: { id: @agent.id }
        expect(response.body).not_to redirect_to edit_profile_path(@agent)
      end
    end
  end

  describe 'Update Profile' do
    context 'valid logged in user' do
      it 'should update profile successfully' do
        log_in(@user)
        fields = { first_name: "modified_#{@user.first_name}", last_name: "modified_#{@user.last_name}", address: "address"}
        put :update, params: { id: @user.id, user: fields }, format: :json
        expect(response.body).to include(fields[:first_name])
        expect(response.body).to include(fields[:last_name])
        expect(response.status).to be(200)
      end

      it 'should render unprocessible_entity response when update fails' do
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        log_in(@user)
        fields = { first_name: "modified_#{@user.first_name}", last_name: "modified_#{@user.last_name}"}
        allow_any_instance_of(User).to receive(:update).and_return(false)
        put :update, params: { id: @user.id, user: fields }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
      end

      it 'should not update email as it is non-editable field' do
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        log_in(@user)
        fields = { email: Faker::Internet.email }.symbolize_keys
        put :update, params: { id: @user.id, user: fields }, format: :json
        refute @user.email == fields[:email]
      end
    end

    context  'with no user logged in' do
      it 'should redirect to login page' do
        fields = { first_name: "#{Faker::Name.name}_#{@user.first_name}" }
        put :update, params: { id: @user.id, user: fields }
        response.body.should include('You must be logged in to perform this action')
        refute response.status == 200
      end
    end

    context 'when logged in user is agent' do
      it 'should redirect to agent profile' do
        fields = { first_name: "modified_#{@user.first_name}", last_name: "modified_#{@user.last_name}"}
        log_in(@agent)
        put :update, params: { id: @agent.id, user: fields }
        response.status == 200
      end
    end
  end
end
