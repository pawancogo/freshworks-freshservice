require 'spec_helper'
require 'helpers/user_helper'

RSpec.describe AgentsController do
  include TicketHelper
  include UsersHelper
  include AttachmentHelper
  include S3Helper
  include ContactFieldsHelper
  include UserHelper
  include GroupHelper
  include RolesHelper
  include APIAuthHelper
  include Cmdb::CmdbTestHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper
  include Itil::ItilModuleHelper
  include WorkloadHelper
  include Itil::ApprovalHelper
  include BusinessCalendarsHelper

  setup :activate_authlogic

  before_all do
    FID_NAME_ESCAPE_REGEX = %r{[.<>&=();%":/]}
    RSpec::Mocks.with_temporary_scope do
      stub_attachment_virus_check
      @account.disable_msp
      allow_any_instance_of(User).to receive(:update_agents_count_in_crm).and_return(true)
      @account.make_current
      @role_id = ["#{@account.roles.first.id}"]
      @agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
      agent = FactoryBot.build(:agent, occasional: "false", scoreboard_level_id: "1", signature_html: "Spec Cheers!",
                                    user_id: "", ticket_permission: "1")
      @user = FactoryBot.build(:user, avatar_attributes: { content: Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png', 'image/png')},
                                    helpdesk_agent: true, first_name: "Spec test", last_name: "user", email: Faker::Internet.email,
                                    time_zone: "Chennai", job_title:  "Spec Agent", phone:  Faker::PhoneNumber.phone_number,
                                    language: "en", delta:  1, user_roles_attributes:  [{role_id: @agent_role.id, scope: 0, group_id: nil}],
                                    privileges_adv: {gl: @agent_role.privileges, all_g: '0', spec_g: '0', res: '0'}, active: 1)
      @user.agent = agent
      @user.save
    end
    disable_workload_management
  end

  before(:each) do
    stub_attachment_virus_check
    log_in(@agent)
    stub_s3_writes
    allow_any_instance_of(AgentsController).to receive(:esm_allowed?).and_return(true)
  end

  it "should render new agent template" do
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
    test_role = @account.roles.find_by(name: 'Account Admin')
    ws_info = {
      workspace_info: [
        { workspace_id: @global_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
      ]
    }
    agent = add_test_esm_agent(@account, ws_info)
    log_in(agent)
    get :new, params: { version: 'sidemodal' }
    expect(response).to be_successful
    response.should render_template 'agents/form_fields/_basic_fields'
  end

  it "should create a new agent with epmty values and workschedule id" do
    allow_any_instance_of(Account).to receive(:work_schedule_enabled?).and_return(true)
    @account.subscription.update_column(:state, "trial")
    @account.subscription.update_column(:agent_limit, nil)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    test_email = Faker::Internet.email
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      post :create, params: { agent: { occasional: "false",
                                  scoreboard_level_id: "1",
                                  signature_html: "Cheers!",
                                  user_id: "",
                                  ticket_permission: "1"
                                  },
                      user: {
                                  helpdesk_agent: true,
                                  first_name: Faker::Lorem.characters(number: 10),
                                  last_name: "",
                                  email: test_email,
                                  job_title: "",
                                  phone: "",
                                  mobile: "",
                                  address: "",
                                  role_ids: [[{name: "#{@agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"}].to_json],
                                  description: ""
                                }
                    }
      created_user = @account.user_emails.user_for_email(test_email)
      expect(created_user).to be_an_instance_of(User)
      expect(created_user.agent).to be_an_instance_of(Agent)
      expect(created_user.job_title).to be_nil
      expect(created_user.phone).to be_nil
      expect(created_user.mobile).to be_nil
      expect(created_user.description).to be_nil
      expect(created_user.address).to be_nil
    end
  end

  it 'should fail to perm agent export due to invalid export field list' do
      post :export_csv, params: { 'data_hash' => '', 'export_fields' => {'Name11' => 'agent_name11'} }
      expect(response.code).to eql '302'
      expect(flash[:warning]).to eql I18n.t('agent.invalid_export_params')
  end

  it 'should fail to perm agent export due to invalid export field list' do
    post :export_csv, params: { 'data_hash' => '', 'export_fields' => {'Name11' => 'agent_name11'} }
    expect(response.code).to eql '302'
    expect(flash[:warning]).to eql I18n.t('agent.invalid_export_params')
end

  it 'should perform agent export successfully when the api_key_enabled field is exported and required feature is enabled' do
    post :export_csv, params: { data_hash: '', export_fields: { "First Name" => "first_name", "API Key Enabled" => "api_key_enabled" } }
    expect(response.code).to eql '302'
    expect(flash[:info]).to eql I18n.t('agent.export_successful')
  end

  it "should not create a new agent more than the subscriped agent limit" do
    @account.subscription.update_column(:state, "active")
    @account.subscription.update_column(:agent_limit, @account.full_time_agents.count)

    @request.env['HTTP_REFERER'] = 'sessions/new'
    test_email = Faker::Internet.email
    post :create, params: { agent: { occasional: "false",
                                scoreboard_level_id: "1",
                                signature_html: "Cheers!",
                                user_id: "",
                                ticket_permission: "1"
                                },
                    user: { helpdesk_agent: true,
                                first_name: Faker::Lorem.characters(number: 10),
                                last_name:  Faker::Lorem.characters(number: 10),
                                email: test_email,
                                time_zone: "Chennai",
                                job_title: "Support Agent",
                                phone:  Faker::PhoneNumber.phone_number,
                                language: "en",
                                role_ids: [[{name: "#{@agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"}].to_json]
                              }
                  }
    created_user = @account.users.find_by(email: test_email)
    expect(created_user).to be_nil
    expect(flash[:notice]).to eql I18n.t('maximum_agents_msg')
    @account.subscription.update_column(:state, "trial")
    @account.subscription.update_column(:agent_limit, nil)
  end

  it "should not create a new agent more than the subscriped and in process agent limit" do
    allow_any_instance_of(Subscription).to receive(:state).and_return("active")
    allow_any_instance_of(Subscription).to receive(:agent_limit).and_return((@account.full_time_agents.count + 1))
    BaseRedis.set_key(Redis::RedisKeys.key(:it_agent_addition_in_process_count, @account.id), 1)

    @request.env['HTTP_REFERER'] = 'sessions/new'
    test_email = Faker::Internet.email
    post :create, params: { agent: { occasional: "false",
                                     scoreboard_level_id: "1",
                                     signature_html: "Cheers!",
                                     user_id: "",
                                     ticket_permission: "1"
    },
                            user: { helpdesk_agent: true,
                                    first_name: Faker::Lorem.characters(number: 10),
                                    last_name:  Faker::Lorem.characters(number: 10),
                                    email: test_email,
                                    time_zone: "Chennai",
                                    job_title: "Support Agent",
                                    phone:  Faker::PhoneNumber.phone_number,
                                    language: "en",
                                    role_ids: [[{name: "#{@agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"}].to_json]
                            }
    }
    created_user = @account.users.find_by(email: test_email)
    expect(created_user).to be_nil
    expect(flash[:notice]).to eql I18n.t('maximum_agents_msg')
  ensure
    BaseRedis.remove_key(Redis::RedisKeys.key(:it_agent_addition_in_process_count, @account.id))
  end

  it "should create a new occational agent eventhough more than the subscriped and in process agent limit" do
    allow_any_instance_of(Subscription).to receive(:state).and_return("active")
    allow_any_instance_of(Subscription).to receive(:agent_limit).and_return((@account.full_time_agents.count + 1))
    BaseRedis.set_key(Redis::RedisKeys.key(:it_agent_addition_in_process_count, @account.id), 1)

    @request.env['HTTP_REFERER'] = 'sessions/new'
    test_email = Faker::Internet.email
    post :create, params: { agent: { occasional: "true",
                                     scoreboard_level_id: "1",
                                     signature_html: "Cheers!",
                                     user_id: "",
                                     ticket_permission: "1"
    },
                            user: { helpdesk_agent: true,
                                    first_name: Faker::Lorem.characters(number: 10),
                                    last_name:  Faker::Lorem.characters(number: 10),
                                    email: test_email,
                                    time_zone: "Chennai",
                                    job_title: "Support Agent",
                                    phone:  Faker::PhoneNumber.phone_number,
                                    language: "en",
                                    role_ids: [[{name: "#{@agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"}].to_json]
                            }
    }
    created_user = @account.users.find_by(email: test_email)
    expect(created_user).to be_present
  ensure
    BaseRedis.remove_key(Redis::RedisKeys.key(:it_agent_addition_in_process_count, @account.id))
  end

  it "should create a new business agent within agent limit" do
    allow_any_instance_of(Subscription).to receive(:state).and_return("active")
    business_agents_in_account = @account.agents_from_cache.find_all { |a| a.occasional == false && a.license_type == :business_agent }.count
    allow_any_instance_of(Subscription).to receive(:agent_limit).and_return((@account.full_time_agents.count + 1))
    allow_any_instance_of(Account).to receive(:subscribed_business_agent_licenses).and_return((business_agents_in_account + 1))

    @request.env['HTTP_REFERER'] = 'sessions/new'
    test_email = Faker::Internet.email
    post :create, params: { agent: { occasional: "false",
                                     scoreboard_level_id: "1",
                                     signature_html: "Cheers!",
                                     user_id: "",
                                     ticket_permission: "1",
                                     license_type: 2
    },
                            user: { helpdesk_agent: true,
                                    first_name: Faker::Lorem.characters(number: 10),
                                    last_name:  Faker::Lorem.characters(number: 10),
                                    email: test_email,
                                    time_zone: "Chennai",
                                    job_title: "Support Agent",
                                    phone:  Faker::PhoneNumber.phone_number,
                                    language: "en",
                                    role_ids: [[{name: "#{@agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"}].to_json]
                            }
    }
    created_user = @account.users.find_by(email: test_email)
    expect(created_user).to be_present
  ensure
    BaseRedis.remove_key(Redis::RedisKeys.key(:business_agent_addition_in_process_count, @account.id))
  end

  it "should not create a new business agent more than the subscriped and in process agent limit" do
    allow_any_instance_of(Subscription).to receive(:state).and_return("active")
    business_agents_in_account = @account.agents_from_cache.find_all { |a| a.occasional == false && a.license_type == :business_agent }.count
    allow_any_instance_of(Subscription).to receive(:agent_limit).and_return((@account.full_time_agents.count + 1))
    allow_any_instance_of(Account).to receive(:subscribed_business_agent_licenses).and_return((business_agents_in_account + 1))
    BaseRedis.set_key(Redis::RedisKeys.key(:business_agent_addition_in_process_count, @account.id), 1)

    @request.env['HTTP_REFERER'] = 'sessions/new'
    test_email = Faker::Internet.email
    post :create, params: { agent: { occasional: "false",
                                     scoreboard_level_id: "1",
                                     signature_html: "Cheers!",
                                     user_id: "",
                                     ticket_permission: "1",
                                     license_type: 2
    },
                            user: { helpdesk_agent: true,
                                    first_name: Faker::Lorem.characters(number: 10),
                                    last_name:  Faker::Lorem.characters(number: 10),
                                    email: test_email,
                                    time_zone: "Chennai",
                                    job_title: "Support Agent",
                                    phone:  Faker::PhoneNumber.phone_number,
                                    language: "en",
                                    role_ids: [[{name: "#{@agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"}].to_json]
                            }
    }
    created_user = @account.users.find_by(email: test_email)
    expect(created_user).to be_nil
    expect(flash[:notice]).to eql I18n.t('maximum_business_agents_msg')
  ensure
    BaseRedis.remove_key(Redis::RedisKeys.key(:business_agent_addition_in_process_count, @account.id))
  end

  it "should create a new agent even without a role id" do
    @account.subscription.update_column(:state, "trial")
    @account.subscription.update_column(:agent_limit, nil)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    test_name = Faker::Lorem.characters(number: 10)
    post :create, params: { :agent => { :occasional => "false",
                                :scoreboard_level_id => "1",
                                :signature_html => "Cheers!",
                                :user_id => "",
                                :ticket_permission => "1"
                                },
                    user: { helpdesk_agent: true,
                                first_name: test_name,
                                last_name: test_name,
                                user_emails_attributes: { '0' => { email: Faker::Internet.email }},
                                time_zone: 'Chennai',
                                job_title: 'Support Agent',
                                phone: Faker::PhoneNumber.phone_number,
                                language: 'en',
                                role_ids: []
                              }
                  }
    expect(response).to be_successful
    created_user = @account.users.find_by(name: test_name)
    expect(created_user).to be_an_instance_of(User)
  end

  it 'should create a new agent with belong_to_workspace_ids', account_mode: :msp do
    @request.env['HTTP_REFERER'] = 'sessions/new'
    test_name = Faker::Lorem.characters(number: 10)
    post :create, params: { agent: { occasional: 'false',
                                        scoreboard_level_id: '1',
                                        signature_html: 'Cheers!',
                                        user_id: '',
                                        ticket_permission: '1'
    },
                            user: { helpdesk_agent: true,
                                    first_name: test_name,
                                    last_name: test_name,
                                    time_zone: 'Chennai',
                                    job_title: 'Support Agent',
                                    phone: Faker::PhoneNumber.phone_number,
                                    language: 'en',
                                    belongs_to_workspace_ids: '3'
                            }
    }
    expect(response).to be_successful
    created_user = @account.users.find_by(name: test_name)
    expect(created_user).to be_an_instance_of(User)
  end

  it "should not create a new agent with existing email ID" do
    @account.subscription.update_column(:state, "trial")
    @account.subscription.update_column(:agent_limit, nil)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    user = add_new_user(@account)
    test_name = Faker::Lorem.characters(number: 10)
    post :create, params: { :agent => { :occasional => "false",
                                :scoreboard_level_id => "1",
                                :signature_html => "Cheers!",
                                :user_id => "",
                                :ticket_permission => "1"
                                },
                    user: { helpdesk_agent: true,
                                first_name: test_name,
                                last_name: test_name,
                                email: user.email,
                                time_zone: 'Chennai',
                                job_title: 'Support Agent',
                                phone: Faker::PhoneNumber.phone_number,
                                language: 'en',
                                role_ids: [""]
                              }
                  }
    expect(response.body).to match("Email has already been taken")
    created_user = @account.users.find_by_name(test_name)
    expect(created_user).to_not be_an_instance_of(User)
  end

  it 'should create agent with empty department_users_attributes' do
    test_email = Faker::Internet.email
    post :create, params: { agent: {
        occasional: "false"
      },
      user: {
            helpdesk_agent: true,
            first_name: Faker::Lorem.characters(number: 10),
            email: test_email,
            role_ids: [[{name: @agent_role.id.to_s, operator: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"].to_s}].to_json],
            department_users_attributes: []
          }
    }
    expect(response).to be_successful
    expect(@account.users.find_by(email: test_email)).to_not be_nil
  end

  it 'should create agent with nil department_users_attributes' do
    test_email = Faker::Internet.email
    post :create, params: { agent: {
        occasional: "false"
      },
      user: {
            helpdesk_agent: true,
            first_name: Faker::Lorem.characters(number: 10),
            email: test_email,
            role_ids: [[{name: @agent_role.id.to_s, operator: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"].to_s}].to_json],
            department_users_attributes: []
          }
    }
    expect(response).to be_successful
    expect(@account.users.find_by(email: test_email)).to_not be_nil
  end

  it 'should create agent without department_id key in department_users_attributes' do
    test_email = Faker::Internet.email
    post :create, params: { agent: {
        occasional: "false"
      },
      user: {
            helpdesk_agent: true,
            first_name: Faker::Lorem.characters(number: 10),
            email: test_email,
            role_ids: [[{name: @agent_role.id.to_s, operator: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"].to_s}].to_json],
            department_users_attributes: { department_id: "5,6" }
          }
    }
    expect(response).to be_successful
    expect(@account.users.find_by(email: test_email)).to_not be_nil
  end

  it 'should create agent with department_id key in department_users_attributes when audit logs flag is enabled' do
    test_email = Faker::Internet.email
    post :create, params: { agent: {
      occasional: "false"
    },
                            user: {
                              helpdesk_agent: true,
                              first_name: Faker::Lorem.characters(number: 10),
                              email: test_email,
                              role_ids: [[{name: @agent_role.id.to_s, operator: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"].to_s}].to_json],
                              department_users_attributes: { department_id: "5,6" }
                            }
    }
    expect(response).to be_successful
    expect(@account.users.find_by(email: test_email)).to_not be_nil
    expect(@account.users.find_by(email: test_email).department_ids).to eql [5, 6]
  end

  it 'should create agent without department_id key in department_users_attributes when audit logs flag is enabled' do
    test_email = Faker::Internet.email
    post :create, params: { agent: {
      occasional: "false"
    },
                            user: {
                              helpdesk_agent: true,
                              first_name: Faker::Lorem.characters(number: 10),
                              email: test_email,
                              role_ids: [[{name: @agent_role.id.to_s, operator: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"].to_s}].to_json],
                              department_users_attributes: {}
                            }
    }
    expect(response).to be_successful
    expect(@account.users.find_by(email: test_email)).to_not be_nil
    expect(@account.users.find_by(email: test_email).department_ids).to eql []
  end

  it 'should create agent without department_id as nil in department_users_attributes' do
    test_email = Faker::Internet.email
    post :create, params: { agent: {
        occasional: "false"
      },
      user: {
            helpdesk_agent: true,
            first_name: Faker::Lorem.characters(number: 10),
            email: test_email,
            role_ids: [[{name: @agent_role.id.to_s, operator: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"].to_s}].to_json],
            department_users_attributes: { department_id: nil }
          }
    }
    expect(response).to be_successful
    expect(@account.users.find_by(email: test_email)).to_not be_nil
  end

  it 'should create agent without department_id as [] in department_users_attributes' do
    test_email = Faker::Internet.email
    post :create, params: { agent: {
        occasional: "false"
      },
      user: {
            helpdesk_agent: true,
            first_name: Faker::Lorem.characters(number: 10),
            email: test_email,
            role_ids: [[{name: @agent_role.id.to_s, operator: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"].to_s}].to_json],
            department_users_attributes: { department_id: [] }
          }
    }
    expect(response).to be_successful
    expect(@account.users.find_by(email: test_email)).to_not be_nil
  end

  it "should list all the created agents in the index page" do
     user = add_agent(@account, { first_name: "1#{Faker::Lorem.characters(number: 10)}",
                                  last_name: "1#{Faker::Lorem.characters(number: 10)}",
                                  email: Faker::Internet.email,
                                  active: 1,
                                  agent: 1,
                                  role: 1,
                                  role_ids:  ["#{@agent_role.id}"]})
    get :index
    expect(response.body).to match("#{user.email}")
  end

  it "access denied if original user not have privilege to assume agent" do
    # An IT Agent can't able to assume any agent identity
    it_agent_role = @account.roles.find_by(name: "IT Agent")
    it_agent_agent = add_test_agent(@account, user_roles_attributes: [{ role_id: it_agent_role.id}])
    session[:original_user] = it_agent_agent.id
    session[:assumed_user] = @agent.id
    get :show, params: { id: @agent.agent.id }
    expect(response).to redirect_to "/support/login"
  ensure
    session.delete :original_user
    session.delete :assumed_user
  end

  it "access denied if original user not have privilege to assume requester" do
    req = add_new_user(@account)
    # An IT Agent can't able to assume any requester identity
    it_agent_role = @account.roles.find_by(name: "IT Agent")
    it_agent_agent = add_test_agent(@account, user_roles_attributes: [{ role_id: it_agent_role.id}])
    session[:original_user] = it_agent_agent.id
    session[:assumed_user] = req.id
    get :show, params: { id: @agent.agent.id }
    expect(response).to redirect_to "/support/login"
  ensure
    session.delete :original_user
    session.delete :assumed_user
  end

  it "should set last active on for logged in agent" do
    user = add_agent(@account, { first_name: "1#{Faker::Lorem.characters(number: 10)}",
                                  last_name: "1#{Faker::Lorem.characters(number: 10)}",
                                  email: Faker::Internet.email,
                                  active: 1,
                                  agent: 1,
                                  role: 1,
                                  role_ids: ["#{@agent_role.id}"]})
    expect(user.last_request_at).to be_nil
    log_in(user)
    get :index
    expect(user.last_request_at).not_to be_nil
  end
   it "should list all the agents properly sorted in index page" do
     add_agent(@account, { first_name: "John", last_name: "Smith",
                                  role_ids: ["#{@agent_role.id}"]})
     add_agent(@account, { first_name: "John", last_name: "Doe",
                                  email: Faker::Internet.email,
                                  active: 1,
                                  agent: 1,
                                  role: 1,
                                  ticket_permission: 3,
                                  role_ids: ["#{@agent_role.id}"]})
     add_agent(@account, { first_name: "John", last_name: "Matthew",
                                  email:  Faker::Internet.email,
                                  active: 1,
                                  agent: 1,
                                  role: 1,
                                  ticket_permission: 3,
                                  role_ids: ["#{@agent_role.id}"] })
    get :index
    agent_list = @account.all_agents.joins(:user).where('agents.occasional = false and users.deleted = false').limit(20).order('users.name,users.string_uc02').map(&:id)
    expect(assigns(:agents).map(&:id)).to eq(agent_list)
  end

  it "should show all the agent details on the show page" do
    get :show, params: { :id => @agent.agent.id }
    expect(response.body).to match("#{@agent.email}")
    expect(response.body).to match("Agents")
  end

  it "should show all the agent details on the show page when workload is enabled" do
    allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
    get :show, params: { id: @agent.agent.id }
    expect(response.body).to match("#{@agent.email}")
    expect(response.body).to match('Agents')
    allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
  end

  it "create new agent via service object when workload is enabled" do
    email = Faker::Internet.email
    allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
    bc = create_business_calendar
    work_sch = @account.work_schedules.create(name: Faker::Lorem.word, description: Faker::Lorem.word, business_calendar_id: bc.id)
    post :create, params: {
      agent: {
        occasional: 'false',
        signature_html: 'Cheers!',
        user_id: '',
        ticket_permission: '1',
        business_calendar_id: bc.id,
        work_schedule_id: work_sch.id
      },
     user: {
       helpdesk_agent: true,
       first_name: Faker::Lorem.characters(number: 10),
       last_name: Faker::Lorem.characters(number: 10),
       email: email,
       time_zone: 'Chennai',
       job_title: 'Support Agent',
       phone: Faker::PhoneNumber.phone_number,
       language: 'en',
       role_ids: [[{name: "#{@agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}"}].to_json]
     }
    }
    db_user = @account.users.reload.find_by(email: email)
    expect(db_user).to be_an_instance_of(User)
    expect(db_user.agent).should_not be_nil
    allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
  end

  it "create new agent when workload is enabled without business_calendar" do
    email = Faker::Internet.email
    allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
    post :create, params: {
      agent: {
        occasional: 'false',
        signature_html: 'Cheers!',
        user_id: '',
        ticket_permission: '1'
      },
      user: {
        helpdesk_agent: true,
        first_name: Faker::Lorem.characters(number: 10),
        last_name: Faker::Lorem.characters(number: 10),
        email: email,
        time_zone: 'Chennai',
        job_title: 'Support Agent',
        phone: Faker::PhoneNumber.phone_number,
        language: 'en',
        role_ids: [[{name: "#{@agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}"}].to_json]
      }
    }
    db_user = @account.users.reload.find_by(email: email)
    expect(db_user).to be_an_instance_of(User)
    expect(db_user.agent).should_not be_nil
    allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
  end

  it "should show agent details on the api V1 call if no ticket permission given" do
    role_params = {name: Faker::Name.name, privilege_list: ["0", "view_ci", "manage_ci", "delete_ci", "manage_configuration_settings", "", "edit_note_own", "0", "0", "view_admin"], modules_scope: {changes_scope: "6", releases_scope: "9"}}
    role = create_role(role_params)
    agent = add_agent(@account, {role_ids:[role.id]}).agent
    get :show, format: :json, params: { id: agent.id }
    expect(response).to be_successful
  end

  it "should update current agent group without admin_tasks privileges" do
    role_params = {name:Faker::Lorem.characters(number: 10), privilege_list:["manage_agents"]}
    role = create_role(role_params)
    agent = add_agent(@account, {role_ids:[role.id]}).agent
    log_in(agent.user)
    put :update, params: { :id => agent.id, :agent => { :occasional => agent.occasional,
                                              :scoreboard_level_id => agent.scoreboard_level_id,
                                              :group_list => "1"
                                            },
                                   :user => { :first_name => Faker::Lorem.characters(number: 10),
                                              :last_name => Faker::Lorem.characters(number: 10),
                                              :time_zone => @user.time_zone,
                                              :language => @user.language
                                            } }
    expect(response).to be_successful

  end

  it 'does not update agent work_schedule_id without manage_work_schedule_privilege when itsm_agent_availability is enabled' do
    allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(true)

    role_params = {
      name: Faker::Lorem.characters(number: 10),
      privilege_list: ['manage_agents']
    }
    role = create_role(role_params)
    agent = add_agent(@account, { role_ids: [role.id] }).agent
    log_in(agent.user)

    put :update,
        params: {
          id: agent.id,
          agent: {
            occasional: agent.occasional,
            scoreboard_level_id: agent.scoreboard_level_id,
            group_list: '1'
          },
          user: {
            first_name: Faker::Lorem.characters(number: 10),
            last_name: Faker::Lorem.characters(number: 10),
            time_zone: @user.time_zone,
            language: @user.language,
            work_schedule_id: 1
          }
        },
        format: :json

    expect(response.status).to eq(403)
    expect(JSON.parse(response.body)['errors'].first).to eq('Access denied You are not authorized to perform this action.')
  end

  it 'should update agent work_schedule_id without manage_work_schedule_privilege when itsm_agent_availability is disabled' do
    allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(false)

    role_params = {
      name: Faker::Lorem.characters(number: 10),
      privilege_list: ['manage_agents']
    }
    role = create_role(role_params)
    agent = add_agent(@account, { role_ids: [role.id] }).agent
    log_in(agent.user)

    put :update,
        params: {
          id: agent.id,
          agent: {
            occasional: agent.occasional,
            scoreboard_level_id: agent.scoreboard_level_id,
            group_list: '1'
          },
          user: {
            first_name: Faker::Lorem.characters(number: 10),
            last_name: Faker::Lorem.characters(number: 10),
            time_zone: @user.time_zone,
            language: @user.language,
            work_schedule_id: 1
          }
        },
        format: :json

    expect(response.status).to eq(200)
  end

  it "should convert a full time agent to occasional" do
    user = @account.full_time_agents.last.user
    agent = user.agent
    put :update, params: { :id => agent.id, :agent => { :occasional => 1,
                                              :scoreboard_level_id => agent.scoreboard_level_id,
                                              :user_id => user.id
                                            },
                                   :user => { :helpdesk_agent => true,
                                              :first_name => user.first_name,
                                              :last_name => user.last_name,
                                              :email => user.email,
                                              :time_zone => user.time_zone,
                                              :language => user.language
                                            } }
    edited_user = @account.users.find_by(email: user.email)
    expect(edited_user).to be_an_instance_of(User)
    expect(edited_user.agent.occasional).to be_eql(true)
  end

  it "should convert an occasional to full time agent" do
    user = @account.users.find_by(email: @agent.email)
    agent = user.agent
    get :edit, params: { :id => agent.id }
    put :update, params: { :id => agent.id, :agent => { :occasional => 0,
                                              :scoreboard_level_id => agent.scoreboard_level_id,
                                              :user_id => user.id
                                            },
                                   :user => { :helpdesk_agent => true,
                                              :first_name => user.first_name,
                                              :last_name => user.last_name,
                                              :email => user.email,
                                              :time_zone => user.time_zone,
                                              :language => user.language
                                            } }
    edited_user = @account.users.find_by(email: user.email)
    expect(edited_user).to be_an_instance_of(User)
    expect(edited_user.agent.occasional).to be_eql(false)
  end

  it "should not convert an occasional to full time agent if agent limit reached" do
    allow_any_instance_of(Subscription).to receive(:state).and_return("active")
    allow_any_instance_of(Subscription).to receive(:agent_limit).and_return((@account.full_time_agents.count))
    user = add_agent(@account, {occasional: true})
    agent = user.agent
    put :update, params: { id: agent.id, agent: { occasional: 0,
                                                  scoreboard_level_id: agent.scoreboard_level_id,
                                                  user_id: user.id
    },
                           user: { helpdesk_agent: true,
                                      first_name: user.first_name,
                                      last_name: user.last_name,
                                      email: user.email,
                                      time_zone: user.time_zone,
                                      language: user.language
                           } }
    edited_user = @account.users.find_by(email: user.email)
    expect(edited_user).to be_an_instance_of(User)
    expect(edited_user.agent.occasional).to be_eql(true)
  end

  it "should enqueue oncall worker when agent primary details got updated" do
    expect_any_instance_of(User).to receive(:ocs_in_sync?).at_least(:once).and_return(true)
    Sidekiq::Worker.clear_all
    user = add_test_agent(@account)
    updated_first_name = Faker::Lorem.characters(number: 10)
    updated_last_name = Faker::Lorem.characters(number: 5)
    updated_email = Faker::Internet.email

    Sidekiq::Testing.fake! do
      put :update, params: { id: user.agent.id, agent: {}, user: { first_name: updated_first_name, last_name: updated_last_name, email: updated_email } }, as: :json
      job = Sidekiq::Queues.jobs_by_queue["oncall_management_low"].detect { |job| job["class"].eql?("Ocs::Worker::UpdateUser") }
      job["args"][0]["name"].should eql("#{updated_first_name} #{updated_last_name}")
      job["args"][0]["email"].should eql(updated_email)
    end
  end

  it 'should update deactive agent with special chars for fname and lname' do
    user = add_test_agent(@account)
    delete :destroy, params: { id: user.agent.id }
    last_name = "['abc']"
    put :update, params: { id: user.agent.id, agent: { license_type: "it_agent" }, user: {
      first_name: "Raja'>\u003e\u003cimg src=1 onerror=alert(document.cookie)\u003e hello",
      last_name: "#{last_name}"} }
    user.reload
    expect(user.first_name =~ FID_NAME_ESCAPE_REGEX).to be_falsey
    expect(user.last_name =~ FID_NAME_ESCAPE_REGEX).to be_falsey
  end

  it 'update should fail when location id is not available' do
    user = @account.users.find_by(email: @agent.email)
    put :update, params: { id: user.agent.id, agent: { user_id: user.id }, user: { location_id: -1 } }
    expect(response).to be_successful
    expect(JSON.parse(response.body)['success']).to be_falsey
  end

  it 'update location when available' do
    user = @account.users.find_by(email: @agent.email)
    any_location_id = Account.current.cmdb_locations.first&.id
    put :update, params: { id: user.agent.id, agent: { user_id: user.id }, user: { location_id: any_location_id } }
    expect(response).to be_successful
    expect(JSON.parse(response.body)['success']).to be_truthy
  end

  it "should convert a full time agent to a customer" do
    Sidekiq::Worker.clear_all
    new_user = add_test_agent(@account)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    Sidekiq::Testing.fake! do
      put :convert_to_contact, params: { id: new_user.agent.id }
      expect(@account.users.find(new_user.id).helpdesk_agent).to be_falsey
      expect(@account.agents.find_by(user_id: new_user.id)).to be_nil
      job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      expect( job.size == 1 )
    end
  end

  it "should fail convert a full time agent to a customer" do
    new_user = add_test_agent(@account)
    @request.env['HTTP_REFERER'] = '/sessions/new'
    allow_any_instance_of(User).to receive(:make_customer).and_return(false)
    put :convert_to_contact, params: { :id => new_user.agent.id }
    expect(flash[:notice]).to match("#{I18n.t('flash.agents.to_contact_failed')}")
    expect(response).to redirect_to "/sessions/new"
  end

  it "should check_current_user to convert a full time agent to a customer" do
    user = add_test_agent(@account)
    log_in(user)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :convert_to_contact, params: { :id => user.agent.id }
    user.reload
    expect(user.deleted).to be_falsey
    assert_response(403)
  end

  # Test Cases - Agent Deactivation
  it "should deactivate an agent" do
    user = add_test_agent(@account)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    delete :destroy, params: { id: user.agent.id }
    user = @account.all_users.find(user.id)
    expect(user.deleted).to be_truthy
    expect(user.password_salt).to be_nil
    expect(user.crypted_password).to be_nil
    expect(user.active).to be_falsey
    deactivated_agent_id =  @account.all_deactivated_agents.find_by(id: user.agent.id)&.id
    expect(deactivated_agent_id).to eql user.agent.id
    expect(flash[:notice]).to eql I18n.t(:'flash.general.deactivation.success', human_name: 'agent')
  end

  it "should trigger security_notification while deactivate_agent" do
    user = add_test_agent(@account)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      delete :destroy, params: { id: user.agent.id }
      user = @account.all_users.find(user.id)
      expect(user.deleted).to be_truthy
      expect(user.password_salt).to be_nil
      expect(user.crypted_password).to be_nil
      expect(user.active).to be_falsey
      job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      expect( job.size == 1 )
      job[0]["args"][0]["performable"].should include(I18n.t('mailer_notifier.security_notification.agent_deactivate.subject', account_name: @account.name ))
    end
  end

  it "should nullify agent for assigned tickets during agent deactivation" do
    user = add_test_agent(@account)
    req = add_new_user(@account)
    tkt = create_ticket({ requester_id: req.id, status: 2, responder_id: user.id})
    change = create_change({requester_id: req.id, owner_id: user.id})
    problem = create_problem({requester_id: req.id, owner_id: user.id})
    release = create_release({requester_id: req.id, owner_id: user.id})
    task = create_task(user_id: req.id,
                      taskable_id: tkt.id,
                      taskable_type: tkt.class.name,
                      title: Faker::Lorem.sentence,
                      description: Faker::Lorem.paragraph,
                      status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
                      owner_id: user.id)
    # Disable S3 payload storage to prevent middleware from stripping args
    allow(Current::SidekiqPayloadToS3).to receive(:sidekiq_payload_to_s3_enabled?).and_return(false)
    Sidekiq::Testing.inline! do
      delete :destroy, params: { id: user.agent.id }
      expect(tkt.reload.responder_id).to be_nil
      expect(change.reload.owner_id).to be_nil
      expect(problem.reload.owner_id).to be_nil
      expect(release.reload.owner_id).to be_nil
      expect(task.reload.owner_id).to be_nil
    end
  end

  it "should call OCS delete during agent deactivation" do
    user = add_test_agent(@account)
    # only one instance is allowed in rspec - mocks but test case was using two so removing it.
    allow_any_instance_of(User).to receive(:ocs_in_sync?).and_return(true)
    expect(Oncall::Api::User).to receive(:delete)

    Sidekiq::Testing.inline! do
      delete :destroy, params: { id: user.agent.id }
    end
  end

  it "should reject contract renewals during agent deactivation" do
    user = add_test_agent(@account)
    req = add_new_user(@account)
    contract = create_contract(current_data_attributes: { cost: "#{rand(500..4000)}", start_date: "#{Date.today.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"})
    create_renewal(contract_id: contract.id, requester_id: req.id, approver_id: user.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending], history_type: Contract::ContractConstants::HISTORY_KEYS_BY_TOKEN[:current], renewal_type: Contract::ContractConstants::RENEWAL_TYPE_OPTIONS.key("cmdb.contract.renewal"), cost: rand(1000..3000) , start_date: (DateTime.now - 10.days).strftime("%Y-%m-%d %H:%M:%S"), end_date: (DateTime.now + 1.year).strftime("%Y-%m-%d %H:%M:%S"))
    pending_renewal = contract.renewals.pending.first
    Sidekiq::Testing.inline! do
      delete :destroy, params: { id: user.agent.id }
      pending_renewal.reload
      expect(pending_renewal.status).to eql(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:rejected])
      expect(pending_renewal.approver_id).to be_nil
    end
  end

  it "should destroy delegations during agent deactivation" do
    user = add_test_agent(@account)
    delegatee = add_test_agent(@account)
    delegate = FactoryBot.build(:delegations, id: "", user_id: user.id, delegatee_id:  delegatee.id, start_date: Time.now.strftime("%d-%m-%Y %H:%M%P"), end_date: (Time.now + 1.day).strftime("%d-%m-%Y %H:%M%P"), notes: Faker::Name.name)
    delegate.save
    @account.delegations.reload
    Sidekiq::Testing.inline! do
      delete :destroy, params: { id: user.agent.id }
      expect(user.delegation).to be_nil
    end
  end

  it "should destroy from admin configs during agent deactivation" do
    user = add_test_agent(@account)
    test_group = create_group(@account, {name: "Spec Testing Grp Helper", assign_time: 1800, escalate_to: user.id, ticket_assign_type: 1 })
    test_dept = Itil::Department.create!({ name: Faker::Lorem.characters(number: 15), prime_user_id: user.id })
    test_dept.prime_user_id = user.id
    test_dept.save
    e_notification = @account.email_notifications.find_by(notification_type: EmailNotification::NEW_TICKET)
    n_agent = @account.users.technicians.find(user.id).email_notification_agents.build()
    n_agent.email_notification = e_notification
    n_agent.account = @account
    n_agent.save
    @account.account_configuration.contact_info[:notification_emails] = [user.email]
    @account.account_configuration.save
    Sidekiq::Testing.inline! do
      delete :destroy, params: { id: user.agent.id }
      expect(test_group.reload.escalate_to).to be_nil
      expect(test_group.reload.assign_time).to be_nil
      expect(test_dept.reload.prime_user_id).to be_nil
      expect(user.email_notification_agents.reload).to be_blank
      @account.account_configuration.reload.contact_info[:notification_emails].should_not include(user.email)
    end
  end

  it "deactivating an agent with failure " do
    allow_any_instance_of(User).to receive(:deactivate_agent!).and_return(false)
    user = add_test_agent(@account)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    delete :destroy, params: { id: user.agent.id }
    expect(flash[:warning]).to eql I18n.t(:'flash.general.deactivation.failure', human_name: 'agent')
  end

  it "should not deactivate an deactivated agent-1" do
    allow_any_instance_of(AgentsController).to receive(:restrict_current_user).and_return(true)
    deactivated_agent = @account.all_deactivated_agents.first
    @request.env['HTTP_REFERER'] = 'sessions/new'
    delete :destroy, params: { id: deactivated_agent.id }
    expect(flash[:warning]).to eql I18n.t(:'js_translations.deactivation.already_deactive')
  end

  it "should restrict current agent for agent deactivation" do
    user = add_test_agent(@account)
    log_in(user)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    delete :destroy, params: { id: user.agent.id }
    expect(user.deleted).to be_falsey
    expect(flash[:notice]).to eql I18n.t(:'flash.agents.edit.not_allowed')
  end

  it "should reactivate an agent" do
    deactivated_agent = @account.all_deactivated_agents.first
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :reactivate, params: { id: deactivated_agent.id }
    user = @account.users.find(deactivated_agent.user_id)
    expect(user.deleted).to be_falsey
    expect(user.agent.occasional).to be_truthy
    expect(response).to redirect_to edit_agent_path
    expect(flash[:notice]).to eql I18n.t('user.agent_deactivation.reactivate.success', human_name: CustomTranslate.module_name('agent'))
  end

  it "should trigger security_notification while reactivate_agent" do
    deactivated_agent = @account.all_deactivated_agents.first
    @request.env['HTTP_REFERER'] = 'sessions/new'
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      put :reactivate, params: { id: deactivated_agent.id }
      user = @account.users.find(deactivated_agent.user_id)
      expect(user.deleted).to be_falsey
      expect(user.agent.occasional).to be_truthy
      job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      expect( job.size == 1 )
      job[0]["args"][0]["performable"].should include(I18n.t('mailer_notifier.security_notification.agent_reactivate.subject', account_name: @account.name ))
    end
  end

  it "reactivating an agent with failure" do
    allow_any_instance_of(User).to receive(:reactivate_agent!).and_return(false)
    deactivated_agent = @account.all_deactivated_agents.first
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :reactivate, params: { id: deactivated_agent.id }
    expect(response).to redirect_to @request.env['HTTP_REFERER']
    expect(flash[:warning]).to eql I18n.t('user.agent_deactivation.reactivate.failure', human_name: CustomTranslate.module_name('agent'))
  end

  it "reactivating an agent with failure for copilot limit breached" do
    allow_any_instance_of(Role).to receive(:co_pilot_abilities?).and_return(true)
    allow_any_instance_of(Role).to receive(:default).and_return(false)
    allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
    allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(0)
    deactivated_agent = @account.all_deactivated_agents.first
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :reactivate, params: { id: deactivated_agent.id }
    expect(flash[:warning]).to eql I18n.t('agent_import.errors.roles.copilot_limit_breached')
  end

  it "should restrict current agent for agent reactivation" do
    user = add_test_agent(@account)
    log_in(user)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :reactivate, params: { id: user.agent.id }
    expect(flash[:notice]).to eql I18n.t(:'flash.agents.edit.not_allowed')
  end

  it "should not reactivate an active agent" do
    user = add_test_agent(@account)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :reactivate, params: { id: user.agent.id }
    expect(flash[:warning]).to eql I18n.t(:'js_translations.deactivation.already_active')
  end

  it "should not reactivate without reactivate privilege" do
    allow_any_instance_of(User).to receive(:can_edit_deleted_agent?).and_return(false)
    deactivated_agent = @account.all_deactivated_agents.first
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :reactivate, params: { id: deactivated_agent.id }
    expect(response.body).to match("redirected")
  end
  #Agent Deactivation End

  it "should reset password" do
    new_user = add_test_agent(@account)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :reset_password, params: { :id => new_user.agent.id }
    expect(flash[:notice]).to eql I18n.t(:'flash.password_resets.email.reset', requester: new_user.email)
    expect(response.body).to match("redirected")
  end

  it "should restrict_block_user to reset password" do
    user = add_test_agent(@account)
    user.blocked = true
    user.save
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :reset_password, params: { id: user.agent.id }
    user.reload
    expect(flash[:warning]).to eql I18n.t(:'flash.password_resets.email.block_user', requester: user.email)
  end

  it "should check_current_user to reset password" do
    user = add_test_agent(@account)
    log_in(user)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :reset_password, params: { :id => user.agent.id }
    user.reload
    expect(user.deleted).to be_falsey
    expect(flash[:notice]).to eql I18n.t(:'flash.agents.edit.not_allowed')
  end

  it "should disable toggle_availability for an agent" do
    user = add_test_agent(@account)
    agent = user.agent
    post :toggle_availability, params: { :id => user.id, :value => "false" }
    agent.reload
    expect(agent.available).to be_falsey
    expect(response).to be_successful
  end

  it "should disable toggle_availability for an agent with random value" do
    user = add_test_agent(@account)
    agent = user.agent
    post :toggle_availability, params: { id: user.id, value: 'dummy' }
    agent.reload
    expect(agent.available).to be_falsey
    expect(response).to be_successful
  end

  it "should enable toggle_availability for an agent" do
    user = add_test_agent(@account)
    agent = user.agent
    agent.available = false
    agent.save
    post :toggle_availability, params: { :id => user.id, :value => "true" }
    agent.reload
    expect(agent.available).to be_truthy
    expect(response).to be_successful
  end

  it "should not update agent availability of another user, if agent doesn't have mamage_agent_availability" do
    admin_user = add_test_agent(@account)
    user = add_test_agent(@account, { role: @agent_role.id })
    admin_agent = admin_user.agent
    admin_agent.available = false
    admin_agent.save
    log_in(user)
    post :toggle_availability, format: :json, params: { id: admin_user.id, value: "true" }
    admin_agent.reload
    expect(admin_agent.available).to be_falsey
    expect(response).to be_forbidden
  end

  it "should update agent availability if agent does have manage_agent_availability" do
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    admin_user = add_test_agent(@account)
    user = add_test_agent(@account)
    admin_agent = admin_user.agent
    admin_agent.available = false
    admin_agent.save
    log_in(user)
    post :toggle_availability, format: :json, params: { id: admin_user.id, value: "true" }
    admin_agent.reload
    expect(admin_agent.available).to be_truthy
    expect(response).to be_successful
  end

  it "should enable toggle_shortcuts" do
    user = add_test_agent(@account)
    put :toggle_shortcuts, params: { :id => user.agent.id }
    user.reload
    expect(user.text_uc01[:agent_preferences][:shortcuts_enabled]).to be_falsey
  end

  it "should toggle work_schedule_banner_disabled" do
    user = add_test_agent(@account)
    put :toggle_work_schedule_banner, params: { id: user.agent.id }
    user.reload
    expect(user.text_uc01[:agent_preferences][:work_schedule_banner_disabled]).to be_truthy
  end

  it 'should enable toggle accessibility' do
    user = add_test_agent(@account)
    put :toggle_accessibility, params: { id: user.agent.id }
    user.reload
    expect(user.agent.accessibility_enabled?).to be_falsey
  end

  it 'should toggle toggle_dew_migration_banner' do
    user = add_test_agent(@account)
    put :toggle_dew_migration_banner, params: { id: user.agent.id }
    user.reload
    expect(user.agent.dew_migration_banner_dismissed?).to be_truthy
  end

  it "should invite multiple agents from getting_started page" do
    invited_user_email = Faker::Internet.email
    invited_user_email_1 = Faker::Internet.email
    put :create_multiple_items, params: { :agents_invite_email => [invited_user_email, invited_user_email_1] }
    invited_user = @account.users.find_by(email: invited_user_email)
    expect(invited_user).to be_an_instance_of(User)
    invited_user1 = @account.users.find_by(email: invited_user_email_1)
    expect(invited_user1).to be_an_instance_of(User)
  end

  it "should not invite multiple agents with existing email ID" do
    put :create_multiple_items, params: { :agents_invite_email => [@user.email] }
    expect(response.body).to match("Successfully sent")
  end

  it "should not invite multiple agents after exceeded agents limit" do
    allow_any_instance_of(Account).to receive(:can_add_agents?).and_return(false)
    put :create_multiple_items, params: { agents_invite_email: [@user.email] }
    expect(response.body).to match("You have exceeded your agents limit")
  end

  it "should info_for_node" do
    user = add_test_agent(@account)
    key = %{#{NodeConfig["rest_secret_key"]}#{@account.id}#{user.id}}
    hash = Digest::MD5.hexdigest(key)
    get :info_for_node, params: { :user_id => user.id, :hash => hash }
  end

  it "should not send info_for_node when hash is different" do
    user = add_test_agent(@account)
    get :info_for_node, params: { :user_id => user.id, :hash => "2fe70832f759a712cfd1947aa778" }
    expect(response.body).to match("Access denied!")
  end

  it "should list all agent fields" do
    allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
    get :fields
    expect(response.body).to match("First Name")
    expect(response.body).to match("Mobile Phone")
    expect(response.body).to match("Background Information")
    expect(response.body).to match("Address")
  end

  it 'should not return user field groups for old sandbox' do
    allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
    create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'Department', editable_in_signup: 'true'))
    get :fields, params: { include: 'user_field_groups' }
    expect(JSON.parse(response.body)['user_field_groups']).to be_nil
  end

  context "privacy" do

    before(:each) {
      @test_user = add_test_agent(@account)
    }

    it "forgetting a user" do
      email = @test_user.email
      create_ticket({ requester_id: @test_user.id, status: 2 })
      Sidekiq::Testing.inline! do
        post :forget, params: { id: @test_user.agent.id }
        opt = { user_id: @test_user.id }
        opt.merge!(options: {agent: true}) if @test_user.agent?
        SidekiqWorker.enqueue(ForgetUser, opt)
      end
      expect(@account.activities.last.description).to be_eql("user.privacy.activities.forget.long")
      expect(@test_user.tickets.count).to be_eql(0)
      expect(@test_user.notes.count).to be_eql(0)
      expect(@account.all_agents.find_by(id: @test_user.agent.id)).to be_eql(nil)
      expect(@account.all_users.find_by(email: email)).to be_eql(nil)
      expect(@account.all_users.find_by(id: @test_user.id)).to be_an_instance_of(User)
    end

    it "forgetting a user with support scores data present" do
      create_ticket({ requester_id: @test_user.id, status: 2 })
      @account.support_scores.create({workspace_id: Workspace.primary_workspace_display_id, user_id: @test_user.id, score_trigger: Gamification::Scoreboard::Constants::UNHAPPY_CUSTOMER })
      Sidekiq::Testing.inline! do
        post :forget, params: { id: @test_user.agent.id }
        expect(@test_user.support_scores.length).to be_eql(0)
      end
    end

    it "forgetting a user should not enqueue block_user" do
      check_forget_without_enqueuing_block_user do
        post :forget, params: { id: @test_user.agent.id }
      end
    end

    it 'should able to forgetting the agent and checking whether delete_freshid_user_role_mapping is being invoked' do
      allow_any_instance_of(Account).to receive(:er_rbac_platform_integration?).and_return(true)
      allow_any_instance_of(UserRole).to receive(:delete_freshid_user_role_mapping).and_return(true)
      expect_any_instance_of(UserRole).to receive(:delete_freshid_user_role_mapping)
      post :forget, params: { id: @test_user.agent.id }
    end

    it "should trigger security_notification while forgetting_agent" do
      user = add_test_agent(@account)
      @request.env['HTTP_REFERER'] = 'sessions/new'
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        post :forget, params: { id: user.agent.id }
        job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
        expect( job.size == 1 )
        job[0]["args"][0]["performable"].should include(I18n.t('mailer_notifier.security_notification.agent_delete.subject', account_name: @account.name ))
      end
    end

    it "forgetting a user with failure" do
      email = @test_user.email
      create_ticket({ requester_id: @test_user.id, status: 2 })
      allow_any_instance_of(User).to receive(:forget).and_return(false)
      post :forget, params: { :id => @test_user.agent.id }
      expect(flash[:warning]).to match(I18n.t('user.privacy.forget_failed'))
      expect(response).to redirect_to("/sessions/new")
    end

    it "Agent can't forget own account" do
      post :forget, params: { id: @agent.agent.id }
      expect(flash[:warning]).to match(I18n.t('user.privacy.forget_failed'))
    end

    it 'account admins can forget account admins' do
      admin = add_test_agent(@account, role: Role.find_by(name: 'Account Admin').id)
      acc_admin = add_test_agent(@account, role: Role.find_by(name: 'Account Admin').id)
      log_in(admin)
      post :forget, params: { id: acc_admin.agent.id }
      acc_admin.reload
      expect(acc_admin.forgotten?).to be_truthy
    end

    it "forgetting an oncall user should enqueue oncall worker" do
      Sidekiq::Worker.clear_all
      user = add_test_agent(@account)
      user.ocs_in_sync = true
      user.save(validate: false)
      Sidekiq::Testing.fake! do
        post :forget, params: { id: user.agent.id }
        job = Sidekiq::Queues.jobs_by_queue["oncall_management_low"].detect { |job| job["class"].eql?("Ocs::Worker::ForgetUser") }
        job["args"][0]["product_user_id"].should eql(user.id)
      end
      user.ocs_in_sync = false
      user.save(validate: false)
    end

    it "forgetting a non oncall user should not enqueue oncall worker" do
      Sidekiq::Worker.clear_all
      user = add_test_agent(@account)
      Sidekiq::Testing.fake! do
        post :forget, params: { id: user.agent.id }
        job = Sidekiq::Queues.jobs_by_queue["oncall_management_low"].detect { |job| job["class"].eql?("Ocs::Worker::ForgetUser") }
        job.should eql nil
      end
    end

    it "opting out of analytics" do
      post :toggle_opt_out_of_analytics, params: { :id => @test_user.agent.id }
      expect(@account.activities.last.description).to be_eql("user.privacy.activities.opt_out_of_analytics.long")
      analytics = @account.users.find(@test_user.id).analytics_disabled?
      expect(analytics).to be_eql(true)
    end

    it "opting out of analytics with failure" do
      allow_any_instance_of(User).to receive(:opt_out_of_analytics).and_return(false)
      post :toggle_opt_out_of_analytics, params: { :id => @test_user.agent.id }
      expect(flash[:warning]).to match("#{I18n.t('user.privacy.opt_out_of_analytics_failed')}")
      expect(response).to redirect_to("/sessions/new")
    end

    it "opting in for analytics" do
      @test_user.toggle_opt_out_of_analytics
      post :toggle_opt_out_of_analytics, params: { :id => @test_user.agent.id }
      expect(@account.activities.last.description).to be_eql("user.privacy.activities.opt_in_for_analytics.long")
      analytics = @account.users.find(@test_user.id).analytics_disabled?
      expect(analytics).to be_eql(false)
    end

    it "should save freshchat restore id" do
      post :save_freshchat_restore_id, params: {restore_id: "randomrestoreid"}
      expect(JSON.parse(response.body)["freshchat_restore_id"]).to be_eql(true)
      expect(User.current.agent.freshchat_restore_id).to be_eql "randomrestoreid"
    end
  end

  context "Freshid V2 cases" do
    before_all do
      RSpec::Mocks.with_temporary_scope do
        @temp = @account
        Account.reset_current_account
        freshid_exception_message = ""
        begin
          @freshid_v2_account = Account.where('freshid_account_id is not null').first
          if @freshid_v2_account.nil?
            @freshid_v2_account = create_test_account("Freshid V2 Account", "freshid-v2-account", freshid_v2_account: true)
            @freshid_account_created = true
          end
          @freshid_v2_account.make_current
          allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
          @skip_freshid_test_cases = true if @freshid_v2_account.organisation.nil?
        rescue => e
          @skip_freshid_test_cases = true
          freshid_exception_message = e.message
        end
        skip("FreshID Server Down !! Skipping !! - Message - #{freshid_exception_message}") if @skip_freshid_test_cases
        @freshid_agent_role = @freshid_v2_account.roles.find_by(name: SpecConstants::AGENT)
      end
    end

    before(:each) do
      @acct_admin ||= begin
        acct_admin = @freshid_v2_account.send(:acct_admin)
        activate_freshid_user(acct_admin)
        acct_admin.reload
      end
      request.host = @freshid_v2_account.full_domain
      http_login(@acct_admin)
      clear_json
    end

    after(:all) do
      RSpec::Mocks.with_temporary_scope do
        allow(CloudAdapter::Storage).to receive(:batch_delete_with_prefix).and_return(true) unless @skip_freshid_test_cases
        @account = @temp
        @account.make_current
      end
    end

    it "create new agent in freshid v2" do
      email = Faker::Internet.email
      post :create, format: :json, params: { agent: { occasional: "false",
                                signature_html: "Cheers!",
                                user_id: "",
                                ticket_permission: "1"
                                },
                    user: { helpdesk_agent: true,
                                first_name: Faker::Lorem.characters(number: 10),
                                last_name: Faker::Lorem.characters(number: 10),
                                email: email,
                                time_zone: "Chennai",
                                job_title: "Support Agent",
                                phone: Faker::PhoneNumber.phone_number,
                                language: "en",
                                role_ids: [[{name: "#{@freshid_agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"}].to_json]
                              }
                  }
      db_user = @freshid_v2_account.users.reload.find_by(email: email)
      expect(db_user).to be_an_instance_of(User)
      # check freshid auth is filled.
      expect(db_user.freshid_authorization).should_not be_nil
    end

    it 'create new agent in freshid v2 with client id in params', account_mode: :msp do
      email = Faker::Internet.email
      post :create, format: :json, params: { agent: { occasional: 'false',
                                                      signature_html: 'Cheers!',
                                                      user_id: '',
                                                      ticket_permission: '1'
      },
                                             user: { helpdesk_agent: true,
                                                     first_name: Faker::Lorem.characters(number: 10),
                                                     last_name: Faker::Lorem.characters(number: 10),
                                                     email: email,
                                                     time_zone: 'Chennai',
                                                     job_title: 'Support Agent',
                                                     phone: Faker::PhoneNumber.phone_number,
                                                     language: 'en',
                                                     belongs_to_workspace_ids: Client::MSP_CLIENT_DISPLAY_ID.to_s
                                             }
      }
      db_user = @freshid_v2_account.users.reload.find_by(email: email)
      expect(db_user).to be_an_instance_of(User)
    end

    it "update FID attributes for existing freshid agent - should not throw error" do
      email = Faker::Internet.email
      post :create, format: :json, params: { agent:  { occasional: "false",
                                signature_html: "Cheers!",
                                user_id: "",
                                ticket_permission: "1"
                                },
                    user: { helpdesk_agent: true,
                                first_name: Faker::Lorem.characters(number: 10),
                                last_name:  Faker::Lorem.characters(number: 10),
                                email: email,
                                time_zone: "Chennai",
                                job_title: "Support Agent",
                                phone: Faker::PhoneNumber.phone_number,
                                language: "en",
                                role_ids: [[{name: "#{@freshid_agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"}].to_json]
                              }
                  }
      db_user = @freshid_v2_account.users.reload.find_by(email: email)
      put :update, params: { id: db_user.agent.id, agent: {}, user: {role_ids: @user.role_ids, first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, phone: Faker::PhoneNumber.phone_number} }, format: :json
      db_user.reload
      expect(db_user.job_title).to eql('Support Agent')
      expect(db_user.helpdesk_agent).to be(true)
    end

    it "update NON-FID attributes for existing freshid agent - should not throw error" do
      email = Faker::Internet.email
      post :create, params: { agent: { occasional: "false",
                                signature_html: "Cheers!",
                                user_id: "",
                                ticket_permission: "1"
                                },
                    user:  { helpdesk_agent: true,
                                first_name: Faker::Lorem.characters(number: 10),
                                last_name: Faker::Lorem.characters(number: 10),
                                email: email,
                                time_zone: "Chennai",
                                job_title: "Support Agent",
                                phone:  Faker::PhoneNumber.phone_number,
                                language:  "en",
                                role_ids: [[{name: "#{@freshid_agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"}].to_json]
                              } }, format: :json
      db_user = @freshid_v2_account.users.reload.find_by(email: email)
      description = Faker::Lorem.paragraph
      address = Faker::Lorem.words.join(",")
      put :update, params: { id: db_user.agent.id, agent: {}, user: {description: description, address: address}, format: :json }
      db_user.reload
      expect(db_user.description).to eql(description)
      expect(db_user.address).to eql(address)
    end

    it 'update NON-FID attributes for existing freshid agent - should not throw error when passing belongs_to_workspace_ids', account_mode: :msp do
      email = Faker::Internet.email
      post :create, params: { agent: { occasional: 'false',
                                       signature_html: 'Cheers!',
                                       user_id: '',
                                       ticket_permission: '1'
      },
                              user:  { helpdesk_agent: true,
                                       first_name: Faker::Lorem.characters(number: 10),
                                       last_name: Faker::Lorem.characters(number: 10),
                                       email: email,
                                       time_zone: 'Chennai',
                                       job_title: 'Support Agent',
                                       phone:  Faker::PhoneNumber.phone_number,
                                       language:  'en'
                              } }, format: :json
      db_user = @freshid_v2_account.users.reload.find_by(email: email)
      description = Faker::Lorem.paragraph
      address = Faker::Lorem.words.join(",")
      put :update, params: { id: db_user.agent.id, agent: {}, user: { description: description, address: address, belongs_to_workspace_ids: '3' }, format: :json }
      db_user.reload
      expect(db_user.description).to eql(description)
      expect(db_user.address).to eql(address)
    end

    it "update nil for FID attributes for existing freshid agent - should not throw error - nilify gem impact" do
      email = Faker::Internet.email
      post :create, params: { agent: { occasional: "false",
                                signature_html: "Cheers!",
                                user_id: "",
                                ticket_permission: "1"
                                },
                    user: { helpdesk_agent: true,
                                first_name: Faker::Lorem.characters(number: 10),
                                email: email,
                                time_zone: "Chennai",
                                language: "en",
                                role_ids: [[{name: "#{@freshid_agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"}].to_json]
                              } }, format: :json
      db_user = @freshid_v2_account.users.reload.find_by(email: email)
      put :update, params: { id: db_user.agent.id, agent: {}, user: {phone: "", job_title: "", mobile: "", last_name: ""} }, format: :json
      db_user.reload
      expect(db_user.phone).to be_nil
      expect(db_user.mobile).to be_nil
      expect(db_user.job_title).to be_nil
      expect(db_user.last_name).to be_nil
    end

    it "Update email - Update new email in same FID user freshid" do
      email = Faker::Internet.email
      post :create, params: { agent: { occasional: "false",
                                signature_html:  "Cheers!",
                                user_id: "",
                                ticket_permission: "1"
                                },
                    user:  { helpdesk_agent: true,
                                first_name: Faker::Lorem.characters(number: 10),
                                last_name: Faker::Lorem.characters(number: 10),
                                email: email,
                                time_zone: "Chennai",
                                job_title: "Support Agent",
                                phone: Faker::PhoneNumber.phone_number,
                                language: "en",
                                role_ids: [[{name: "#{@freshid_agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"}].to_json]
                              } }, format: :json
      db_user = @freshid_v2_account.users.reload.find_by(email: email)
      old_fid_user_id = db_user.freshid_user_id
      new_email = Faker::Internet.email
      first_name = Faker::Name.first_name
      last_name = Faker::Name.last_name
      expect_any_instance_of(Freshid::V2::Models::User).to receive(:update).with(first_name: first_name, last_name: last_name, email: new_email)
      put :update, params: { id: db_user.agent.id, agent: {}, user: {email: new_email, first_name: first_name , last_name: last_name  }, format: :json }
      # check freshid auth is filled.
      db_user.reload
    end

    it "forget agent - freshid user" do
      email = Faker::Internet.email
      post :create, params: { agent: { occasional: "false",
                                signature_html: "Cheers!",
                                user_id: "",
                                ticket_permission: "1"
                                },
                    user: { helpdesk_agent:  true,
                                first_name: Faker::Lorem.characters(number: 10),
                                last_name: Faker::Lorem.characters(number: 10),
                                email: email,
                                time_zone: "Chennai",
                                job_title: "Support Agent",
                                phone:  Faker::PhoneNumber.phone_number,
                                language: "en",
                                role_ids: [[{name: "#{@freshid_agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"}].to_json]
                              } }, format: :json
      db_user = @freshid_v2_account.users.reload.find_by(email: email)
      post :forget, params: {id: db_user.agent.id }, format: :json
      db_user.reload
      # check freshid auth is empty.
      expect(db_user.freshid_authorization).to eql(nil)
    end

    it "Convert to contact - retains user in freshid" do
      email = Faker::Internet.email
      post :create, params: { agent: { occasional: "false",
                                signature_html: "Cheers!",
                                user_id: "",
                                ticket_permission: "1"
                                },
                    user: { helpdesk_agent: true,
                                first_name: Faker::Lorem.characters(number: 10),
                                last_name: Faker::Lorem.characters(number: 10),
                                email: email,
                                time_zone: "Chennai",
                                job_title: "Support Agent",
                                phone: Faker::PhoneNumber.phone_number,
                                language: "en",
                                role_ids: [[{name: "#{@freshid_agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"}].to_json]
                              } }, format: :json
      db_user = @freshid_v2_account.users.reload.find_by(email: email)
      put :convert_to_contact, params: {id: db_user.agent.id }, format: :json
      db_user.reload
      # check freshid auth is filled.
      expect(db_user.helpdesk_agent).to be_falsey
      expect(db_user.freshid_authorization).should_not be_nil
    end

    # rubocop:disable Rails/DynamicFindBy
    it "update FID attributes for existing freshid agent in Freshid V2" do
      email = Faker::Internet.email
      fid_user = Freshid::V2::Models::User.new({ email: email, alias: [] })
      allow(Freshid::V2::Models::User).to receive(:find_by_id).and_return(fid_user)
      post :create, params: { agent: { occasional: 'false',
                                  signature_html: 'Cheers!',
                                  user_id: '',
                                  ticket_permission: '1'
      },
                      user: { helpdesk_agent: true,
                                 first_name: Faker::Lorem.characters(number: 10),
                                 last_name: Faker::Lorem.characters(number: 10),
                                 email: email,
                                 time_zone: 'Chennai',
                                 job_title: 'Support Agent',
                                 phone: Faker::PhoneNumber.phone_number,
                                 language: "en",
                                 role_ids: [[{name: "#{@freshid_agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"}].to_json]
                      } }, format: :json
      db_user = @freshid_v2_account.users.reload.find_by(email: email)
      first_name = Faker::Name.first_name
      last_name = Faker::Name.last_name
      expect_any_instance_of(Freshid::V2::Models::User).to receive(:update).with(first_name: first_name, last_name: last_name)
      put :update, params: { id: db_user.agent.id, agent: {}, user: {role_ids: @user.role_ids, first_name: first_name, last_name: last_name } }, format: :json
    end
    # rubocop:enable Rails/DynamicFindBy

    it "update FID attributes for existing freshid agent - show validation message for Freshid V2 account" do
      email = Faker::Internet.email
      primary_workspace = Workspace.primary_workspace
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: @freshid_agent_role.id, role_type: 2  }] }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      first_name = Faker::Lorem.characters(number: 130)
      last_name = Faker::Lorem.characters(number: 130)
      job_title = Faker::Lorem.characters(number: 130)
      phone_number = Faker::Lorem.characters(number: 130)
      mobile_number = Faker::Lorem.characters(number: 130)
      put :update, params: { id: user.agent.id, agent: {}, user: {role_ids: @user.role_ids, first_name: first_name, last_name: last_name,  job_title: job_title, phone: phone_number, mobile: mobile_number } }, format: :json
      parsed_response = JSON.parse(response.body)
      error_message = parsed_response["message"]
      expected_errors = [
        "First name is too long (maximum is 128 characters)",
        "Last name is too long (maximum is 128 characters)",
        "Title is too long (maximum is 128 characters)",
        "Work Phone is too long (maximum is 50 characters)",
        "Mobile Phone is too long (maximum is 50 characters)"
      ]
      expect(parsed_response["success"]).to be_falsey
      actual_errors = error_message.split('<br/>')
      expected_errors.each_with_index do |expected_error, index|
      expect(actual_errors[index]).to eq(expected_error)
    end
    end

    # rubocop:disable Rails/DynamicFindBy
    it "update profile image for existing freshid agent in Freshid V2" do
      allow_any_instance_of(described_class).to receive(:sanitize_agent_type).and_return(true)
      email = Faker::Internet.email
      fid_user = Freshid::V2::Models::User.new({ email: email, alias: [] })
      allow(Freshid::V2::Models::User).to receive(:find_by_id).and_return(fid_user)
      post :create, params: { agent: { occasional: 'false',
                               signature_html: 'Cheers!',
                               user_id: '',
                               ticket_permission: '1',
                               license_type: Agent.license_types['it_agent']
      },
                      user: { helpdesk_agent: true,
                              first_name: Faker::Lorem.characters(number: 10),
                              last_name: Faker::Lorem.characters(number: 10),
                              email: email,
                              time_zone: 'Chennai',
                              job_title: 'Support Agent',
                              phone: Faker::PhoneNumber.phone_number,
                              language: "en",
                              role_ids: [[{name: "#{@freshid_agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"}].to_json]
                      } }, format: :json
      first_name = Faker::Name.first_name
      last_name = Faker::Name.last_name
      phone_number = Faker::PhoneNumber.phone_number
      db_user = @freshid_v2_account.users.reload.find_by(email: email)
      @request.headers["Content-Type"] = 'application/json'
      expect_any_instance_of(Freshid::V2::Models::User).to receive(:update).with(first_name: first_name, last_name: last_name, phone: phone_number)
      put :update, params: { id: db_user.agent.id, agent: {}, user: {role_ids: @user.role_ids, first_name: first_name, last_name: last_name, phone: phone_number, avatar_attributes: { content: Rack::Test::UploadedFile.new('spec/fixtures/files/facebook.png', 'image/png')}, image_avatar_data: "data:image/png;base64,#{Base64.encode64(File.read('spec/fixtures/files/facebook.png'))}" } }, format: :json
    end
    # rubocop:enable Rails/DynamicFindBy

    it "destroy profile image for existing freshid agent - in Freshid V2" do
      allow_any_instance_of(described_class).to receive(:sanitize_agent_type).and_return(true)
      email = Faker::Internet.email
      fid_user = Freshid::V2::Models::User.new({ email: email, alias: [] })
      allow(Freshid::V2::Models::User).to receive(:find_by_id).and_return(fid_user)
      post :create, params: { agent: { occasional: 'false',
                                  signature_html: 'Cheers!',
                                  user_id: '',
                                  ticket_permission: '1',
                                  license_type: "it_agent"
      },
                      user: { avatar_attributes: { content: Rack::Test::UploadedFile.new('spec/fixtures/files/facebook.png', 'image/png')},
                                 image_avatar_data: "data:image/png;base64,#{Base64.encode64(File.read('spec/fixtures/files/facebook.png'))}",
                                 helpdesk_agent: true,
                                 first_name: Faker::Lorem.characters(number: 10),
                                 last_name:  Faker::Lorem.characters(number: 10),
                                 email:  email,
                                 time_zone: 'Chennai',
                                 job_title: 'Support Agent',
                                 phone: Faker::PhoneNumber.phone_number,
                                 language: 'en',
                                 role_ids: [[{name: "#{@freshid_agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"}].to_json]
                      } },format: :json
      db_user = @freshid_v2_account.users.reload.find_by(email: email)
      first_name = Faker::Name.first_name
      last_name = Faker::Name.last_name
      phone_number = Faker::PhoneNumber.phone_number
      @request.headers["Content-Type"] = 'application/json'
      expect_any_instance_of(Freshid::V2::Models::User).to receive(:update).with(first_name: first_name, last_name: last_name, phone: phone_number)
      put :update, params: { id: db_user.agent.id, agent: {}, user: {role_ids: @user.role_ids, first_name: first_name, last_name: last_name, phone: phone_number, avatar_attributes: { content: Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png', 'image/png'), _destroy: '1'}} }, format: :json
      response.status.should eql(200)
    end

    it "should not update user with existing primary email ID - in Freshid V2" do
      email = Faker::Internet.email
      existing_user = add_new_user(@freshid_v2_account)
      primary_workspace = Workspace.primary_workspace
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: @freshid_agent_role.id, role_type: 2  }] }
        ]
      }
      user = add_test_esm_agent(@freshid_v2_account, ws_info)
      first_name = Faker::Name.first_name
      last_name = Faker::Name.last_name
      put :update, params: { id: user.agent.id, agent: {}, user: {role_ids: @user.role_ids, first_name: first_name, last_name: last_name, email: existing_user.email} }, format: :json
      expect(response.body).to match("Email has already been taken")
    end
  end

  context "Access control cases" do
    before(:each) do
      log_in(@agent)
      clear_json
    end

    it "Create an agent  with global scope" do
      test_email = Faker::Internet.email
      agent_role = @account.roles.find_by(name: "IT Agent")
      role_hash_arr = [{name: "#{agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"}]
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        post :create, params: { agent: { occasional: "false",
                                    signature_html: "Cheers!",
                                    user_id: ""
                                    },
                        user: {
                                    helpdesk_agent: true,
                                    first_name: Faker::Lorem.characters(number: 10),
                                    last_name: Faker::Lorem.characters(number: 10),
                                    email: test_email,
                                    language: "en",
                                    role_ids: [role_hash_arr.to_json]
                                  }
                      }
        created_user = @account.user_emails.user_for_email(test_email)
        expect(created_user).to be_an_instance_of(User)
        expect(created_user.agent).to be_an_instance_of(Agent)
        job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
        success = false
        job.each do |value|
          next unless value["args"][0]["performable"].include?("admin_alert_mail")
          success = true
          value["args"][0]["performable"].should include(I18n.t('mailer_notifier.security_notification.agent_create.subject', account_name: @account.name ))
          break
        end
        expect( success == true )
      end
    end

    it "Create an agent  with all groups scope" do
      test_email = Faker::Internet.email
      agent_role = @account.roles.find_by(name: "IT Agent")
      role_hash_arr = [{name: "#{agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["member_groups"]}"}]
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        post :create, params: { agent: { occasional: "false",
                                    signature_html: "Cheers!",
                                    user_id: ""
                                    },
                        user: {
                                    helpdesk_agent: true,
                                    first_name: Faker::Lorem.characters(number: 10),
                                    last_name: Faker::Lorem.characters(number: 10),
                                    email: test_email,
                                    language: "en",
                                    role_ids: [role_hash_arr[0][:name]]
                                  }
                      }
        created_user = @account.user_emails.user_for_email(test_email)
        expect(created_user).to be_an_instance_of(User)
        expect(created_user.agent).to be_an_instance_of(Agent)
        job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
        success = false
        job.each do |value|
          next unless value["args"][0]["performable"].include?("admin_alert_mail")
          success = true
          value["args"][0]["performable"].should include(I18n.t('mailer_notifier.security_notification.agent_create.subject', account_name: @account.name ))
          break
        end
        expect( success == true )
      end
    end

    it "Create an agent  with assigned scope" do
      test_email = Faker::Internet.email
      agent_role = @account.roles.find_by(name: "IT Agent")
      role_hash_arr = [{name: "#{agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["assigned_items"]}"}]
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        post :create, params: { agent: { occasional: "false",
                                    signature_html: "Cheers!",
                                    user_id: ""
                                    },
                        user: {
                                    helpdesk_agent: true,
                                    first_name: Faker::Lorem.characters(number: 10),
                                    last_name: Faker::Lorem.characters(number: 10),
                                    email: test_email,
                                    language: "en",
                                    role_ids: [role_hash_arr[0][:name]]
                                  }
                      }
        created_user = @account.user_emails.user_for_email(test_email)
        expect(created_user).to be_an_instance_of(User)
        expect(created_user.agent).to be_an_instance_of(Agent)
        job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
        success = false
        job.each do |value|
          next unless value["args"][0]["performable"].include?("admin_alert_mail")
          success = true
          value["args"][0]["performable"].should include(I18n.t('mailer_notifier.security_notification.agent_create.subject', account_name: @account.name ))
          break
        end
        expect( success == true )
      end
    end

    it "Create an agent  with spec groups scope" do
      @account.add_feature(:advanced_access_control)
      @account.reset_feature_from_cache_variable
      test_email = Faker::Internet.email
      agent_role = @account.roles.find_by(name: "IT Agent")
      group_id = @account.groups.first.id
      role_hash_arr = [{name: "#{agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["specified_groups"]}", value: ["#{group_id}"]}]
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        post :create, params: { agent: { occasional: "false",
                                    signature_html: "Cheers!",
                                    user_id: "",
                                    ticket_permission: "1",
                                    group_list: "#{group_id}"
                                    },
                        user: {
                                    helpdesk_agent: true,
                                    first_name: Faker::Lorem.characters(number: 10),
                                    last_name: Faker::Lorem.characters(number: 10),
                                    email: test_email,
                                    language: "en",
                                    role_ids: [role_hash_arr[0][:name]]
                                  }
                      }
        created_user = @account.user_emails.user_for_email(test_email)
        expect(created_user).to be_an_instance_of(User)
        expect(created_user.agent).to be_an_instance_of(Agent)
        job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
        success = false
        job.each do |value|
          next unless value["args"][0]["performable"].include?("admin_alert_mail")
          success = true
          value["args"][0]["performable"].should include(I18n.t('mailer_notifier.security_notification.agent_create.subject', account_name: @account.name ))
          break
        end
        expect( success == true )
        @account.remove_feature(:advanced_access_control)
        @account.reset_feature_from_cache_variable
      end
    end

    it "Should not throw an error when same role is assigned in multiple scopes" do
      test_email = Faker::Internet.email
      agent_role = @account.roles.find_by(name: "IT Agent")
      role_hash_arr = [{name: "#{agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"},{name: "#{agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["member_groups"]}"}]
      post :create, params: { agent: { occasional: "false",
                                  signature_html: "Cheers!",
                                  user_id: ""
                                  },
                      user: {
                                  helpdesk_agent: true,
                                  first_name: Faker::Lorem.characters(number: 10),
                                  last_name: Faker::Lorem.characters(number: 10),
                                  email: test_email,
                                  language: "en",
                                  role_ids: [role_hash_arr.to_json]
                                }
                    }
      created_user = @account.user_emails.user_for_email(test_email)
      expect(created_user).to be_an_instance_of(User)
    end

    it "Should not throw an error when group_id is not given for specific groups scope" do
      @account.add_feature(:advanced_access_control)
      @account.reset_feature_from_cache_variable
      test_email = Faker::Internet.email
      agent_role = @account.roles.find_by(name: "IT Agent")
      group_id = @account.groups.first.id
      role_hash_arr = [{name: "#{agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["specified_groups"]}"}]
      post :create, params: { agent: { occasional: "false",
                                  signature_html: "Cheers!",
                                  user_id: "",
                                  ticket_permission: "1",
                                  :group_list => "#{group_id}"
                                  },
                      user: {
                                  helpdesk_agent: true,
                                  first_name: Faker::Lorem.characters(number: 10),
                                  last_name: Faker::Lorem.characters(number: 10),
                                  email: test_email,
                                  language: "en",
                                  role_ids: [role_hash_arr.to_json]
                                }
                    }
      created_user = @account.user_emails.user_for_email(test_email)
      expect(created_user).to be_an_instance_of(User)
    end

    it "Should not throw an error when no role is selected" do
      @account.add_feature(:advanced_access_control)
      @account.reset_feature_from_cache_variable
      test_email = Faker::Internet.email
      post :create, params: { agent: { occasional: "false",
                                  user_id: ""
                                  },
                      user: {
                                  helpdesk_agent: true,
                                  first_name: Faker::Lorem.characters(number: 10),
                                  last_name: Faker::Lorem.characters(number: 10),
                                  email: test_email,
                                  language: "en",
                                  role_ids: [[].to_json]
                                }
                    }
      created_user = @account.user_emails.user_for_email(test_email)
      expect(created_user).to be_an_instance_of(User)
    end

    it "Update an agent with new role and global scope" do
      new_agent_role = @account.roles.find_by(name: "IT Supervisor")
      role_hash_arr = [{name: "#{new_agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"}]
      user = add_test_agent(@account)
      put :update, params: { id: user.agent.id, agent: { occasional: user.agent.occasional},
                                    user: {
                                              helpdesk_agent: true,
                                              first_name: Faker::Lorem.characters(number: 10),
                                              last_name: Faker::Lorem.characters(number: 10),
                                              role_ids: [role_hash_arr[0][:name]]
                                            } }
      edited_user = @account.user_emails.user_for_email(user.email)
      expect(edited_user.user_roles.pluck(:role_id)).to include(new_agent_role.id)
    end

    it "Update an agent with different scope" do
      new_agent_role = @account.roles.find_by(name: "IT Supervisor")
      role_hash_arr = [{role_id: new_agent_role.id.to_s, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"].to_s}]
      user = add_test_agent(@account)
      put :update, params: {  id: user.agent.id, agent: { occasional: user.agent.occasional},
                                    user: {
                                              helpdesk_agent: true,
                                              first_name: Faker::Lorem.characters(number: 10),
                                              last_name: Faker::Lorem.characters(number: 10),
                                              role_ids: [role_hash_arr[0][:role_id]]
                                            } }
      edited_user = @account.user_emails.user_for_email(user.email)
      expect(edited_user.user_roles.pluck(:role_id)).to include(new_agent_role.id)
    end

    it "should not delete roles if user update throws exception" do
      begin
        agent = add_test_agent(@account, {user_roles_attributes: [{ role_id: Role.find_by(name: 'IT Agent').id}, { role_id: Role.find_by(name: 'Problem Manager').id}]})
        agent.roles.find(1).delete
        allow_any_instance_of(User).to receive(:update!).and_raise(ActiveRecord::RecordInvalid.new(User.new))
        errors = ActiveModel::Errors.new(User.new)
        errors.add(:first_name)
        allow_any_instance_of(User).to receive(:errors).and_return(errors)
        role_hash_arr = [{name: "#{Role.find_by(name: 'IT Agent').id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"}]
        put :update, format: :json, params: { id: agent.agent.id, agent: {occasional: true}, user: { role_ids: [role_hash_arr.to_json] } }
        updated_agent = User.find(agent.id)
        expect(updated_agent.roles.count).to be_eql(2)
        expect(updated_agent.occasional_agent?).to be_falsey
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end
    end

    it "should not update user if agent update throws exception" do
      begin
        agent = add_test_agent(@account, {job_title: "hello", role_id: rand(100..1000), user_roles_attributes: [{ role_id: Role.find_by(name: 'IT Agent').id}, { role_id: Role.find_by(name: 'Problem Manager').id}]})
        agent.roles.find(1).delete
        allow_any_instance_of(Agent).to receive(:update!).and_raise(ActiveRecord::RecordInvalid.new(User.new))
        errors = ActiveModel::Errors.new(Agent.new)
        errors.add(:occasional)
        allow_any_instance_of(Agent).to receive(:errors).and_return(errors)
        role_hash_arr = [{name: "#{Role.find_by(name: 'IT Agent').id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"}]
        put :update, format: :xml, params: { id: agent.agent.id, agent: {occasional: true}, user: { job_title: "updated-title", role_ids: [role_hash_arr.to_json] } }
        updated_agent = User.find(agent.id)
        expect(updated_agent.job_title).to_not be_eql("updated-title")
        expect(updated_agent.roles.count).to be_eql(2)
        expect(updated_agent.occasional_agent?).to be_falsey
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end
    end

    it "should perform agent export Successfully" do
      allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
      Sidekiq::Worker.clear_all
      Sidekiq::Queue.new('export_agents').clear
      @account.add_feature(:agent_assignability)
      @account.reset_feature_from_cache_variable
      Sidekiq::Testing.disable! do
        create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'Department', editable_in_signup: 'true'))
        job_count = Sidekiq::Queue.new('module_export').size
        post :export_csv, params: { 'data_hash' => '', 'export_fields' => { 'Occasional Agent' => 'occasional', 'First Name' => 'first_name', 'Last Name' => 'last_name', 'Title' => 'job_title', 'Email' => 'email', 'Work Phone' => 'phone', 'Mobile Phone' => 'mobile', 'Location' => 'location_name', 'Department' => 'department_names_csv' , 'Department Head' => 'department_head', 'Reporting Manager' => 'reporting_manager', 'Groups' => 'member_of', 'Observer Groups' => 'observer_of', 'Time Zone' => 'time_zone', 'Time Format' => 'time_format', 'Language' => 'language', 'Roles and Scope' => 'roles_scope', 'Level' => 'agent_level', 'Last Activity' => 'last_active_on' } }
        expect(response.code).to eql '302'
        expect(Sidekiq::Queue.new('module_export').size).to be_eql(job_count + 1)
        expect(flash[:info]).to eql I18n.t('agent.export_successful')
      end
      @account.remove_feature(:agent_assignability)
      @account.reset_feature_from_cache_variable
    end

    it "should perform agent export Successfully with departments" do
      Sidekiq::Worker.clear_all
      Sidekiq::Queue.new('export_agents').clear
      @account.add_feature(:agent_assignability)
      @account.reset_feature_from_cache_variable
      create_contact_field(cf_params(type: 'date', field_type: 'custom_date', label: 'custom date', editable_in_signup: 'true'))
      agent = add_test_agent(@account, {job_title: "hello", role_id: rand(100..1000), user_roles_attributes: [{ role_id: Role.find_by(name: 'IT Agent').id}, { role_id: Role.find_by(name: 'Problem Manager').id}], custom_fields: { cf_custom_date: Time.zone.today }})
      department = create_itil_department
      department.department_users.create!(user_id: agent.id)
      Sidekiq::Testing.inline! do
        post :export_csv, params: { 'data_hash' => '', 'export_fields' => { 'Occasional Agent' => 'occasional', 'First Name' => 'first_name', 'Last Name' => 'last_name', 'Department' => 'department_names_csv' }}
        expect(response.code).to eql '302'
      end
      @account.remove_feature(:agent_assignability)
      @account.reset_feature_from_cache_variable
    end

    it "should fail to perm agent export due to invalid export field list" do
      post :export_csv, params: { "data_hash" => "", "export_fields" => {"Name11" => "agent_name11"} }
      expect(response.code).to eql "302"
      expect(flash[:warning]).to eql I18n.t('agent.invalid_export_params')
    end

  end

  it 'should not export and redirect to support page when manage agent privilege given but export agent privilege not given' do
    export_fields = { "First Name" => "first_name", "Last Name" => "last_name", "Title" => "job_title", "Email" => "email", "Work Phone" => "phone", "Mobile Phone" => "mobile",
                      "Department" => "department_names_csv" , "Reporting Manager" => "reporting_manager", "Address" => "address", "Time Zone" => "time_zone", "Language" => "language",
                      "Location" => "location_name", "Level" => "agent_level", "Occasional Agent" => "occasional", "Roles and Scope" => "roles_scope", "Groups" => "member_of",
                      "Description" => "description", "Last Active On" => "last_active_on", "Observer of" => "observer_of",
                      "Active" => "deleted"}
    role_params = { name: Faker::Lorem.characters(number: 10), privilege_list: ["manage_agents"] }
    role = create_role(role_params)
    agent = add_agent(@account, {role_ids:[role.id]})
    log_in(agent)
    Sidekiq::Testing.inline! do
      post :export_csv, params: { "data_hash" => "", "export_fields" => export_fields }, as: :json, format: :html
      expect(response.code).to eql "302"
      response.should redirect_to support_login_path
    end
  end

  it 'should not export and redirect to support page when export agent privilege given at workspace level' do
    export_fields = { "First Name" => "first_name", "Last Name" => "last_name", "Title" => "job_title", "Email" => "email", "Work Phone" => "phone", "Mobile Phone" => "mobile",
                      "Department" => "department_names_csv" , "Reporting Manager" => "reporting_manager", "Address" => "address", "Time Zone" => "time_zone", "Language" => "language",
                      "Location" => "location_name", "Level" => "agent_level", "Occasional Agent" => "occasional", "Roles and Scope" => "roles_scope", "Groups" => "member_of",
                      "Description" => "description", "Last Active On" => "last_active_on", "Observer of" => "observer_of",
                      "Active" => "deleted"}
    role_params = { name: Faker::Lorem.characters(number: 10), privilege_list: %w(manage_agents export_agents) }
    role = create_role(role_params)
    ws_info = {
      workspace_info: [
        { workspace_id: Workspace.primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: 1  }] }
      ]
    }
    agent = add_agent(@account, ws_info )
    log_in(agent)
    Sidekiq::Testing.inline! do
      post :export_csv, params: { "data_hash" => "", "export_fields" => export_fields }, as: :json, format: :html
      expect(response.code).to eql "302"
      response.should redirect_to support_login_path
    end
  end

  it 'should not forget the only workspace manager  to a restricted workspace' do

    @restricted_ws = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, display_id: (@account.workspaces.maximum(:display_id) + 3), restricted: true)
    @restricted_ws.save!
    @restricted_ws.make_current
    role_id = Role.first.id
    user_role_attributes = [{ role_id: role_id, workspace_id: @restricted_ws.display_id }]
    agent_options = { user_roles_attributes: user_role_attributes, ws_leader_of: [ @restricted_ws.display_id ] }
    @restricted_ws_user = add_agent(@account, agent_options)

    post :forget, params: { id: @restricted_ws_user.id }

    expect(@restricted_ws_user.helpdesk_agent).to be(true)
  end

  context 'Restricted Groups' do

    before(:each) do
      @restricted_group_agent = add_test_agent(@account)
      @restricted_group = create_group_with_agents(@account, {restricted: true, leader_list: [@restricted_group_agent.id], agent_list: [@restricted_group_agent.id]})
    end

    it 'should not deactivate the only group leader to a restricted group' do
      delete :destroy, params: { id: @restricted_group_agent.agent.id }
      expect(@restricted_group_agent.deleted).to be(false)
    end

    it 'should not convert_to_requester the only group leader to a restricted group' do
      allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)
      allow_any_instance_of(Agent).to receive_message_chain(:only_leader_groups, :present?).and_return(true)
      put :convert_to_contact, params: { id: @restricted_group_agent.agent.id }
      @restricted_group_agent.reload
      expect(@restricted_group_agent.helpdesk_agent).to be(true)
    end

    it 'should not forget the only group leader to a restricted group' do
      post :forget, params: { id: @restricted_group_agent.agent.id }
      expect(@restricted_group_agent.forgotten?).to be_falsey
    end

    it 'should not remove only group leader groups in update' do
      put :update, params: { id: @restricted_group_agent.agent.id, agent: { group_list: ""}, user: {} }
      expect(@restricted_group_agent.groups.map(&:id)).to match_array([@restricted_group.id])
    end

    it "should raise member addition approvals for approval_required groups on update" do
      member_agent = add_test_agent(@account)
      test_group = create_group_with_agents(@account, {restricted: true, approval_required: true, agent_list: [@agent.id], leader_list: [@agent.id]})
      put :update, params: { id: member_agent.agent.id, agent: { group_list: "#{test_group.id}" }, user: {} }
      create_approval_mapping_with_approvals(test_group, {actionable_data: member_agent.id, approval_status: :cancelled, actionable_method: :grant_leader_permission})
      member_agent.reload
      agent_groups = member_agent.groups.map(&:id)
      approval_mapping = test_group.approval_module_mappings.find_by(actionable_data: member_agent.id)
      approval_entries = [create_approval({status: 3, member_id: member_agent.id})]
      expect(agent_groups).not_to include(member_agent.id)
      approval_entries.count.should eql test_group.agents.count
      approval_mapping.should_not be_nil
    end

    it "should raise member addition approvals for approval_required groups on create" do
      test_group = create_group_with_agents(@account, {restricted: true, approval_required: true, agent_list: [@agent.id], leader_list: [@agent.id]})
      test_email = Faker::Internet.email
      post :create, params: { agent: { occasional: "false",
                                user_id:  "",
                                group_list:"#{test_group.id}"
                                },
                        user: { helpdesk_agent:  true,
                                first_name:  Faker::Lorem.characters(number: 10),
                                last_name:  Faker::Lorem.characters(number: 10),
                                email: test_email,
                                time_zone:  "Chennai",
                                job_title: "Support Agent",
                                role_ids:  [[{name: "#{@agent_role.id}", operator: "#{User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}"}].to_json],
                              }
                  }
      created_user = @account.user_emails.user_for_email(test_email)
      create_approval_mapping_with_approvals(test_group, {actionable_data: created_user.id, approval_status: :cancelled, actionable_method: :grant_leader_permission})
      agent_groups = created_user.groups.map(&:id)
      approval_mapping = test_group.approval_module_mappings.find_by(actionable_data: created_user.id)
      approval_entries = [create_approval({status: 3, member_id: created_user.id})]
      expect(agent_groups).not_to include(created_user.id)
      approval_entries.count.should eql test_group.agents.count
      approval_mapping.should_not be_nil
    end

    it "should cancel member addition approvals for approval_required groups" do
      member_agent = add_test_agent(@account)
      test_group = create_group_with_agents(@account, restricted: true, approval_required: true, agent_list: [@agent.id], leader_list: [@agent.id])
      put :update, params: { id: member_agent.agent.id, agent: { group_list: "#{test_group.id}" }, user: {} }
      member_agent.reload
      put :update, params: { id: member_agent.agent.id, agent: { group_list: "" }, user: {} }
      create_approval_mapping_with_approvals(test_group, {actionable_data: member_agent.id, approval_status: :cancelled, actionable_method: :grant_leader_permission})
      agent_groups = member_agent.groups.map(&:id)
      approval_mapping = test_group.approval_module_mappings.find_by(actionable_data: member_agent.id)
      approval_entries = [create_approval({status: 3, member_id: member_agent.id})]
      expect(agent_groups).not_to include(member_agent.id)
      approval_entries.map(&:approval_status).uniq[0].should eql(3)
      approval_mapping.approval_status.should eql(3)
    end

    it "should cancel member addition approvals for approval_required groups on agent deactivation" do
      member_agent = add_test_agent(@account)
      test_group = create_group_with_agents(@account, restricted: true, approval_required: true, agent_list: [@agent.id], leader_list: [@agent.id])
      put :update, params: { id: member_agent.agent.id, agent: { group_list: "#{test_group.id}" }, user: {} }
      member_agent.reload
      delete :destroy, params: { id: member_agent.agent.id }
      create_approval_mapping_with_approvals(test_group, {actionable_data: member_agent.id, approval_status: :cancelled, actionable_method: :grant_leader_permission})
      agent_groups = member_agent.groups.map(&:id)
      approval_mapping = test_group.approval_module_mappings.find_by(actionable_data: member_agent.id)
      approval_entries = [create_approval({status: 3, member_id: member_agent.id})]
      expect(agent_groups).not_to include(member_agent.id)
      approval_entries.map(&:approval_status).uniq[0].should eql(3)
      approval_mapping.approval_status.should eql(3)
    end

    it "should cancel member addition approvals for approval_required groups on agent forget" do
      member_agent = add_test_agent(@account)
      test_group = create_group_with_agents(@account, restricted: true, approval_required: true, agent_list: [@agent.id], leader_list: [@agent.id])
      put :update, params: { id: member_agent.agent.id, agent: { group_list: "#{test_group.id}" }, user: {} }
      member_agent.reload
      post :forget, params: { id: member_agent.agent.id }
      create_approval_mapping_with_approvals(test_group, {actionable_data: member_agent.id, approval_status: :cancelled, actionable_method: :grant_leader_permission})
      approval_mapping = test_group.approval_module_mappings.find_by(actionable_data: member_agent.id)
      approval_entries = [create_approval({status: 3, member_id: member_agent.id})]
      approval_entries.map(&:approval_status).uniq[0].should eql(3)
      approval_mapping.approval_status.should eql(3)
    end

    it "should cancel member addition approvals for approval_required groups on agent to requester conversion" do
      member_agent = add_test_agent(@account)
      test_group = create_group_with_agents(@account, {restricted: true, approval_required: true, agent_list: [@agent.id], leader_list: [@agent.id]})
      put :update, params: { id: member_agent.agent.id, agent: { group_list: "#{test_group.id}" }, user: {} }
      member_agent.reload
      put :convert_to_contact, params: { id: member_agent.agent.id }
      create_approval_mapping_with_approvals(test_group, {actionable_data: member_agent.id, approval_status: :cancelled, actionable_method: :grant_leader_permission})
      approval_mapping = test_group.approval_module_mappings.find_by(actionable_data: member_agent.id)
      approval_entries = [create_approval({status: 3, member_id: member_agent.id})]
      approval_entries.map(&:approval_status).uniq[0].should eql(3)
      approval_mapping.approval_status.should eql(3)
    end
  end

  context 'Forgetting a VIP User' do
    it "vip_user should be false" do
      forgotten_user = add_test_agent(@account, vip_user: true)
      Sidekiq::Testing.inline! do
        post :forget, params: { id: forgotten_user.agent.id }
        opt = { user_id: forgotten_user.id }
        opt.merge!(options: {agent: true}) if forgotten_user.agent?
        SidekiqWorker.enqueue(ForgetUser, opt)
      end
      expect(@account.all_users.find(forgotten_user.id).vip_user).to be_eql(false)
    end
  end

  context 'ESM enabled accounts enabled account' do

    it "should reactivate an agent esm_cloud type" do
      begin
        deactivated_agent = @account.all_deactivated_agents.first
        @request.env['HTTP_REFERER'] = 'sessions/new'
        allow_any_instance_of(User).to receive(:business_agent?).and_return(false)
        put :reactivate, params: { id: deactivated_agent.id }
        user = @account.users.find(deactivated_agent.user_id)
        expect(user.deleted).to be_falsey
            end
    end

    describe "Agent clone" do

      before_all do
        @account.add_feature(:agent_assignability)
        @account.reset_feature_from_cache_variable
        @primary_ws = Workspace.find_by(primary: true)
        @sd_agent_role = @account.roles.find_by(name: "IT Agent")
        @admin_role = @account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN)
        test_agent = add_test_esm_agent(@account, workspace_info: [{ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: @admin_role.id }] }, { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: @sd_agent_role.id }] } ])
        @agent_to_be_cloned = add_test_esm_agent(@account, workspace_info: [{ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: @admin_role.id }] }, { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: @sd_agent_role.id }] } ])
        @member_leader_group = create_group_with_agents(@account, {restricted: true, approval_required: true, leader_list: [@agent_to_be_cloned.id], agent_list: [@agent_to_be_cloned.id]})
        @member_group = create_group_with_agents(@account, {restricted: true, approval_required: true, leader_list: [test_agent.id], agent_list: [test_agent.id, @agent_to_be_cloned.id]})
        @observer_leader_group = create_group_with_agents(@account, {restricted: true, approval_required: true, leader_list: [@agent_to_be_cloned.id], observer_list: [@agent_to_be_cloned.id], agent_list: [@agent_to_be_cloned.id]})
        @approval_unrequired_group = create_group_with_agents(@account, {restricted: true, approval_required: false, leader_list: [@agent_to_be_cloned.id], agent_list: [@agent_to_be_cloned.id]})
        @observer_group = create_group_with_agents(@account, {restricted: true, approval_required: true, leader_list: [test_agent.id], agent_list: [test_agent.id, @agent_to_be_cloned.id], observer_list: [test_agent.id, @agent_to_be_cloned.id]})
        @unrestricted_group = create_group_with_agents(@account, {restricted: false, agent_list: [@agent_to_be_cloned.id]})
      end

      it 'should copy roles add only group without approval required' do
        test_email = Faker::Internet.email
        post :create, params: {
          cloned_agent_id: @agent_to_be_cloned.agent.id,
          user: {
            first_name: "Test agent",
            last_name: "lastname",
            email: test_email,
            helpdesk_agent: true
          },
          agent: { occasional: "false" }
        }
        agent = @account.users.find_by(email: test_email)
        expect(agent.group_ids).to match_array([@unrestricted_group.id, @approval_unrequired_group.id])
        expect(agent.roles.count).to eql @agent_to_be_cloned.roles.count
        expect(agent.roles.first.name).to eql @agent_to_be_cloned.roles.first.name
      end

      it 'should copy roles without copilot abilities when copilot license is exhausted' do
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(Account).to receive(:co_pilot_lic_count).and_return(10)
        freddy_role = create_role({ name: "Test Role #{(Time.now.to_f * 1000).to_i}", privilege_list: [:manage_tickets, :freddy_co_pilot, :ticket_summary_generator, :ai_solution_article_generator, :ai_writing_assistant, :reply_suggester, :ticket_field_suggester, :similar_incident_suggester, :ai_freddy_insights] })
        role_hash = {role_id: freddy_role.id, scope: 0, group_id: nil, workspace_id: @primary_ws.display_id}
        RoleAssignmentService::Create.new({role_hash: role_hash, user_obj: @agent_to_be_cloned}).call
        test_email = Faker::Internet.email
        allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(0)
        post :create, params: {
          cloned_agent_id: @agent_to_be_cloned.agent.id,
          user: {
            first_name: "Test agent",
            last_name: "lastname",
            email: test_email,
            helpdesk_agent: true
          },
          agent: { occasional: "false" }
        }
        agent = @account.users.find_by(email: test_email)
        expect(@agent_to_be_cloned.roles.count - 1).to eql agent.roles.count
        expect(agent.roles.any? { |role| role.name.eql?(freddy_role.name) }).to be_eql(false)
      end
    end

    it 'should update agents without roles, as roles are not mandatory' do
      allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)

      user = add_test_esm_agent(@account)
      agent = user.agent
      first_name = Faker::Lorem.characters(number: 10)
      put :update, params: { id: agent.id,
                             agent: { occasional: agent.occasional,
                                      scoreboard_level_id: agent.scoreboard_level_id
                                    },
                             user: {
                                      helpdesk_agent: true,
                                      first_name: first_name,
                                   }
                            }
      edited_user = @account.user_emails.user_for_email(user.email)
      expect(edited_user).to be_an_instance_of(User)
      expect(edited_user.first_name).to eql first_name
    ensure

    end
  end

  describe "Business Agent" do
    let(:user_email) { Faker::Internet.email }

    it 'should not assign unallowed privileges to business agent' do
      skip('ESM: cleanup')
      allow_any_instance_of(User).to receive(:business_agent?).and_return(true)
      role_params = { name: Faker::Name.name, privilege_list: %w[view_ci manage_ci delete_ci manage_configuration_settings edit_note_own view_admin] }
      role = create_role(role_params)
      post :create, params: {
        user: {
          first_name: "Test agent",
          last_name: "lastname",
          email: user_email,
          role_ids: [[{name: role.id, operator: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}].to_json]
        },
        agent: {
          group_list: ''
        }
      }
      expect(response).to be_successful
    end

    it 'should update occasional to false when we convert from business to it and no it licenses are available' do

    end
  end

  describe  "Analytics scenarios - " do
    before_all do
      @account.make_current
    end

    before(:each) do
      log_in(@agent)
    end

    it "should trigger analytics reports transfer and user deletion while convert to contact with to_user_id chosen" do
      user1 = add_test_agent(@account)
      user2 = add_test_agent(@account)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        job_count = 0
        put :convert_to_contact, params: { id: user1.agent.id, to_user_id: user2.id, report_count_failed: false }
        expect(@account.users.find_by(id: user1.id).helpdesk_agent).to be_falsey
        expect(@account.agents.find_by(user_id: user1.id)).to be_nil
        Sidekiq::Queues.jobs_by_queue['bulk_actions']&.each do |job|
          job_count += 1 if job['class'] == 'Itil::AnalyticReports::ReportsTransferAndUserDeletion'
        end
        expect(job_count).to eq(1)
      end
    end

    it "should only trigger analytics user deletion while convert to contact with to_user_id not chosen" do
      user1 = add_test_agent(@account)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        job_count = 0
        put :convert_to_contact, params: { id: user1.agent.id, report_count_failed: false }
        expect(@account.users.find_by(id: user1.id).helpdesk_agent).to be_falsey
        expect(@account.agents.find_by(user_id: user1.id)).to be_nil
        Sidekiq::Queues.jobs_by_queue['bulk_actions']&.each do |job|
          job_count += 1 if job['class'] == 'Itil::AnalyticReports::UserDeletion'
        end
        expect(job_count).to eq(1)
      end
    end

    it "should trigger analytics reports transfer and user deletion while deactivate_agent with to_user_id chosen" do
      user = add_test_agent(@account)
      user2 = add_test_agent(@account)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        job_count = 0
        delete :destroy, params: { id: user.agent.id, to_user_id: user2.id, report_count_failed: false }
        user = @account.all_users.find_by(id: user.id)
        expect(user.deleted).to be_truthy
        expect(user.password_salt).to be_nil
        expect(user.crypted_password).to be_nil
        expect(user.active).to be_falsey
        Sidekiq::Queues.jobs_by_queue['bulk_actions']&.each do |job|
          job_count += 1 if job['class'] == 'Itil::AnalyticReports::ReportsTransferAndUserDeletion'
        end
        expect(job_count).to eq(1)
      end
    end

    it "should only do analytics user deletion while deactivate_agent and to_user_id not chosen" do
      user = add_test_agent(@account)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        job_count = 0
        delete :destroy, params: { id: user.agent.id, is_reports_nil: false, report_count_failed: false }
        user = @account.all_users.find_by(id: user.id)
        expect(user.deleted).to be_truthy
        expect(user.password_salt).to be_nil
        expect(user.crypted_password).to be_nil
        expect(user.active).to be_falsey
        Sidekiq::Queues.jobs_by_queue['bulk_actions']&.each do |job|
          job_count += 1 if job['class'] == 'Itil::AnalyticReports::UserDeletion'
        end
        expect(job_count).to eq(1)
      end
    end

    it "should trigger analytics reports transfer and user deletion while forgetting_agent with to_user_id chosen" do
      user1 = add_test_agent(@account)
      user2 = add_test_agent(@account)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        job_count = 0
        post :forget, params: { id: user1.agent.id, to_user_id: user2.id, report_count_failed: false }
        Sidekiq::Queues.jobs_by_queue['bulk_actions']&.each do |job|
          job_count += 1 if job['class'] == 'Itil::AnalyticReports::ReportsTransferAndUserDeletion'
        end
        expect(job_count).to eq(1)
      end
    end

    it "should only trigger analytics user deletion while forgetting_agent with to_user_id not chosen" do
      user1 = add_test_agent(@account)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        job_count = 0
        post :forget, params: { id: user1.agent.id, report_count_failed: false }
        Sidekiq::Queues.jobs_by_queue['bulk_actions']&.each do |job|
          job_count += 1 if job['class'] == 'Itil::AnalyticReports::UserDeletion'
        end
        expect(job_count).to eq(1)
      end
    end

    it 'should create a new agent with workschedule id if workschedule is enabled and workload management is disabled' do
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:work_schedule_enabled?).and_return(true)
      @account.subscription.update(state: 'trial')
      @account.subscription.update(agent_limit: nil)
      @request.env['HTTP_REFERER'] = 'sessions/new'
      test_name = Faker::Lorem.characters(number: 10)
      post :create, params: { agent: { occasional: 'false',
                                  scoreboard_level_id: '1',
                                  signature_html: 'Cheers!',
                                  user_id: '',
                                  ticket_permission: '1'
                                  },
                      user: { helpdesk_agent: true,
                                  first_name: test_name,
                                  last_name: test_name,
                                  user_emails_attributes: { '0' => { email: Faker::Internet.email }},
                                  time_zone: 'Chennai',
                                  job_title: 'Support Agent',
                                  phone: Faker::PhoneNumber.phone_number,
                                  language: 'en',
                                  role_ids: []
                                }
                    }
      expect(response).to be_successful
      created_user = @account.users.find_by(name: test_name)
      expect(created_user.work_schedule_id).to eq(Account.current.default_work_schedule.id)
    end

    it 'should render new agent template with workschedule id' do
      allow_any_instance_of(Account).to receive(:work_schedule_enabled?).and_return(true)
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
      test_role = @account.roles.find_by(name: 'Account Admin')
      ws_info = {
        workspace_info: [
          { workspace_id: @global_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      get :new, params: { version: 'sidemodal' }
      expect(response).to be_successful
      response.should render_template 'agents/form_fields/_basic_fields'
    end
  end

  describe 'Agent Create with load' do

    it 'With Valid load Configs and privileges' do
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
      test_email = Faker::Internet.email
      post :create, params: { agent: { occasional: "false",
                                scoreboard_level_id: "1",
                                signature_html: "Cheers!",
                                user_id:  "",
                                },
                     user: {
                                helpdesk_agent:  true,
                                first_name:  Faker::Lorem.characters(number: 10),
                                last_name:  Faker::Lorem.characters(number: 10),
                                email: test_email,
                                time_zone:  "Chennai",
                                job_title: "Support Agent",
                                phone: Faker::PhoneNumber.phone_number,
                                language:  "en",
                                role_ids:  [],
                                workload_configs_attributes: {0 => {"load_limit" => 10, "module_name" => "ticket"}}
                              }
                  }
      created_user = @account.user_emails.user_for_email(test_email)
      expect(created_user).to be_an_instance_of(User)
      expect(created_user.get_workload_limit('ticket')).to eq(10)
    end

    it 'With Valid load Configs and no privileges' do
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_account).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_workload_configs_privilege?, nil, hash_including(:options)).and_return(false)
      test_email = Faker::Internet.email
      post :create, params: { agent: { occasional: "false",
                                scoreboard_level_id: "1",
                                signature_html: "Cheers!",
                                user_id:  ""
                                },
                     user: {
                                helpdesk_agent:  true,
                                first_name:  Faker::Lorem.characters(number: 10),
                                last_name:  Faker::Lorem.characters(number: 10),
                                email: test_email,
                                time_zone:  "Chennai",
                                job_title: "Support Agent",
                                phone: Faker::PhoneNumber.phone_number,
                                language:  "en",
                                role_ids:  [],
                                workload_configs_attributes: {0 => {"load_limit" => 10, "module_name" => "ticket"}}
                              }
                  }
      created_user = @account.user_emails.user_for_email(test_email)
      expect(created_user).to be(nil)
    end

    it 'Should load default workload configs if no workload configs are provided' do
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
      test_email = Faker::Internet.email
      post :create, params: { agent: { occasional: 'false',
                                scoreboard_level_id: '1',
                                signature_html: 'Cheers!',
                                user_id:  ''
                                },
                     user: {
                                helpdesk_agent:  true,
                                first_name:  Faker::Lorem.characters(number: 10),
                                last_name:  Faker::Lorem.characters(number: 10),
                                email: test_email,
                                time_zone:  'Chennai',
                                job_title: 'Support Agent',
                                phone: Faker::PhoneNumber.phone_number,
                                language:  'en',
                                role_ids:  []
                              }
                  }
      created_user = @account.user_emails.user_for_email(test_email)
      expect(created_user).to be_an_instance_of(User)
      expect(created_user.get_workload_limit('ticket')).to eq(5)
    end

    it 'Should not load default workload configs if route_iq_enabled is false' do
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(false)
      test_email = Faker::Internet.email
      post :create, params: { agent: { occasional: 'false',
                                scoreboard_level_id: '1',
                                signature_html: 'Cheers!',
                                user_id:  ''
                                },
                     user: {
                                helpdesk_agent:  true,
                                first_name:  Faker::Lorem.characters(number: 10),
                                last_name:  Faker::Lorem.characters(number: 10),
                                email: test_email,
                                time_zone:  'Chennai',
                                job_title: 'Support Agent',
                                phone: Faker::PhoneNumber.phone_number,
                                language:  'en',
                                role_ids:  []
                              }
                  }
      created_user = @account.user_emails.user_for_email(test_email)
      expect(created_user).to be_an_instance_of(User)
      expect(created_user.workload_configs).to eq([])
      expect(created_user.get_workload_limit('ticket')).to eq(5) # will return default load value
    end

    it 'Should update workload configs if workload configs are provided' do
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
      user = add_test_agent(@account)
      user.workload_configs.create(module_name: 'ticket', load_limit: 10)
      put :update, params: { id: user.agent.id, agent: { occasional: user.agent.occasional }, user: { workload_configs_attributes: {0 => {'load_limit' => 15, 'module_name' => 'ticket'}} } }
      user.reload
      expect(user.workload_configs.find_by(module_name: 'ticket').load_limit).to eq(15)
    end

    it 'should fail create if agent param is not a valid parameter object' do
      post :create, params: { agent: "malformed_string", user: { first_name: "Test" } }
      expect(response.body).to include("Invalid agent payload")
    end

    it 'should fail update if agent param is not a valid parameter object' do
      user = add_test_agent(@account)
      put :update, params: { id: user.agent.id, agent: "malformed_string" }
      expect(response.body).to include("Invalid agent payload")
    end

    it 'should fail create when both user and agent params are missing' do
      post :create, params: {}
      expect(response).to have_http_status(:bad_request)
      expect(response.body).to include("Invalid agent payload")
    end

    it 'should fail update when both user and agent params are missing' do
      user = add_test_agent(@account)
      put :update, params: { id: user.agent.id }
      expect(response).to have_http_status(:bad_request)
      expect(response.body).to include("Invalid agent payload")
    end
  end
end
