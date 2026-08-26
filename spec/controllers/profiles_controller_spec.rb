require 'spec_helper'

RSpec.describe ProfilesController do
  include ContactFieldsTestHelper
  include RolesHelper
  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end

  it "should update mobile and phone number" do
    new_phone  = Faker::PhoneNumber.phone_number
    new_mobile = Faker::PhoneNumber.phone_number
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      put :update, params: { id: @agent.id,
         agent: { signature_html: "<p><br></p>\r\n",
          user_id: "#{@agent.id}" },
          user: { first_name: "#{@agent.first_name}",
                    last_name: "#{@agent.last_name}",
          job_title: "",
          phone: new_phone,
          mobile: new_mobile,
          time_zone: "Chennai",
          language: "en"
        } }
      @agent.reload
      @agent.phone.should be_eql(new_phone)
      @agent.mobile.should be_eql(new_mobile)
      job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      expect( job.size == 1 )
      job.last['args'][0]['performable'].should include("Your Phone number and Mobile number in #{@account.name} has been updated")
    end
  end

  it "should update time format of an agent" do
    user_obj = @agent
    new_time_format = (user_obj.time_format == FsTimeFormat::TIME_FORMATS[:default]) ? FsTimeFormat::TIME_FORMATS[:military] : FsTimeFormat::TIME_FORMATS[:default]
    put :update, params: { id: user_obj.id,
      agent: { signature_html: "<p><br></p>\r\n",
        user_id: "#{user_obj.id}" },
        user: { first_name: "#{user_obj.first_name}",
                last_name: "#{user_obj.last_name}",
        job_title: "",
        time_format: new_time_format,
        time_zone: "Chennai",
        language: "en"
      } }
    user_obj.reload
    expect(user_obj.time_format).to be_eql(new_time_format)
    expect(user_obj.preferences.dig(:user_preferences, :time_format)).to be_eql(new_time_format)
  end

  it "should not update time format when invalid value is given" do
    @agent.reload
    old_time_format = @agent.time_format
    put :update, params: { id: @agent.id,
      agent: { signature_html: "<p><br></p>\r\n",
        user_id: "#{@agent.id}" },
        user: { first_name: "#{@agent.first_name}",
                last_name: "#{@agent.last_name}",
        job_title: "",
        time_format: 'vamsi',
        time_zone: "Chennai",
        language: "en"
      } }
    expect(@agent.time_format).to be_eql(old_time_format)
    expect(@agent.time_format).to_not be_eql('vamsi')
  end

  it "should not update profile using invalid params" do
    user = User.find_by(id: @agent.id)
    old_lang = @agent.language
    old_time_zone = @agent.time_zone
    put :update, params: { :id => user.id,
        agent: { signature_html: "<p><br></p>\r\n",
                 user_id: "#{user.id}"},
        user: { :first_name => "#{user.first_name}",
                :last_name => "#{user.last_name}",
        job_title: "test",
        time_zone: "test123",
        language: "test"
      } }
    @agent.reload
    @agent.language.should be_eql(old_lang)
    @agent.time_zone.should be_eql(old_time_zone)
    expect(response).to be_successful
    @agent.job_title.should be_eql("test")
  end

  it "should not update reporting_manager_id to self" do
    user = User.find_by(id: @agent.id)
    old_reporting_manager_id = user.reporting_manager_id
    put :update, params: { :id => user.id,
        agent: { signature_html: "<p><br></p>\r\n",
                 user_id: "#{user.id}"},
        user: { :first_name => "#{user.first_name}",
                :last_name => "#{user.last_name}",
        job_title: "",
        reporting_manager_id: "#{user.id}",
        phone: "#{user.phone}",
        mobile: "#{user.mobile}",
        time_zone: "Chennai",
        language: "en"
      } }
    @agent.reload
    @agent.reporting_manager_id.should be_eql(old_reporting_manager_id)
  end

  it "should update agent from edit form sidemodel" do
    user_obj = @agent
    new_time_format = (user_obj.time_format == FsTimeFormat::TIME_FORMATS[:default]) ? FsTimeFormat::TIME_FORMATS[:military] : FsTimeFormat::TIME_FORMATS[:default]
    put :update, params: { id: user_obj.id,
      agent: { signature_html: "<p><br></p>\r\n",
        user_id: "#{user_obj.id}" },
        user: { first_name: "#{user_obj.first_name}",
                last_name: "#{user_obj.last_name}",
        job_title: "Senior Developer",
        time_format: new_time_format,
        time_zone: "Paris",
        language: "fr"
      } }
    user_obj.reload
    expect(user_obj.job_title).to be_eql("Senior Developer")
    expect(user_obj.time_zone).to be_eql("Paris")
    expect(user_obj.language).to be_eql("fr")
    expect(user_obj.preferences.dig(:user_preferences, :time_format)).to be_eql(new_time_format)
  end

  it 'should sow error when update agent from edit form sidemodel returns false' do
    allow_any_instance_of(ServiceObjects::User::UserUpdate).to receive(:call).and_return(nil)
    user_obj = @agent
    put :update, params: { id: user_obj.id,
      agent: { signature_html: "<p><br></p>\r\n",
        user_id: "#{user_obj.id}" },
        user: { first_name: "#{user_obj.first_name}",
                last_name: "#{user_obj.last_name}",
        job_title: "Senior Developer",
        time_zone: "Paris",
        language: "fr"
      } }
    expect(JSON.parse(response.body)['message']).to be_eql(I18n.t("js_translations.common.something_went_wrong"))
  end

  it "should not update reporting_manager_id for non privileged agents" do
    user_role = @account.roles.find_by(name: SpecConstants::PROJECT_MANAGER)
    user = add_agent(@account, { first_name: "1#{Faker::Lorem.characters(number: 10)}",
                                 last_name: "1#{Faker::Lorem.characters(number: 10)}",
                                 email: Faker::Internet.email,
                                 active: 1,
                                 agent: 1,
                                 role: 1,
                                 ticket_permission: 3,
                                 role_ids: ["#{user_role.id}"] })
    log_in(user)
    new_manager = User.find_by(id: @agent.id)
    put :update, params: { id: user.id,
        agent: { signature_html: "<p><br></p>\r\n",
                 user_id: "#{user.id}"},
        user: { first_name: "#{user.first_name}",
                last_name: "#{user.last_name}",
                job_title: "",
                reporting_manager_id: "#{new_manager.id}",
                phone: "#{user.phone}",
                mobile: "#{user.mobile}",
                time_zone: "Chennai",
                language: "en"
        } }
    user.reload
    expect(user.reporting_manager_id).to_not be_eql(new_manager.id)
  end

  it "should change api_key" do
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      api_before_change = @agent.single_access_token
      post :reset_api_key, params: {}
      user = User.find_by(id: @agent.id)
      api_after_change = user.single_access_token
      api_after_change.should_not be_eql(api_before_change)
      job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      expect( job.size == 1 )
      job.last['args'][0]['performable'].should include("Your API key in #{@account.name} has been updated")
    end
  end

  it "should change password" do
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      @agent.password = "test5678"
      @agent.password_confirmation = "test5678"
      @agent.save
      @agent.reload
      password_before_update = @agent.crypted_password
      post :change_password, format: :js, params: { 'id': @agent.id,
      "user_id": "#{@agent.id}",
        "user": { "current_password": "test5678",
        "password": "test1234",
        "password_confirmation": "test1234" }
        }
      @agent.reload
      user = User.find_by(id: @agent.id)
      password_after_update = user.crypted_password
      password_before_update.should_not be_eql(password_after_update)
      job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      expect( job.size == 1 )
      job.last['args'][0]['performable'].should include("Your Password in #{@account.name} has been updated")
    end
  end

  it "should go to the edit page" do
    @agent.reload
    log_in(@agent)
    get :edit, params: { :id => @agent.id }
    response.should render_template "profiles/edit"
  end

  it "should open the edit form sidemodal" do
    @agent.reload
    log_in(@agent)
    get :edit, params: { id: @agent.id, version: 'sidemodal' }
    response.should render_template(partial: "agents/_agent_form_sidemodal")
  end

  it "should open the edit form sidemodal with work_schedules" do
    allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
    @agent.reload
    log_in(@agent)
    get :edit, params: { id: @agent.id, version: 'sidemodal' }
    response.should render_template(partial: "agents/_agent_form_sidemodal")
  end

  it "should open the edit form sidemodal with work_schedules if work_schedule feature is available" do
    allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
    @agent.reload
    log_in(@agent)
    get :edit, params: { id: @agent.id, version: 'sidemodal' }
    expect(assigns(:work_schedules).first.id).to eq(Account.current.work_schedules.first.id)
    response.should render_template(partial: "agents/_agent_form_sidemodal")
  end

  it "should show the apps installed" do
    @agent.reload
    log_in(@agent)
    get :apps, params: { id: @agent.id }
    expect(response).to render_template(partial: "profiles/_apps")
  end

  it "should update notification timesstamp" do
    old_time_stamp = @agent.notification_timestamp
    put :notification_read
    @agent.reload
    @agent.notification_timestamp.should_not be_eql(old_time_stamp)
  end

  context 'Private Fields' do
    before_all do
      @admin_role = get_admin.roles.where(role_type: Role::ROLE_TYPES[:admin]).first
      @accessible_field_group = UserFieldGroup.create!(label: 'accessible private group', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [@admin_role.id], edit_access_role_ids: [@admin_role.id])
    end

    it 'should update with private custom fields' do
      private_custom_field = create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'agents_accessible_field', editable_in_signup: 'true', user_field_group_id: @accessible_field_group.id))
      private_custom_field.update(editable_in_agent_portal: true, required_for_agent: true, visible_in_agent_portal: true)
      workspace_info = [
        { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: @admin_role.id }] },
        { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{role_id: @admin_role.id}]}
      ]
      agent_user = add_test_agent(@account, role: @admin_role.id, workspace_info: workspace_info).make_current
      put :update, params: { id: agent_user.id,
      user: { custom_field: {"agents_accessible_field": "test field"}},
      agent: { signature_html: "", user_id: "#{agent_user.id}" }}
      expect(response).to be_successful
    end

    it "should go to the edit page and show private fields" do
      @agent.reload
      log_in(@agent)
      get :edit, params: { id: @agent.id }
      response.should render_template "profiles/edit"
    end
  end

  describe 'When support v2(accessibility) is enabled for requester portal' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
    end

    before(:each) do
     @user = create_dummy_customer
     @user.password = 'test5678'
     @user.password_confirmation = 'test5678'
     @user.save
     @user.reload
    end

    # profile/<user_id>/support_v2_change_password
    context 'when password is changed' do
      context 'by NOT abiding password policy' do
        it 'should respond with error ' do
          log_in(@user)
          post :change_password, format: :html, params: { id: @user.id,
           user_id: "#{@user.id}",
           user: { current_password: 'test5678',
            password: 'test',
            password_confirmation: 'test' }
            }
          flash[:error].should eql 'Password must have atleast 8 characters'
          response.body.should redirect_to support_profile_edit_url
        end
      end

      context 'by abiding password policy' do
        it 'should successfully reset password, redirect_to to login' do
          log_in(@user)
          password_before_update = @user.crypted_password
          post :change_password, format: :html, params: { id: @user.id,
           user_id: "#{@user.id}",
           user: { current_password: 'test5678',
            password: 'test1234',
            password_confirmation: 'test1234' }
            }
          expect(@user.reload.crypted_password).should_not be_eql(password_before_update)
          response.body.should redirect_to support_login_url
        end
      end

      context 'with incorrect current_password' do
        it 'should respond with error ' do
          log_in(@user)
          post :change_password, format: :html, params: { id: @user.id,
           user_id: "#{@user.id}",
           user: { current_password:  "#{@user.crypted_password}_test",
            password: 'test1234',
            password_confirmation: 'test1234'}
            }
          flash[:error].should eql 'Unable to change your password, Please check your current password'
          response.body.should redirect_to support_profile_edit_url
        end
      end
    end
  end

  context 'When private userfield visibility enabled for agent' do
    before do
      admin_role = get_admin.roles.where(role_type: Role::ROLE_TYPES[:admin]).first
      accessible_field_group = UserFieldGroup.create!(label: 'accessible private group', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [admin_role.id], edit_access_role_ids: [admin_role.id])
      @private_custom_field = create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'agents_accessible_field', editable_in_signup: 'true', user_field_group_id: accessible_field_group.id))
      @private_custom_field.update(editable_in_agent_portal: true, required_for_agent: true, visible_in_agent_portal: true)
    end

    it 'should update private custom fields' do
      @account.contact_form.all_contact_fields.first.update(editable_in_agent_portal: true)
      put :update, params: { id: @agent.id,
                             user: { custom_field: {"agents_accessible_field": "test field"}},
                             agent: { signature_html: "", user_id: "#{@agent.id}" }}
      expect(response).to be_successful
    end

    it 'should not update private custom fields when assuming user' do
      allow_any_instance_of(described_class).to receive(:is_assumed_user?).and_return(true)
      put :update, params: { id: @agent.id,
                             user: { custom_field: {"agents_accessible_field": "test field"}},
                             agent: { signature_html: "", user_id: "#{@agent.id}" }}
      expect(response).to be_successful
    end
  end
end
