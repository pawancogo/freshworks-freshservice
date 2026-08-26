require_relative '../../spec_helper'

describe Itil::ProbeSettingsController do
  include Cmdb::CmdbTestHelper
	setup :activate_authlogic

	before do
    @account.reload
		login_admin
	end

  describe "feature access gating for ad user sync" do
    before do
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
    end

    context "when ERM flag is disabled" do
      before do
        allow_any_instance_of(Account).to receive(:ad_user_sync_for_advanced_itam?).and_return(false)
      end

      it "allows index when cmdb is enabled" do
        allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(true)

        get :index, format: 'html'

        expect(response).to be_successful
        expect(response).to render_template("itil/probe_settings/index")
      end

      it "denies index when cmdb is disabled even if HAM is enabled" do
        allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(false)

        get :index, format: 'html'

        expect(response).to be_successful
        expect(response).to render_template("errors/non_covered_feature")
      end
    end

    context "when ERM flag is enabled" do
      before do
        allow_any_instance_of(Account).to receive(:ad_user_sync_for_advanced_itam?).and_return(true)
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
      end

      it "allows index when HAM is enabled" do
        allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)

        get :index, format: 'html'

        expect(response).to be_successful
        expect(response).to render_template("itil/probe_settings/index")
      end

      it "denies index when HAM is disabled even if cmdb is enabled" do
        allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(false)

        get :index, format: 'html'

        expect(response).to be_successful
        expect(response).to render_template("errors/non_covered_feature")
      end
    end
  end

	describe "#index" do
		
		it "render index" do
			admin_users_count = @account.ad_users.where(admin: true).count
			get :index, :format => 'html'
			expect(response).to be_successful_with_body(/Settings/)
			expect(response).to render_template "itil/probe_settings/index" 
			expect(assigns("admin_ad_users").count).to eq(admin_users_count)
		end
	end

	describe "Admin user configuration related specs" do

		before_all do
			@login_name = Faker::Name.name
			@domain_name = "#{Faker::Name.name} - #{SecureRandom.hex(4)}"
		end

		def find_domain_and_ad_user(existing_domain_name=nil, existing_login_name = nil)
			@domain = @account.domains.find_by(name: existing_domain_name || @domain_name)
			@domain.should be_an_instance_of Itil::Domain	
			@ad_user = @account.ad_users.find_by(login_name: existing_login_name || @login_name, domain_id: @domain.id)
			@ad_user.should be_an_instance_of Itil::AdUser
			@ad_user.user.should be_an_instance_of User
		end

		describe "#add_admin_user" do

			context "when ad user and domain is already available" do

				it "should update the existing ad_user as admin" do
					@ad_user = FactoryBot.create(:itil_ad_user)
					put :add_admin_user, params: { :domain_name => @ad_user.itil_domain.name, :login_name => @ad_user.login_name }, :format => 'html'
					response.should render_template 'itil/probe_settings/_admin_ad_users'
					find_domain_and_ad_user(@ad_user.itil_domain.name, @ad_user.login_name)
					@ad_user.admin.should be true
				end

			end

			context "when ad user and domain combination is not available" do

				it "should create the ad_user as admin" do
					put :add_admin_user, params: { :domain_name => @domain_name, :login_name => @login_name }, :format => 'html'
					response.should render_template 'itil/probe_settings/_admin_ad_users'
					find_domain_and_ad_user
					@ad_user.admin.should be true
				end

			end
		end

		describe "#delete_admin_user" do

			it "should be success" do
				@ad_user = FactoryBot.create(:itil_ad_user, admin: true)
				find_domain_and_ad_user(@ad_user.itil_domain.name,@ad_user.login_name)
				put :delete_admin_user, params: { :id => @ad_user.id }, :format => 'html'
				response.body.should be_blank
				(new_ad_user = @account.ad_users.find(@ad_user.id)).should be_an_instance_of Itil::AdUser
				new_ad_user.admin.should be false
			end

		end

	end

	describe "#toggle_discovery_auto_update" do

		it "should successfully enable the discovery_auto_assignment feature" do
			@account.features.discovery_auto_assignment.destroy
			put :toggle_discovery_auto_update
			expect(response).to be_successful
			@account.reset_feature_from_cache_variable
			@account.features_included?(:discovery_auto_assignment).should be_truthy
		end

		it "should successfully disable the discovery_auto_assignment feature" do
			@account.features.discovery_auto_assignment.create
			put :toggle_discovery_auto_update
			expect(response).to be_successful
			@account.reset_feature_from_cache_variable
			@account.features_included?(:discovery_auto_assignment).should be_falsey
		end
	end

  describe '#user_sync_settings' do
    it 'should return true in deleted_users_sync when ad_user_delete_sync feature is enabled' do
      @account.features.ad_user_delete_sync.create
      get :user_sync_settings
      expect(response).to be_successful
      @account.features.reload.ad_user_delete_sync.destroy
      expect(assigns('deleted_users_sync')).to be_truthy
    end

    it 'should return true in disabled_users_sync when ad_user_disable_sync feature is enabled' do
      @account.features.ad_user_disable_sync.create
      get :user_sync_settings
      expect(response).to be_successful
      @account.features.reload.ad_user_disable_sync.destroy
      expect(assigns('disabled_users_sync')).to be_truthy
    end
  end

  describe '#toggle_ad_user_delete_sync' do
    it 'should enable ad_user_delete_sync feature when the feature is disabled' do
      @account.features.ad_user_delete_sync.destroy if @account.features.reload.ad_user_delete_sync?
      put :toggle_ad_user_delete_sync
      expect(response).to be_successful
      expect(@account.features.reload.ad_user_delete_sync?).to be_truthy
      @account.features.ad_user_delete_sync.destroy
    end

    it 'should disable ad_user_delete_sync feature when the feature is enabled' do
      @account.features.reload.ad_user_delete_sync.create
      put :toggle_ad_user_delete_sync
      expect(response).to be_successful
      expect(@account.features.reload.ad_user_delete_sync?).to be_falsey
    end
  end

  describe '#toggle_ad_user_disable_sync' do
    it 'should enable ad_user_disable_sync feature when the feature is disabled' do
      @account.features.ad_user_disable_sync.destroy if @account.features.reload.ad_user_disable_sync?
      put :toggle_ad_user_disable_sync
      expect(response).to be_successful
      expect(@account.features.reload.ad_user_disable_sync?).to be_truthy
      @account.features.ad_user_disable_sync.destroy
    end

    it 'should disable ad_user_disable_sync feature when the feature is enabled' do
      @account.features.reload.ad_user_disable_sync.create
      put :toggle_ad_user_disable_sync
      expect(response).to be_successful
      expect(@account.features.reload.ad_user_disable_sync?).to be_falsey
    end
  end
end
