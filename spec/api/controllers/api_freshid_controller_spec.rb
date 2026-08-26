# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ApiFreshidController, type: :controller, v2_controller: true do
  def generate_create_user_params
    @primary_email = Faker::Internet.email
    @freshid_user_id = (0..10).to_a.map { rand(100) }.join
    { :schemas => (['urn:scim:schemas:core:1.0', 'urn:scim:schemas:freshid:identifier:1.0']), :email => (@primary_email), :id => (@freshid_user_id), :name => ({ firstName: Faker::Lorem.characters(number: 10), middleName: Faker::Lorem.characters(number: 10), lastName: Faker::Lorem.characters(number: 10), honorificPrefix: 'Mr.' }), :emails => ([{ value: (@primary_email), type: 'work', primary: true }, { value: Faker::Internet.email, type: 'home' }]), :addresses => ([{ streetAddress: 'No 6, Vivekanandhar street', locality: 'Dubai', region: 'DU', postalCode: '60613', country: 'UAE', primary: true }]), :phoneNumbers => ([{ value: '555-555-5555', type: 'work' }, { value: '555-555-4444', type: 'mobile' }]), :photos => ([{ value: 'https://photos.example.com/profilephoto.jpg', type: 'photo', primary: true }]), :displayName => Faker::Lorem.characters(number: 20), :jobTitle => Faker::Lorem.characters(number: 10), :userType => 'agent', :locale => 'en-US', :status => 'ACTIVATED', :timezone => 'string', :roles => ([{ id: '1', name: 'admin' }]), :misc => ({}), :bundleId => '12345678', :requestId => Faker::Lorem.characters(number: 20), 'urn:scim:schemas:freshid:identifier:1.0' => ({ organisationID: Account.current.organisation&.org_uid, accountDomain: Account.current.full_domain, organisationDomain: Account.current.organisation&.domain }) }
  end
  def client_credential_token
    credentials = Freshid::V2::Auth.refresh_client_access_token(Account.current.organisation_domain).try(:credentials)
    credentials.access_token
  end
  before do
    setup
    stub_request(:any, %r{//staging-sidekiq-payload-us\.s3\.amazonaws\.com/}).to_return(status: 200, body: '', headers: { 'ETag' => '"stub"' })
    stub_request(:any, /freshidtest.local.dev/).to_rack(FakeFreshid)
  end

  before_all do
    RSpec::Mocks.with_temporary_scope do
      account_name = "freshid#{rand(1000)}v2#{rand(1000)}"
      freshid_v2_account = create_test_account('freshid', account_name, freshid_v2_account: true)
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      Account.reset_current
      freshid_v2_account.make_current
      @account = Account.current
      @skip_freshid_test_cases = true if @account.organisation.nil?
    rescue
      @skip_freshid_test_cases = true
    end
  end

  it 'passing the same email is different casing should not return as alias present' do
    new_email = 'User@Mail.com'
    allow(Freshid::V2::Models::User).to receive(:find_by_alias)
    allow(Freshid::V2::Models::User).to receive(:find_by_alias).with(new_email.downcase).and_return(Freshid::V2::Models::User.new({ email: new_email.downcase }))
    expect(controller.send(:email_already_taken_as_alias?, 'User@Mail.com', true, 'old_email@kjahsdfkj.com')).to(eq(false))
  end

  it 'force migration accepted details banner updated' do
    allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@agent))
    allow_any_instance_of(ApiApplicationController).to(receive(:current_user).and_return(@agent))
    allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks, nil, options: ({ workspace_id: nil, account_level_access: false })).and_return(true)
    Account.current.set_force_migration_to_freshid_v2(true)
    params = controller_params
    params[:params]['support_help_needed'] = true
    post(:save_agent_detail, params: params[:params], format: :json)
    redis_key = Account.current.force_migration_to_freshid_v2_exists?
    agent_data = Account.current.get_force_migration_accepted_agent_data
    expect(agent_data.present?).to(eq(true))
    expect(false).to(eq(redis_key))
    expect(200).to(eq(response.status))
    Account.current.remove_force_migration_accepted_agent_data
  end

  it 'user_info when new email is blank and for requesters', account_mode: :msp do
    allow(WorkspaceStrategies::Helpers::User).to receive(:client_params_inclusion).and_return({})
    allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@agent))
    allow_any_instance_of(ApiApplicationController).to(receive(:current_user).and_return(@agent))
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    allow(Freshid::User).to receive(:find_by_email).and_return(nil)
    get(:user_info, params: controller_params(old_email: 'some@test.com', new_email: '')[:params])
    expect(200).to(eq(response.status))
  end

  it 'user_info when new email is present and for requesters', account_mode: :msp do
    allow(WorkspaceStrategies::Helpers::User).to receive(:client_params_inclusion).and_return({})
    allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@agent))
    allow_any_instance_of(ApiApplicationController).to(receive(:current_user).and_return(@agent))
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    allow(Freshid::User).to receive(:find_by_email).and_return(nil)
    get(:user_info, params: controller_params(old_email: 'some@test.com', new_email: 'test@check.com')[:params])
    expect(200).to(eq(response.status))
  end

  it 'user_info when new email is present and for agents', account_mode: :msp do
    allow(WorkspaceStrategies::Helpers::User).to receive(:client_params_inclusion).and_return({})
    allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@agent))
    allow_any_instance_of(ApiApplicationController).to(receive(:current_user).and_return(@agent))
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    allow(Freshid::User).to receive(:find_by_email).and_return(nil)
    get(:user_info, params: controller_params(old_email: 'some@test.com', new_email: 'test@check.com', for_agent: true)[:params])
    expect(200).to(eq(response.status))
  end

  it 'user_info when new email is blank and for agents', account_mode: :msp do
    allow(WorkspaceStrategies::Helpers::User).to receive(:client_params_inclusion).and_return({})
    allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@agent))
    allow_any_instance_of(ApiApplicationController).to(receive(:current_user).and_return(@agent))
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    allow(Freshid::User).to receive(:find_by_email).and_return(nil)
    get(:user_info, params: controller_params(old_email: 'some@test.com', new_email: '', for_agent: true)[:params])
    expect(200).to(eq(response.status))
  end

  describe '#user_info existing_user and user_alias_taken' do
    before do
      allow(WorkspaceStrategies::Helpers::User).to receive(:client_params_inclusion).and_return({})
      allow_any_instance_of(ApiApplicationController).to receive(:api_current_user).and_return(@agent)
      allow_any_instance_of(ApiApplicationController).to receive(:current_user).and_return(@agent)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      @old_email = 'old_email@test.com'
      @new_email = 'new_email@test.com'
    end

    it 'existing_user true when another user in the account has the new email as primary' do
      existing_user = Account.current.users.find_by(helpdesk_agent: false)
      get(:user_info, params: controller_params(old_email: @old_email, new_email: existing_user.email, user_id: 1)[:params])
      expect(JSON.parse(response.body)['existing_user']).to eq(true)
    end

    it 'existing_user false when new_email is the same user own primary (user_id matches user_emails row)' do
      current_user_id = 888
      own_email = 'own_primary_for_existing_user_spec@example.com'
      primary_row = double('UserEmail', email: own_email, user_id: current_user_id, primary_role: true)
      allow_any_instance_of(Account).to receive_message_chain(:user_emails, :find_by).and_return(primary_row)
      get(:user_info, params: controller_params(old_email: @old_email, new_email: own_email, user_id: current_user_id)[:params])
      expect(JSON.parse(response.body)['existing_user']).to eq(false)
    end

    it 'existing_user false when no user has the new email' do
      get(:user_info, params: controller_params(old_email: @old_email, new_email: @new_email, user_id: 1)[:params])
      expect(JSON.parse(response.body)['existing_user']).to eq(false)
    end

    it 'existing_user false when swapping primary and secondary emails' do
      alias_user = double('UserEmail', email: @new_email, user_id: 999, primary_role: false)
      allow_any_instance_of(Account).to receive_message_chain(:user_emails, :find_by).and_return(alias_user)
      get(:user_info, params: controller_params(old_email: @old_email, new_email: @new_email, user_id: 999)[:params])
      expect(JSON.parse(response.body)['existing_user']).to eq(false)
    end

    context 'when login_with_alias? is enabled for the account' do
      before do
        allow_any_instance_of(Account).to receive(:login_with_alias?).and_return(true)
      end

      it 'user_alias_taken true when the email is taken as alias by another user' do
        alias_user = double('FreshidUser', email: 'primary@example.com')
        allow(Freshid::V2::Models::User).to receive(:find_by_alias).with(@new_email.downcase).and_return(alias_user)
        get(:user_info, params: controller_params(old_email: @old_email, new_email: @new_email, user_id: 1)[:params])
        expect(JSON.parse(response.body)['user_alias_taken']).to eq(true)
      end

      it 'user_alias_taken false when alias is not taken' do
        allow(Freshid::V2::Models::User).to receive(:find_by_alias).with(@new_email.downcase).and_return(nil)
        get(:user_info, params: controller_params(old_email: @old_email, new_email: @new_email, user_id: 1)[:params])
        expect(JSON.parse(response.body)['user_alias_taken']).to eq(false)
      end

      it 'user_alias_taken true when blank old_email and new email is taken as alias (non-edit path)' do
        alias_user = double('FreshidUser', email: 'primary@example.com')
        allow(Freshid::V2::Models::User).to receive(:find_by_alias).with(@new_email.downcase).and_return(alias_user)
        get(:user_info, params: controller_params(old_email: '', new_email: @new_email, user_id: 1)[:params])
        expect(JSON.parse(response.body)['user_alias_taken']).to eq(true)
      end

      it 'user_alias_taken false when blank old_email and alias is not taken (non-edit path)' do
        allow(Freshid::V2::Models::User).to receive(:find_by_alias).with(@new_email.downcase).and_return(nil)
        get(:user_info, params: controller_params(old_email: '', new_email: @new_email, user_id: 1)[:params])
        expect(JSON.parse(response.body)['user_alias_taken']).to eq(false)
      end
    end

    it 'omits user_alias_taken when login_with_alias? is false (skips alias lookup)' do
      allow_any_instance_of(Account).to receive(:login_with_alias?).and_return(false)
      expect_any_instance_of(ApiFreshidController).not_to receive(:email_already_taken_as_alias?)
      get(:user_info, params: controller_params(old_email: @old_email, new_email: @new_email, user_id: 1)[:params])
      expect(response.status).to eq(200)
      expect(JSON.parse(response.body)).not_to have_key('user_alias_taken')
    end
  end

  it 'validate_msp_portal_url_and_set_workspace_id returns nil if portal_url is nil' do
    params = controller_params
    params[:api_freshid] = {}
    params[:api_freshid][:portalUrl] = nil
    controller = ApiFreshidController.new
    controller.set_response!(ActionDispatch::Response.new)
    allow(controller).to receive(:params).and_return(ActionController::Parameters.new(api_freshid: params[:api_freshid]))
    allow(controller).to receive(:current_account).and_return(Account.current)
    expect(controller.send(:validate_msp_portal_url_and_set_workspace_id)).to eq(nil)
  end

  it 'validate_msp_portal_url_and_set_workspace_id returns 412 if portal not found' do
    params = controller_params
    params[:api_freshid] = {}
    params[:api_freshid][:portalUrl] = 'https://nonexistent-portal.com'
    controller = ApiFreshidController.new
    controller.set_response!(ActionDispatch::Response.new)
    allow(controller).to receive(:params).and_return(ActionController::Parameters.new(api_freshid: params[:api_freshid]))
    allow(controller).to receive(:current_account).and_return(Account.current)
    expect(controller.send(:validate_msp_portal_url_and_set_workspace_id)).to eq(nil)
  end

  it 'validate_msp_portal_url_and_set_workspace_id returns nil if workspace by domain not found' do
    allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(true)
    allow(Rails.env).to receive(:staging?).and_return(true)
    stub_user = Account.current.users.first || Account.current.system_user_from_cache
    stub_user = double('User', id: 1) if stub_user.blank?
    allow(User).to receive(:current).and_return(stub_user)
    portal = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: Account.current.id, portal_url: "#{Faker::Internet.domain_name}.com"})
    portal.save
    params = controller_params
    params[:api_freshid] = {}
    params[:api_freshid][:portalUrl] = "https://#{portal.portal_url}"
    controller = ApiFreshidController.new
    controller.set_response!(ActionDispatch::Response.new)
    allow(controller).to receive(:params).and_return(ActionController::Parameters.new(api_freshid: params[:api_freshid]))
    allow(controller).to receive(:current_account).and_return(Account.current)

    allow_any_instance_of(ApiFreshidController).to receive(:find_workspace_by_domain).and_return(nil)

    expect(controller.send(:validate_msp_portal_url_and_set_workspace_id)).to eq(nil)
  end

  it 'validate_msp_portal_url_and_set_workspace_id sets workspace_id when portal and workspace found' do
    allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(true)
    allow(Rails.env).to receive(:staging?).and_return(true)
    stub_user = Account.current.users.first || Account.current.system_user_from_cache
    stub_user = double('User', id: 1) if stub_user.blank?
    allow(User).to receive(:current).and_return(stub_user)
    portal = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: Account.current.id, portal_url: "#{Faker::Internet.domain_name}.com"})
    portal.save
    params = controller_params
    params[:api_freshid] = {}
    params[:api_freshid][:portalUrl] = "https://#{portal.portal_url}"
    controller = ApiFreshidController.new
    controller.set_response!(ActionDispatch::Response.new)
    allow(controller).to receive(:params).and_return(ActionController::Parameters.new(api_freshid: params[:api_freshid]))
    allow(controller).to receive(:current_account).and_return(Account.current)
    allow_any_instance_of(ApiFreshidController).to receive(:find_workspace_by_domain).and_return(Account.current.workspaces.first.id.to_s)
    expect(controller.send(:validate_msp_portal_url_and_set_workspace_id)).to eq(Account.current.workspaces.first.id.to_s)
  end

  it 'extracts portal url correctly when schema is present' do
    Account.current.update(mode: 'msp')
    allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(true)
    allow(Rails.env).to receive(:staging?).and_return(true)
    stub_user = Account.current.users.first || Account.current.system_user_from_cache
    stub_user = double('User', id: 1) if stub_user.blank?
    allow(User).to receive(:current).and_return(stub_user)
    portal = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: Account.current.id, portal_url: "#{Faker::Internet.domain_name}.com"})
    portal.save
    params = controller_params
    params[:api_freshid] = {}
    params[:api_freshid][:portalUrl] = "https://#{portal.portal_url}"

    controller = ApiFreshidController.new
    allow(controller).to receive(:params).and_return(ActionController::Parameters.new(api_freshid: params[:api_freshid]))
    allow(controller).to receive(:current_account).and_return(Account.current)

    expect(controller.send(:get_portal)).to eq(portal)
  end

  it 'extracts portal url correctly with value format' do
    allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(true)
    allow(Rails.env).to receive(:staging?).and_return(true)
    stub_user = Account.current.users.first || Account.current.system_user_from_cache
    stub_user = double('User', id: 1) if stub_user.blank?
    allow(User).to receive(:current).and_return(stub_user)
    portal = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: Account.current.id, portal_url: "#{Faker::Internet.domain_name}.com"})
    portal.save
    Account.current.update(mode: 'msp')
    params = controller_params
    params[:api_freshid] = {}
    params[:api_freshid][:portalUrl] = "value: \"#{portal.portal_url}\""

    controller = ApiFreshidController.new
    allow(controller).to receive(:params).and_return(ActionController::Parameters.new(api_freshid: params[:api_freshid]))
    allow(controller).to receive(:current_account).and_return(Account.current)

    expect(controller.send(:get_portal)).to eq(portal)
  end

  it 'returns main portal if portal_url given of full domain' do
    Account.current.update(mode: 'msp')
    params = controller_params
    params[:api_freshid] = {}
    params[:api_freshid][:portalUrl] = Account.current.full_domain

    controller = ApiFreshidController.new
    allow(controller).to receive(:params).and_return(ActionController::Parameters.new(api_freshid: params[:api_freshid]))
    allow(controller).to receive(:current_account).and_return(Account.current)

    expect(controller.send(:get_portal)).to eq( Account.current.main_portal)
  end

  it 'returns 412 if portal not found' do
    allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(true)
    allow(Rails.env).to receive(:staging?).and_return(true)
    Account.current.update(mode: 'msp')
    params = controller_params
    params[:api_freshid] = {}

    controller = ApiFreshidController.new
    allow(controller).to receive(:params).and_return(ActionController::Parameters.new(api_freshid: params[:api_freshid]))
    allow(controller).to receive(:current_account).and_return(Account.current)

    expect(controller.send(:get_portal)).to eq(nil)
  end

  describe '#build_workspace_users_attributes' do
    let(:controller) { ApiFreshidController.new }
    let(:workspace_id) { '12345' }

    before do
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new)
      controller.instance_variable_set(:@belongs_to_workspace_id, workspace_id)
      controller.instance_variable_set(:@user_params, {})
    end

    it 'sets workspace_users_attributes with the correct workspace_id' do
      controller.send(:build_workspace_users_attributes)
      expect(controller.instance_variable_get(:@user_params)[:workspace_users_attributes]).to eq({ workspace_id: workspace_id })
    end

    it 'does not modify other attributes in @user_params' do
      controller.instance_variable_set(:@user_params, { email: 'test@example.com' })
      controller.send(:build_workspace_users_attributes)
      expect(controller.instance_variable_get(:@user_params)).to include(email: 'test@example.com')
      expect(controller.instance_variable_get(:@user_params)[:workspace_users_attributes]).to eq({ workspace_id: workspace_id })
    end

    it 'set workspace id in response' do
      user_create_sobj = double('UserCreateService', create_user: true)
      user = double('User', id: 1, created_at: Time.zone.now, updated_at: Time.zone.now)
      controller.instance_variable_set(:@user_params, { email: 'test@example.com' })
      params = controller_params
      params[:api_freshid] = { email: 'test@example.com' }
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new(api_freshid: params[:api_freshid]))
      params[:api_freshid] = { email: 'test@example.com' }
      allow(UserCreateService).to receive(:new).and_return(user_create_sobj)
      allow(user_create_sobj).to receive(:call).and_return(user)
      allow(user).to receive(:member_workspaces).and_return([double('Workspace', id: workspace_id)])
      allow(controller).to receive(:render).and_return(true)
      controller.send(:create_user)
      expect(controller.instance_variable_get(:@response_data)[:workspace].deep_symbolize_keys).to eq({ id: workspace_id })
    end

    it 'does not set workspace id in response' do
      user_create_sobj = double('UserCreateService', create_user: true)
      user = double('User', id: 1, created_at: Time.zone.now, updated_at: Time.zone.now)
      controller.instance_variable_set(:@user_params, { email: 'test@example.com' })
      params = controller_params
      params[:api_freshid] = { email: 'test@example.com' }
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new(api_freshid: params[:api_freshid]))
      params[:api_freshid] = { email: 'test@example.com' }
      allow(UserCreateService).to receive(:new).and_return(user_create_sobj)
      allow(user_create_sobj).to receive(:call).and_return(user)
      allow(user).to receive(:member_workspaces).and_return(nil)
      allow(controller).to receive(:render).and_return(true)
      controller.send(:create_user)
      expect(controller.instance_variable_get(:@response_data)[:workspace]).to eq(nil)
    end
  end

  describe '#get_user_info profile image' do
    let(:controller) { ApiFreshidController.new }
    let(:test_user) { FactoryBot.create(:user) }
    let(:freshid_user) { double('FreshidUser', id: 'freshid-uuid-123', email: 'test@example.com', as_json: { id: 'freshid-uuid-123', email: 'test@example.com' }) }
    let(:organisation_domain) { 'test.freshservice.com' }
    let(:old_email) { 'old@example.com' }
    let(:new_email) { 'test@example.com' }

    before do
      allow(controller).to receive(:current_account).and_return(Account.current)
      allow(Account.current).to receive(:organisation_domain).and_return(organisation_domain)
      allow(User).to receive(:freshid_user_class).and_return(double('FreshidUserClass'))
      allow(User.freshid_user_class).to receive(:find_by_email).with(new_email).and_return(freshid_user)
      allow(controller).to receive(:user_info_hash).and_return({ user: { email: new_email } })
      allow(User).to receive(:current).and_return(test_user)
      allow(controller).to receive(:current_user).and_return(test_user)
    end

    context 'when freshid_org_v2_enabled is false' do
      before do
        allow(Account.current).to receive(:freshid_org_v2_enabled?).and_return(false)
      end

      it 'does not set profile_image' do
        result = controller.send(:get_user_info, old_email, new_email)
        expect(result[:profile_image]).to be_nil
      end
    end

    context 'when freshid_org_v2_enabled is true' do
      before do
        allow(Account.current).to receive(:freshid_org_v2_enabled?).and_return(true)
      end

      context 'when modern UI switcher is disabled' do
        before do
          allow(Account).to receive(:current).and_return(Account.current)
          allow(Account.current).to receive(:emb_modern_ui_switcher?).and_return(false)
        end

        it 'returns profile_image without avatar_theme parameter' do
          result = controller.send(:get_user_info, old_email, new_email)
          expected_url = "https://#{organisation_domain}/api/v2/users/#{freshid_user.id}/image?variant=LARGE"
          expect(result[:profile_image]).to eq(expected_url)
        end
      end

      context 'when classic UI is enabled' do
        before do
          allow(Account).to receive(:current).and_return(Account.current)
          allow(Account.current).to receive(:emb_modern_ui_switcher?).and_return(true)
          allow(controller).to receive(:classic_ui_enabled?).and_return(true)
        end

        it 'returns profile_image without avatar_theme parameter' do
          result = controller.send(:get_user_info, old_email, new_email)
          expected_url = "https://#{organisation_domain}/api/v2/users/#{freshid_user.id}/image?variant=LARGE"
          expect(result[:profile_image]).to eq(expected_url)
        end
      end

      context 'when modern UI is enabled' do
        before do
          allow(Account).to receive(:current).and_return(Account.current)
          allow(Account.current).to receive(:emb_modern_ui_switcher?).and_return(true)
          allow(controller).to receive(:classic_ui_enabled?).and_return(false)
        end

        context 'when theme_preference is system' do
          before do
            allow(test_user).to receive(:theme_preference).and_return('system')
          end

          it 'returns profile_image with avatar_theme=LIGHT' do
            result = controller.send(:get_user_info, old_email, new_email)
            expected_url = "https://#{organisation_domain}/api/v2/users/#{freshid_user.id}/image?variant=LARGE&avatar_theme=LIGHT"
            expect(result[:profile_image]).to eq(expected_url)
          end
        end

        context 'when theme_preference is light' do
          before do
            allow(test_user).to receive(:theme_preference).and_return('light')
          end

          it 'returns profile_image with avatar_theme=LIGHT' do
            result = controller.send(:get_user_info, old_email, new_email)
            expected_url = "https://#{organisation_domain}/api/v2/users/#{freshid_user.id}/image?variant=LARGE&avatar_theme=LIGHT"
            expect(result[:profile_image]).to eq(expected_url)
          end
        end

        context 'when theme_preference is dark' do
          before do
            allow(test_user).to receive(:theme_preference).and_return('dark')
          end

          it 'returns profile_image with avatar_theme=DARK' do
            result = controller.send(:get_user_info, old_email, new_email)
            expected_url = "https://#{organisation_domain}/api/v2/users/#{freshid_user.id}/image?variant=LARGE&avatar_theme=DARK"
            expect(result[:profile_image]).to eq(expected_url)
          end
        end
      end
    end
  end
end
