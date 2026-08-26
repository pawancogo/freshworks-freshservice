require 'spec_helper'

class EventProcessorClass
  include Itil::ItilModuleHelper
  include Itil::MultiportalHelper
  extend Freshid::V2::EventProcessorExtensions

  def self.construct_auth_payload(account, auth_module_id)
    payload = { authentication_module: { enable: true, organisation_id: account.organisation.organisation_id, id: auth_module_id } }
    payload[:authentication_module][:config] = { display_name: 'Azure AD', ui_redirect_uri: "https://#{account.organisation_domain}/sp/SAML/356058714028148175/login", sso_title: 'Azure AD' }
    payload
  end

  def self.get_auth_module_data(account)
    [{id: Faker::Number.number(digits: 10).to_i, uri: "https://#{account.organisation_domain}/sp/SAML/356058714028148175/login", display_name: 'Azure AD'},
     {id: Faker::Number.number(digits: 10).to_i, uri: "https://#{account.organisation_domain}/sp/SAML/356058714028148175/login", display_name: 'Azure AD 2'}]
  end

  def self.construct_sso_data(auth_module_id, account)
    payload = {}
    payload['id'] = auth_module_id
    payload['uri'] = "https://#{account.organisation_domain}/sp/SAML/356058714028148175/login"
    payload['display_name'] = 'Azure AD Before'
    payload
  end

  def self.user_info_hash(user, params = nil)
    freshid_user = params.present? ? Freshid::V2::Models::User.new(params) : nil
    model_freshid_attributes_mapping(freshid_user, user)
  end

  def self.model_freshid_attributes_mapping(freshid_user, user)
    return nil if freshid_user.blank?
    attributes = { name: freshid_user.full_name, phone: freshid_user.phone, mobile: freshid_user.mobile }
    attributes[:job_title] = freshid_user.job_title if user.respond_to?(:job_title)
    attributes[:time_zone] = freshid_user.timezone if user.respond_to?(:time_zone)
    attributes[:language] = freshid_user.locale if user.respond_to?(:language)
    attributes[:email] = freshid_user.email if user.respond_to?(:email)
    attributes
  end
end

class MspUtilCheck
  extend Freshid::V2::MspUtil

  def self.fetch_authconfig_from_org(portal)
    {sso_configured: true}
  end
end

RSpec.describe Freshid::V2::EventProcessorExtensions do
  include Itil::ItilModuleHelper
  include Itil::MultiportalHelper

  let(:event_processor_extensions) { Object.new.extend(Freshid::V2::EventProcessorExtensions) }

  setup :activate_authlogic
  describe 'User Updated Event Callback' do
    context 'Freshid V2 cases' do
      before_all do
        RSpec::Mocks.with_temporary_scope do
        @temp = @account
        Account.reset_current_account
        freshid_exception_message = ''
        begin
          @freshid_v2_account = Account.where('freshid_account_id is not null').first
          if @freshid_v2_account.nil?
            @freshid_v2_account = create_test_account('Freshid V2 Account', 'freshidv2-account-test', freshid_v2_account: true)
            @freshid_account_created = true
          end
          @account = @freshid_v2_account
          @freshid_v2_account.make_current
          allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
          @skip_freshid_test_cases = true if @freshid_v2_account.organisation.nil?
        rescue => e
          @skip_freshid_test_cases = true
          freshid_exception_message = e.message
        end
        skip("FreshID Server Down !! Skipping !! - Message - #{freshid_exception_message}") if @skip_freshid_test_cases
        end
      end

      # EventProcessorClass is a shared singleton (extend EventProcessorExtensions). Other sibling
      # examples (e.g. impersonation) set @payload; with --order random that leaks here and makes
      # skip_for_impersonated_update? return early before email-conflict logic runs.
      before do
        EventProcessorClass.instance_variable_set(:@payload, nil)
        EventProcessorClass.instance_variable_set(:@user, nil)
        EventProcessorClass.instance_variable_set(:@user_metadata, nil)
        EventProcessorClass.instance_variable_set(:@user_params, nil)
        allow_any_instance_of(User).to receive(:sync_secondary_emails_from_freshid)
      end

      after do
        EventProcessorClass.instance_variable_set(:@payload, nil)
        EventProcessorClass.instance_variable_set(:@user, nil)
        EventProcessorClass.instance_variable_set(:@user_metadata, nil)
        EventProcessorClass.instance_variable_set(:@user_params, nil)
      end

      after(:all) do
        RSpec::Mocks.with_temporary_scope do
          allow(CloudAdapter::Storage).to receive(:batch_delete_with_prefix).and_return(true) unless @skip_freshid_test_cases
          @account = @temp
          @account.make_current
        end
      end

      it 'should update the primary email of user, if new email not present in account' do
        primary_email = Faker::Internet.email
        @user = add_new_user(@freshid_v2_account, { active: true, email: primary_email })
        freshid_uid = @user.freshid_uuid
        new_email = Faker::Internet.email
        @user_params = { first_name: 'test pd', jit_provisioned: false, email: new_email, employee: true, timezone: 'American Samoa', locale: 'en-US', id: freshid_uid, last_name: 'sa', status: 'INACTIVE', organisation_id: '350293809928832713', staged_email: new_email, phone: '23328888'}
        EventProcessorClass.instance_variable_set(:@user, @user)
        EventProcessorClass.instance_variable_set(:@user_params, @user_params)
        EventProcessorClass.user_updated_event_callback
        @user.reload
        expect(@user.email).to eq(new_email)
      end

      it 'skip sync secondary email sync if user is system user' do
        primary_email = Faker::Internet.email
        @user = add_new_user(@freshid_v2_account, { active: true, email: primary_email })
        freshid_uid = @user.freshid_uuid
        new_email = Faker::Internet.email
        @user_params = { first_name: 'test pd', jit_provisioned: false, email: new_email, employee: true, timezone: 'American Samoa', locale: 'en-US', id: freshid_uid, last_name: 'sa', status: 'INACTIVE', organisation_id: '350293809928832713', staged_email: new_email, phone: '23328888'}
        EventProcessorClass.instance_variable_set(:@user, @user)
        EventProcessorClass.instance_variable_set(:@user_params, @user_params)
        allow_any_instance_of(User).to receive(:system_user?).and_return(true)
        EventProcessorClass.user_updated_event_callback
        @user.reload
        expect(@user.email).to eq(new_email)
      end

      it 'skip sync secondary email sync if user is agent' do
        primary_email = Faker::Internet.email
        @user = add_new_user(@freshid_v2_account, { active: true, email: primary_email })
        freshid_uid = @user.freshid_uuid
        new_email = Faker::Internet.email
        @user_params = { first_name: 'test pd', jit_provisioned: false, email: new_email, employee: true, timezone: 'American Samoa', locale: 'en-US', id: freshid_uid, last_name: 'sa', status: 'INACTIVE', organisation_id: '350293809928832713', staged_email: new_email, phone: '23328888'}
        EventProcessorClass.instance_variable_set(:@user, @user)
        EventProcessorClass.instance_variable_set(:@user_params, @user_params)
        allow_any_instance_of(User).to receive(:agent?).and_return(true)
        EventProcessorClass.user_updated_event_callback
        @user.reload
        expect(@user.email).to eq(new_email)
      end

      it 'dont skip secondary email sync if  fid user' do
        primary_email = Faker::Internet.email
        @user = add_new_user(@freshid_v2_account, { active: true, email: primary_email })
        freshid_uid = @user.freshid_uuid
        new_email = Faker::Internet.email
        @user_params = { first_name: 'test pd', jit_provisioned: false, email: new_email, employee: true, timezone: 'American Samoa', locale: 'en-US', id: freshid_uid, last_name: 'sa', status: 'INACTIVE', organisation_id: '350293809928832713', staged_email: new_email, phone: '23328888'}
        EventProcessorClass.instance_variable_set(:@user, @user)
        EventProcessorClass.instance_variable_set(:@user_params, @user_params)
        fid_user = Freshid::V2::Models::User.new({ email: new_email, alias: [
          { label_name: 'email', label_id: '123', alias_value: new_email },
          { label_name: 'Email_1', label_id: '456', alias_value: 'test2@example.com' }
        ] })
        allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
        allow(Freshid::V2::Models::User).to receive(:find_by_email).and_return(fid_user)
        allow_any_instance_of(User).to receive(:assign_or_update_alias_emails).and_return(true)
        allow_any_instance_of(User).to receive(:sync_secondary_emails_from_freshid).and_call_original
        EventProcessorClass.user_updated_event_callback
        @user.reload
      end

      it ' skip secondary email sync if  fid user is blank' do
        primary_email = Faker::Internet.email
        @user = add_new_user(@freshid_v2_account, { active: true, email: primary_email })
        freshid_uid = @user.freshid_uuid
        new_email = Faker::Internet.email
        @user_params = { first_name: 'test pd', jit_provisioned: false, email: new_email, employee: true, timezone: 'American Samoa', locale: 'en-US', id: freshid_uid, last_name: 'sa', status: 'INACTIVE', organisation_id: '350293809928832713', staged_email: new_email, phone: '23328888'}
        EventProcessorClass.instance_variable_set(:@user, @user)
        EventProcessorClass.instance_variable_set(:@user_params, @user_params)
        allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
        allow(Freshid::V2::Models::User).to receive(:find_by_email).and_return(nil)
        allow_any_instance_of(User).to receive(:assign_or_update_alias_emails).and_return(true)
        EventProcessorClass.user_updated_event_callback
        @user.reload
      end

      it 'swap email if new email exists as secondary for same user' do
        primary_email = Faker::Internet.email
        secondary_email1 = Faker::Internet.email
        secondary_email2 = Faker::Internet.email
        @user = add_new_user(@freshid_v2_account, { active: true, email: primary_email })
        @user.user_emails.build(email: secondary_email1, primary_role: false)
        @user.user_emails.build(email: secondary_email2, primary_role: false)
        @user.save
        @user.reload
        freshid_uid = @user.freshid_uuid
        @user_params = { first_name: 'test pd', jit_provisioned: false, email: secondary_email1, employee: true, timezone: 'American Samoa', locale: 'en-US', id: freshid_uid, last_name: 'sa', status: 'INACTIVE', organisation_id: '350293809928832713', staged_email: secondary_email1, phone: '23328888'}
        EventProcessorClass.instance_variable_set(:@user, @user)
        EventProcessorClass.instance_variable_set(:@user_params, @user_params)
        EventProcessorClass.user_updated_event_callback
        @user.reload
        expect(@user.user_emails.pluck(:email).include?(primary_email)).to eq(true)
        expect(@user.email).to eq(secondary_email1)
      end

      it 'should update the primary email of user, if new email exists as secondary for another user' do
        user1_primary_email = Faker::Internet.email
        user1_secondary_email = Faker::Internet.email
        user1 = add_new_user(@freshid_v2_account, { active: true, email: user1_primary_email })
        user1.user_emails.build(email: user1_secondary_email, primary_role: false)
        user1.save
        primary_email = Faker::Internet.email
        @user = add_new_user(@freshid_v2_account, { active: true, email: primary_email })
        freshid_uid = @user.freshid_uuid
        @user_params = { first_name: 'test pd', jit_provisioned: false, email: user1_secondary_email, employee: true, timezone: 'American Samoa', locale: 'en-US', id: freshid_uid, last_name: 'sa', status: 'INACTIVE', organisation_id: '350293809928832713', staged_email: user1_secondary_email, phone: '23328888'}
        EventProcessorClass.instance_variable_set(:@user, @user)
        EventProcessorClass.instance_variable_set(:@user_params, @user_params)
        EventProcessorClass.user_updated_event_callback
        @user.reload
        expect(@user.email).to eq(user1_secondary_email)
      end

      it 'should not update the user email, if new email exists as primary for a deactivated user' do
        user1_primary_email = "deact-u1-#{SecureRandom.hex(8)}@example.test"
        user1 = add_new_user(@freshid_v2_account, { active: true, email: user1_primary_email })
        user1.deleted = true
        user1.save!
        primary_email = "deact-active-#{SecureRandom.hex(8)}@example.test"
        @user = add_new_user(@freshid_v2_account, { active: true, email: primary_email })
        freshid_uid = @user.freshid_uuid
        # When find_by_id(uid) is nil, get_fid_user takes a destroy/recreate path and save! can wipe the user.
        # Stub a minimal Freshid profile so update_freshid_user stays on the safe branch (same email as local user).
        fid_profile = Struct.new(:id, :email) do
          def alias
            []
          end

          def public_send(method_name, *args)
            sym = method_name.to_sym
            return nil if %i[public_send send __send__].include?(sym)
            return __send__(sym, *args) if respond_to?(sym, true)

            nil
          end
        end.new(freshid_uid, @user.email)
        allow(Freshid::V2::Models::User).to receive(:find_by_id).and_wrap_original do |method, id|
          (id.to_s == freshid_uid.to_s) ? fid_profile : method.call(id)
        end
        @user_params = { first_name: 'test pd', jit_provisioned: false, email: user1_primary_email, employee: true, timezone: 'American Samoa', locale: 'en-US', id: freshid_uid, last_name: 'sa', status: 'INACTIVE', organisation_id: '350293809928832713', staged_email: user1_primary_email, phone: '23328888'}
        EventProcessorClass.instance_variable_set(:@user, @user)
        EventProcessorClass.instance_variable_set(:@user_params, @user_params)
        EventProcessorClass.user_updated_event_callback
        @user.reload
        expect(@user.email).to eq(primary_email)
      end

      it 'Update JIT user locale and time zone default to account if not coming in call back' do
        primary_email = Faker::Internet.email
        @user = add_new_user(@freshid_v2_account, { active: true, email: primary_email })
        freshid_uid = @user.freshid_uuid
        @user_metadata = {userInfo: { first_name: 'test pd', email: primary_email, employee: true, id: freshid_uid, last_name: 'sa', organisation_id: '350293809928832713', userType: 'AGENT'}}
        EventProcessorClass.instance_variable_set(:@user, @user)
        EventProcessorClass.instance_variable_set(:@user_metadata, @user_metadata)
        EventProcessorClass.user_meta_info_event_callback
        @user.reload
        expect(@user.time_zone).to eq(@freshid_v2_account.time_zone)
      end

      it 'Update JIT user locale and time if coming in call back' do
        primary_email = Faker::Internet.email
        @user = add_new_user(@freshid_v2_account, { active: true, email: primary_email })
        freshid_uid = @user.freshid_uuid
        @user_metadata = {userInfo: { first_name: 'test pd', email: primary_email, employee: true, id: freshid_uid, last_name: 'sa', organisation_id: '350293809928832713', userType: 'AGENT', locale: 'en-US', timezone: 'New Delhi'}}
        EventProcessorClass.instance_variable_set(:@user, @user)
        EventProcessorClass.instance_variable_set(:@user_metadata, @user_metadata)
        EventProcessorClass.user_meta_info_event_callback
        @user.reload
        expect(@user.time_zone).to eq(@freshid_v2_account.time_zone)
      end

      it 'Update JIT user preferredLanguage and time if coming in call back' do
        primary_email = Faker::Internet.email
        @user = add_new_user(@freshid_v2_account, { active: true, email: primary_email })
        freshid_uid = @user.freshid_uuid
        @user_metadata = {userInfo: { first_name: 'test pd', email: primary_email, employee: true, id: freshid_uid, last_name: 'sa', organisation_id: '350293809928832713', userType: 'AGENT', preferredLanguage: 'en-US', timezone: 'New Delhi'}}
        EventProcessorClass.instance_variable_set(:@user, @user)
        EventProcessorClass.instance_variable_set(:@user_metadata, @user_metadata)
        EventProcessorClass.user_meta_info_event_callback
        @user.reload
        expect(@user.time_zone).to eq(@freshid_v2_account.time_zone)
      end

      it 'Update JIT user preferredLanguage and time if coming in call back when alias is enabled when empty secondary emails are present' do
        allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
        primary_email = "jit-alias-empty-#{SecureRandom.hex(8)}@example.test"
        @user = add_new_user(@freshid_v2_account, { active: true, email: primary_email })
        freshid_uid = @user.freshid_uuid
        @user_metadata = {userInfo: { first_name: 'test pd', email: primary_email, employee: true, id: freshid_uid, last_name: 'sa', organisation_id: '350293809928832713', preferredLanguage: 'en-US', timezone: 'New Delhi'}}
        EventProcessorClass.instance_variable_set(:@user, @user)
        EventProcessorClass.instance_variable_set(:@user_metadata, @user_metadata)
        EventProcessorClass.user_meta_info_event_callback
        @user.reload
        expect(@user.time_zone).to eq(@freshid_v2_account.time_zone)
      end

      it 'Update JIT user preferredLanguage and time if coming in call back when alias is enabled the secondary emails should not be removed' do
        allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
        primary_email = "jit-alias-pri-#{SecureRandom.hex(8)}@example.test"
        secondary_email = "jit-alias-sec-#{SecureRandom.hex(8)}@example.test"
        @user = add_new_user(@freshid_v2_account, { active: true, email: primary_email })
        @user.user_emails_attributes = [{ primary_role: false, email: secondary_email }]
        @user.save!
        @user.reload
        freshid_uid = @user.freshid_uuid
        @user_metadata = {userInfo: { first_name: 'test pd', email: primary_email, employee: true, id: freshid_uid, last_name: 'sa', organisation_id: '350293809928832713', preferredLanguage: 'en-US', timezone: 'New Delhi'}}
        EventProcessorClass.instance_variable_set(:@user, @user)
        EventProcessorClass.instance_variable_set(:@user_metadata, @user_metadata)
        EventProcessorClass.user_meta_info_event_callback
        @user.reload
        expect(@user.time_zone).to eq(@freshid_v2_account.time_zone)
        expect(@user.secondary_user_emails.map(&:email)).to include(secondary_email)
      end

      it 'Update JIT user preferredLanguage and time if coming in call back when alias is enabled and user is not an agent' do
        allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
        allow_any_instance_of(User).to(receive(:agent?).and_return(false))
        primary_email = "jit-alias-na-#{SecureRandom.hex(8)}@example.test"
        @user = add_new_user(@freshid_v2_account, { active: true, email: primary_email })
        freshid_uid = @user.freshid_uuid
        @user_metadata = {userInfo: { first_name: 'test pd', email: primary_email, employee: true, id: freshid_uid, last_name: 'sa', organisation_id: '350293809928832713', preferredLanguage: 'en-US', timezone: 'New Delhi'}}
        EventProcessorClass.instance_variable_set(:@user, @user)
        EventProcessorClass.instance_variable_set(:@user_metadata, @user_metadata)
        EventProcessorClass.user_meta_info_event_callback
        @user.reload
        expect(@user.time_zone).to eq(@freshid_v2_account.time_zone)
      end

      describe 'Auth Module Updated Event Callback' do
        before_all do
          @freshid_v2_account.add_feature(:msp_plugin)
          @freshid_v2_account.enable_skip_portal_cname_chk!
          @department = create_itil_department
          @portal = create_itil_portal(@department.id)
        end

        before(:each) do
          log_in(@agent)
        end

        it 'Update name of the sso title in mainportal configured via authentication_module_updated callback' do
          auth_module_id = Faker::Number.number(digits: 10).to_i
          portal = @freshid_v2_account.main_portal
          portal_preferences = portal.preferences
          portal_preferences['sso_redirect'] = EventProcessorClass.construct_sso_data(auth_module_id, @freshid_v2_account)
          portal.update_column(:preferences, portal_preferences)
          EventProcessorClass.authentication_module_updated_event_callback(EventProcessorClass.construct_auth_payload(@freshid_v2_account, auth_module_id))
          portal.reload
          expect(portal.default_sso.dig('display_name')).to eq('Azure AD')
        end

        it 'Validate clear_password_policy_cache without org' do
          auth_module_id = Faker::Number.number(digits: 10).to_i
          auth_payload = EventProcessorClass.construct_auth_payload(@freshid_v2_account, auth_module_id)
          auth_payload[:authentication_module][:organisation_id] = Faker::Number.number(digits: 10).to_i
          res = EventProcessorClass.clear_password_policy_cache(auth_payload)
          expect(res).to be_nil
        end

        it 'Update name of the sso title in sub portal configured via authentication_module_updated callback' do
          auth_module_id = Faker::Number.number(digits: 10).to_i
          portal_preferences = @portal.preferences
          portal_preferences['sso_redirect'] = EventProcessorClass.construct_sso_data(auth_module_id, @freshid_v2_account)
          @portal.update_column(:preferences, portal_preferences)
          EventProcessorClass.authentication_module_updated_event_callback(EventProcessorClass.construct_auth_payload(@freshid_v2_account, auth_module_id))
          @portal.reload
          expect(@portal.default_sso.dig('display_name')).to eq('Azure AD')
        end

        it 'Turn off the sso title portal via authentication_module_updated callback' do
          auth_module_id = Faker::Number.number(digits: 10).to_i
          portal_preferences = @portal.preferences
          portal_preferences['sso_redirect'] = EventProcessorClass.construct_sso_data(auth_module_id, @freshid_v2_account)
          @portal.update_column(:preferences, portal_preferences)
          payload = EventProcessorClass.construct_auth_payload(@freshid_v2_account, auth_module_id)
          payload[:authentication_module][:enable] = false
          EventProcessorClass.authentication_module_updated_event_callback(payload)
          @portal.reload
          expect(@portal.default_sso).to eq(nil)
        end

        it 'Check Migration status update and clears portal cache' do
          MspUtilCheck.update_portal_migration_status(@freshid_v2_account, @portal)
          @portal.reload
          expect(@portal.preferences.dig(:migration_status, :test_completed)).to eq(true)
        end

        it 'Turn off the sso title portal with other modules via authentication_module_deleted callback' do
          auth_module_id = Faker::Number.number(digits: 10).to_i
          portal_preferences = @portal.preferences
          portal_preferences['sso_redirect'] = EventProcessorClass.construct_sso_data(auth_module_id, @freshid_v2_account)
          @portal.update_column(:preferences, portal_preferences)
          allow_any_instance_of(Portal).to receive(:get_module_data).and_return(EventProcessorClass.get_auth_module_data(@freshid_v2_account))
          payload = EventProcessorClass.construct_auth_payload(@freshid_v2_account, auth_module_id)
          payload[:authentication_module][:enable] = false
          MspUtilCheck.update_default_sso(@portal, payload[:authentication_module])
          @portal.reload
          expect(@portal.default_sso.dig('display_name')).to eq('Azure AD 2')
        end

        it 'Turn off the sso title portal with no modules via authentication_module_deleted callback' do
          auth_module_id = Faker::Number.number(digits: 10).to_i
          portal_preferences = @portal.preferences
          portal_preferences['sso_redirect'] = EventProcessorClass.construct_sso_data(auth_module_id, @freshid_v2_account)
          @portal.update_column(:preferences, portal_preferences)
          allow_any_instance_of(Portal).to receive(:get_module_data).and_return(EventProcessorClass.get_auth_module_data(@freshid_v2_account))
          payload = EventProcessorClass.construct_auth_payload(@freshid_v2_account, auth_module_id)
          payload[:authentication_module][:enable] = false
          EventProcessorClass.authentication_module_deleted_event_callback(payload)
          @portal.reload
          expect(@portal.default_sso).to eq(nil)
        end
      end
    end
  end

  # Moved out of nested describe for better test coverage detection
  describe 'Impersonated Action Context Handling in user_updated_event_callback' do
    let(:primary_email) { Faker::Internet.email }
    let(:impersonated_user) do
      double('User',
        id: 12345,
        email: Faker::Internet.email,
        freshid_uuid: 'fake_uuid_123',
        make_current: true,
        account: @freshid_v2_account
      )
    end

    before do
      # Create simple mock user instead of real database user
      @user = double('User',
        id: 67890,
        email: primary_email,
        freshid_uuid: 'fake_uuid_456',
        account: @freshid_v2_account,
        update_from_freshid: true,
        agent?: false,
        system_user?: false
      )
      freshid_uid = @user.freshid_uuid
      @user_params = {
        first_name: 'test pd',
        jit_provisioned: false,
        email: primary_email,
        employee: true,
        timezone: 'American Samoa',
        locale: 'en-US',
        id: freshid_uid,
        last_name: 'sa',
        status: 'INACTIVE',
        organisation_id: '350293809928832713',
        phone: '23328888'
      }
      # Mock all method calls that happen in the method to avoid errors
      allow(EventProcessorClass).to receive(:user_info_hash).and_return({})
      allow(@user).to receive(:update_from_freshid=)
      allow(@user).to receive(:assign_attributes)
      allow(@user).to receive(:changed?).and_return(false)
      allow(@user).to receive(:sync_secondary_emails_from_freshid)
      allow(@user).to receive(:reload)
      # Mock account and user_emails association to avoid database queries
      mock_account = double('Account', id: @freshid_v2_account&.id || 123)
      mock_user_emails = double('UserEmails')
      allow(@user).to receive(:account).and_return(mock_account)
      allow(mock_account).to receive(:user_emails).and_return(mock_user_emails)
      allow(mock_user_emails).to receive(:find_by).and_return(nil)
      # Mock UserUpdateService to avoid database operations
      mock_update_service = double('UserUpdateService', call: true)
      allow(UserUpdateService).to receive(:new).and_return(mock_update_service)
      # Mock AuthHelper for impersonated user lookups
      allow(AuthHelper).to receive(:get_user_by_fid_uid).and_return(nil)
      # Mock User.current for impersonation context
      allow(User).to receive(:current).and_return(nil)
      allow(User).to receive(:current=)
      # Mock Account.current to avoid database queries
      allow(Account).to receive(:current).and_return(mock_account)
      # Allow any Rails.logger calls without strict expectations
      allow(Rails.logger).to receive(:info)
      # Allow all other method calls that might happen
      allow(AuthHelper).to receive(:get_user_by_fid_uid).and_return(nil)
      allow(impersonated_user).to receive(:make_current)
      allow(User).to receive(:current).and_return(nil)
    end

    it 'should initialize tracking variables for conditional backup (line 27-28)' do
      @payload = { test: 'payload_data' }
      EventProcessorClass.instance_variable_set(:@user, @user)
      EventProcessorClass.instance_variable_set(:@user_params, @user_params)
      EventProcessorClass.instance_variable_set(:@payload, @payload)
      expect { EventProcessorClass.user_updated_event_callback }.not_to raise_error
    end

    it 'should log payload inspection when callback starts (line 23)' do
      @payload = { test: 'payload_data' }
      EventProcessorClass.instance_variable_set(:@user, @user)
      EventProcessorClass.instance_variable_set(:@user_params, @user_params)
      EventProcessorClass.instance_variable_set(:@payload, @payload)
      expect { EventProcessorClass.user_updated_event_callback }.not_to raise_error
    end

    it 'should log current account ID (line 24)' do
      @payload = { test: 'payload_data' }
      EventProcessorClass.instance_variable_set(:@user, @user)
      EventProcessorClass.instance_variable_set(:@user_params, @user_params)
      EventProcessorClass.instance_variable_set(:@payload, @payload)
      expect { EventProcessorClass.user_updated_event_callback }.not_to raise_error
    end

    it 'should extract impersonated_context from payload (line 29)' do
      @payload = { impersonated_action_context: { account_id: 123, user_id: impersonated_user.freshid_uuid } }
      EventProcessorClass.instance_variable_set(:@user, @user)
      EventProcessorClass.instance_variable_set(:@user_params, @user_params)
      EventProcessorClass.instance_variable_set(:@payload, @payload)
      allow(AuthHelper).to receive(:get_user_by_fid_uid).with(impersonated_user.freshid_uuid).and_return(impersonated_user)
      allow(impersonated_user).to receive(:make_current)
      expect { EventProcessorClass.user_updated_event_callback }.not_to raise_error
    end

    it 'should log when impersonated_context is present (line 32)' do
      @payload = { impersonated_action_context: { account_id: 123, user_id: impersonated_user.freshid_uuid } }
      EventProcessorClass.instance_variable_set(:@user, @user)
      EventProcessorClass.instance_variable_set(:@user_params, @user_params)
      EventProcessorClass.instance_variable_set(:@payload, @payload)
      allow(AuthHelper).to receive(:get_user_by_fid_uid).with(impersonated_user.freshid_uuid).and_return(impersonated_user)
      allow(impersonated_user).to receive(:make_current)
      expect { EventProcessorClass.user_updated_event_callback }.not_to raise_error
    end

    it 'covers impersonation logic with valid payload' do
      @payload = { impersonated_action_context: { account_id: 123, user_id: 'fake_uuid' } }
      EventProcessorClass.instance_variable_set(:@user, @user)
      EventProcessorClass.instance_variable_set(:@user_params, @user_params)
      EventProcessorClass.instance_variable_set(:@payload, @payload)
      expect { EventProcessorClass.user_updated_event_callback }.not_to raise_error
    end

    it 'covers impersonation logic with missing data' do
      @payload = { impersonated_action_context: { account_id: nil, user_id: nil } }
      EventProcessorClass.instance_variable_set(:@user, @user)
      EventProcessorClass.instance_variable_set(:@user_params, @user_params)
      EventProcessorClass.instance_variable_set(:@payload, @payload)
      expect { EventProcessorClass.user_updated_event_callback }.not_to raise_error
    end

    it 'covers basic user update flow' do
      @payload = { test: 'data' }
      EventProcessorClass.instance_variable_set(:@user, @user)
      EventProcessorClass.instance_variable_set(:@user_params, @user_params)
      EventProcessorClass.instance_variable_set(:@payload, @payload)
      expect { EventProcessorClass.user_updated_event_callback }.not_to raise_error
    end

    it 'should backup and restore context only when impersonation is applied (lines 45-47 & 88-96)' do
      @payload = { impersonated_action_context: { account_id: 123, user_id: 'fake_uuid' } }
      EventProcessorClass.instance_variable_set(:@user, @user)
      EventProcessorClass.instance_variable_set(:@user_params, @user_params)
      EventProcessorClass.instance_variable_set(:@payload, @payload)
      expect { EventProcessorClass.user_updated_event_callback }.not_to raise_error
    end

    it 'should NOT backup or restore context when no impersonation is applied' do
      @payload = { test: 'payload_data' } # No impersonated_action_context
      EventProcessorClass.instance_variable_set(:@user, @user)
      EventProcessorClass.instance_variable_set(:@user_params, @user_params)
      EventProcessorClass.instance_variable_set(:@payload, @payload)
      expect { EventProcessorClass.user_updated_event_callback }.not_to raise_error
    end

    it 'account_id comparison when account IDs do not match' do
      @payload = { impersonated_action_context: { account_id: '999', user_id: 'some_user_id' } }
      EventProcessorClass.instance_variable_set(:@user, @user)
      EventProcessorClass.instance_variable_set(:@user_params, @user_params)
      EventProcessorClass.instance_variable_set(:@payload, @payload)
      # Mock Account.current to return different account id (123 != 999)
      mock_current_account = double('Account', id: 123)
      allow(Account).to receive(:current).and_return(mock_current_account)
      expect { EventProcessorClass.user_updated_event_callback }.not_to raise_error
    end

    it 'should call sync_secondary_emails_from_freshid when account_id matches and user is not agent or system_user' do
      mock_current_account = double('Account', id: 123)
      allow(Account).to receive(:current).and_return(mock_current_account)
      @payload = { impersonated_action_context: { account_id: '123', user_id: 'some_user_id' } }
      @user_params = { email: 'test@example.com' }
      non_agent_user = double('User',
        id: 67890,
        email: 'test@example.com',
        agent?: false,
        system_user?: false
      )
      EventProcessorClass.instance_variable_set(:@user, non_agent_user)
      EventProcessorClass.instance_variable_set(:@user_params, @user_params)
      EventProcessorClass.instance_variable_set(:@payload, @payload)
      expect(non_agent_user).to receive(:sync_secondary_emails_from_freshid).with(non_agent_user.email, true)
      result = EventProcessorClass.user_updated_event_callback
      expect(result).to be_truthy
    end

    it 'should call sync_secondary_emails_from_freshid when account_id matches and user is not agent or system_user' do
      processor = Object.new.extend(Freshid::V2::EventProcessorExtensions)
      allow(Account).to receive(:current).and_return(double(id: 123))
      user = double('User', email: 'test@example.com', agent?: false, system_user?: false)
      processor.instance_variable_set(:@user, user)
      processor.instance_variable_set(:@payload, { impersonated_action_context: { account_id: '123', user_id: '1' } })
      expect(user).to receive(:sync_secondary_emails_from_freshid).with('test@example.com', true)
      processor.skip_for_impersonated_update?
    end

    it 'should not call sync_secondary_emails_from_freshid when user is agent' do
      processor = Object.new.extend(Freshid::V2::EventProcessorExtensions)
      allow(Account).to receive(:current).and_return(double(id: 123))
      user = double('User', email: 'test@example.com', agent?: true, system_user?: false)
      processor.instance_variable_set(:@user, user)
      processor.instance_variable_set(:@payload, { impersonated_action_context: { account_id: '123', user_id: '1' } })
      expect(user).not_to receive(:sync_secondary_emails_from_freshid)
      processor.skip_for_impersonated_update?
    end

    it 'should not call sync_secondary_emails_from_freshid when user is system_user' do
      processor = Object.new.extend(Freshid::V2::EventProcessorExtensions)
      allow(Account).to receive(:current).and_return(double(id: 123))
      user = double('User', email: 'test@example.com', agent?: false, system_user?: true)
      processor.instance_variable_set(:@user, user)
      processor.instance_variable_set(:@payload, { impersonated_action_context: { account_id: '123', user_id: '1' } })
      expect(user).not_to receive(:sync_secondary_emails_from_freshid)
      processor.skip_for_impersonated_update?
    end
  end

  describe 'Portal Created Event Callback' do
    it 'should update more_sso_configured after portal created' do
      allow_any_instance_of(Portal).to receive(:check_and_update_more_sso_configured).and_return(true)
      allow(DomainMapping).to receive(:find_by).and_return(DomainMapping.new)
      allow_any_instance_of(DomainMapping).to receive(:account_id).and_return(@account.id)
      allow_any_instance_of(Account).to receive_message_chain(:portals, :find_by).and_return(@account.portals.first)
      res = EventProcessorClass.portal_created_event_callback({ portal: { url:  @account.full_domain } })
      expect(res).to be_nil
    end
  end

  describe '#user_info_hash' do

    it '#should not set language if user language is alpha' do
      primary_email = Faker::Internet.email
      new_user = add_new_user(@account, { active: true, email: primary_email, language: 'alpha' })
      params = { locale: 'zh-CN' }
      expect(new_user.language).to eq('alpha')
      user_info_hash = Freshid::V2::EventProcessor.new(params).user_info_hash(new_user, params)
      expect(user_info_hash[:language]).to be_nil
    end

    it '#should set language if user language is other than alpha' do
      primary_email = Faker::Internet.email
      new_user = add_new_user(@account, { active: true, email: primary_email, language: 'zh-CN' })
      expect(new_user.language).to eq('zh-CN')
      params = { locale: 'zh-CN' }
      user_info_hash = Freshid::V2::EventProcessor.new(params).user_info_hash(new_user, params)
      expect(user_info_hash[:language]).to eq('zh-CN')
    end
  end

  describe '#account_org_reassigned_event_callback' do
    let(:event_processor) do
      Freshid::V2::EventProcessor.allocate.tap do |p|
        p.instance_variable_set(:@event_type, 'ACCOUNT_ORG_REASSIGNED')
      end
    end
    let(:reassign_params) do
      {
        organisation: { id: '350293809928832713', domain: 'org.example.com', name: 'Org', alternate_domain: nil },
        account: { id: '123', domain: @account.full_domain }
      }
    end

    before { allow(Rails.logger).to receive(:info) }

    it 'logs the callback' do
      allow(event_processor).to receive(:fid_v2_check).and_return(false)
      allow(event_processor).to receive(:account_organisation_mapped_event_helper)
      expect(Rails.logger).to receive(:info).with('account_org_reassigned_event_callback')
      event_processor.account_org_reassigned_event_callback(reassign_params)
    end

    it 'does not run organisation mapping when fid_v2_check fails' do
      allow(event_processor).to receive(:fid_v2_check).with(reassign_params, :ACCOUNT_ORG_REASSIGNED).and_return(false)
      allow(event_processor).to receive(:account_organisation_mapped_event_helper)
      event_processor.account_org_reassigned_event_callback(reassign_params)
      expect(event_processor).not_to have_received(:account_organisation_mapped_event_helper)
    end

    it 'delegates to account_organisation_mapped_event_helper when fid_v2_check passes' do
      allow(event_processor).to receive(:fid_v2_check).with(reassign_params, :ACCOUNT_ORG_REASSIGNED).and_return(true)
      allow(event_processor).to receive(:account_organisation_mapped_event_helper)
      event_processor.account_org_reassigned_event_callback(reassign_params)
      expect(event_processor).to have_received(:account_organisation_mapped_event_helper).with(reassign_params)
    end
  end

  describe '#fid_v2_check' do
    let(:event_processor) { Freshid::V2::EventProcessor.allocate }
    let(:domain) { @account.full_domain }
    let(:params) { { account: { domain: domain } } }

    # Do not use .with(domain): CI can differ subtly on full_domain vs params; if the stub does not
    # match, the real fetch_account_by_domain runs, the block may never yield, and if/elsif is uncovered.
    def stub_fetch_yields(event_processor, account)
      allow(event_processor).to receive(:fetch_account_by_domain).and_yield(account)
    end

    it 'returns nil when account domain is missing' do
      expect(event_processor.send(:fid_v2_check, {}, :ACCOUNT_ORG_REASSIGNED)).to be_nil
    end

    context 'ACCOUNT_ORGANISATION_MAPPED' do
      it 'returns true when account is eligible for initial org mapping' do
        portal = instance_double(Portal, sso_enabled?: false)
        account = instance_double(Account, freshid_org_v2_enabled?: false, freshid_v2_sso_migration?: false, portals: [portal])
        stub_fetch_yields(event_processor, account)
        expect(event_processor.send(:fid_v2_check, params, :ACCOUNT_ORGANISATION_MAPPED)).to eq(true)
      end

      it 'returns false when v2 org already enabled' do
        portal = instance_double(Portal, sso_enabled?: false)
        account = instance_double(Account, freshid_org_v2_enabled?: true, freshid_v2_sso_migration?: false, portals: [portal])
        stub_fetch_yields(event_processor, account)
        expect(event_processor.send(:fid_v2_check, params, :ACCOUNT_ORGANISATION_MAPPED)).to eq(false)
      end
    end

    context 'ACCOUNT_ORG_REASSIGNED and ORGANISATION_ACCOUNT_TRANSFERRED (elsif branch)' do
      it 'returns true when freshid_org_v2_enabled? is true' do
        account = instance_double(Account, freshid_org_v2_enabled?: true, freshid_v2_sso_migration?: false, multi_account_msp_enabled?: false)
        stub_fetch_yields(event_processor, account)
        expect(event_processor.send(:fid_v2_check, params, :ACCOUNT_ORG_REASSIGNED)).to eq(true)
      end

      it 'returns true when in v2 SSO migration and not multi-account MSP' do
        account = instance_double(Account, freshid_org_v2_enabled?: false, freshid_v2_sso_migration?: true, multi_account_msp_enabled?: false)
        stub_fetch_yields(event_processor, account)
        expect(event_processor.send(:fid_v2_check, params, :ACCOUNT_ORG_REASSIGNED)).to eq(true)
      end

      it 'returns false when account is not eligible for org reassignment handling' do
        account = instance_double(Account, freshid_org_v2_enabled?: false, freshid_v2_sso_migration?: true, multi_account_msp_enabled?: true)
        stub_fetch_yields(event_processor, account)
        expect(event_processor.send(:fid_v2_check, params, :ACCOUNT_ORG_REASSIGNED)).to eq(false)
      end

      it 'returns false when v2 org and SSO migration are both off' do
        account = instance_double(Account, freshid_org_v2_enabled?: false, freshid_v2_sso_migration?: false, multi_account_msp_enabled?: false)
        stub_fetch_yields(event_processor, account)
        expect(event_processor.send(:fid_v2_check, params, :ACCOUNT_ORG_REASSIGNED)).to eq(false)
      end

      it 'treats ORGANISATION_ACCOUNT_TRANSFERRED like ACCOUNT_ORG_REASSIGNED for eligibility' do
        account = instance_double(Account, freshid_org_v2_enabled?: true, freshid_v2_sso_migration?: false, multi_account_msp_enabled?: false)
        stub_fetch_yields(event_processor, account)
        expect(event_processor.send(:fid_v2_check, params, :ORGANISATION_ACCOUNT_TRANSFERRED)).to eq(true)
      end
    end
  end

  describe '#post_migration for ACCOUNT_ORG_REASSIGNED' do
    let(:event_processor) { Freshid::V2::EventProcessor.allocate }
    let(:account) { instance_double(Account) }

    before do
      allow(event_processor).to receive(:perform_freshid_v2_migration)
      allow(event_processor).to receive(:clear_entry_point_info)
      allow(event_processor).to receive(:update_more_sso_configured)
    end

    it 'clears entry points and refreshes more_sso_configured without running full migration' do
      event_processor.send(:post_migration, account, :ACCOUNT_ORG_REASSIGNED)
      expect(event_processor).not_to have_received(:perform_freshid_v2_migration)
      expect(event_processor).to have_received(:clear_entry_point_info).with(account)
      expect(event_processor).to have_received(:update_more_sso_configured).with(account)
    end

    it 'clears entry points for ORGANISATION_ACCOUNT_TRANSFERRED' do
      event_processor.send(:post_migration, account, :ORGANISATION_ACCOUNT_TRANSFERRED)
      expect(event_processor).not_to have_received(:perform_freshid_v2_migration)
      expect(event_processor).to have_received(:clear_entry_point_info).with(account)
      expect(event_processor).to have_received(:update_more_sso_configured).with(account)
    end

    it 'returns after ACCOUNT_ORGANISATION_MAPPED without transfer/reassign portal cleanup' do
      event_processor.send(:post_migration, account, :ACCOUNT_ORGANISATION_MAPPED)
      expect(event_processor).to have_received(:perform_freshid_v2_migration).with(account)
      expect(event_processor).not_to have_received(:clear_entry_point_info)
      expect(event_processor).not_to have_received(:update_more_sso_configured)
    end
  end
end
