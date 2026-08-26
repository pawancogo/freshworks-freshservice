require 'spec_helper'

describe Itil::MultiplePortalsController do
  include Itil::ItilModuleHelper
  include Itil::MultiportalHelper
  include WorkspaceTestHelper
  include SolutionsHelper

  setup :activate_authlogic

    before_all do
      @account.make_current
      @account.add_feature(:msp_plugin)
      @account.enable_skip_portal_cname_chk!
      RSpec::Mocks.with_temporary_scope do
        allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({status: true})
        allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
        allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
        @department = create_itil_department
        @portal1 = create_itil_portal(@department.id)
      end
    end

  	before(:each) do 
  		log_in(@agent)
      allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({status: true})
      allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      allow(Account).to receive(:current).and_return(@account)
    end

    def create_workspace_with_display_id(primary = false, name = Faker::Name.name, template_type = Workspace::TEMPLATE_TYPE[:hr], display_id = FactoryBot.generate(:workspace_helper_display_id))
      Account.current.workspaces.create(
        { name: name,
          state: 1,
          template_type: template_type,
          display_id: display_id,
          primary: primary
        })
    end

  	describe 'GET #new' do 
  		it 'renders new portal form' do
  			get :new 
  			response.should render_template 'itil/multiple_portals/new'
  			response.body.should =~ /#{I18n.t('admin.products.new.title')}/
  		end
  	end

  	describe 'GET #edit' do 
  		it 'renders edit portal form' do
  			get :edit, params: { id: @portal1.id }
  			response.should render_template 'itil/multiple_portals/edit'
  			response.body.should =~ /#{@portal1.name}/
      end
      it 'renders edit portal form with coverage for sso' do
        allow_any_instance_of(Account).to receive(:freshid_v2_sso_migration?).and_return(true)
        allow_any_instance_of(Account).to receive(:freshid_v2_sso_migration_details).and_return({last_date: Time.utc(2013, 1, 1).to_s})
        allow_any_instance_of(Account).to receive(:organisation).and_return(@account)
        allow_any_instance_of(Account).to receive(:journeys_enabled?).and_return(false)
        get :edit, params: { id: @portal1.id }
        expect(response.status).to eq(200)
      end
  	end

  	describe 'GET #index' do 
		it 'renders list of portals' do 
			url = @portal1.portal_url
			get :index
			response.should render_template "itil/multiple_portals/index"
			response.body.should =~ /#{url}/
    end
    it 'redirects if flag is on' do
      allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
      get :index
      response.body.should include('a/admin/portals')
    end
  	end

    describe 'Get #settings' do
      it 'render settings' do
        get :settings
        response.should render_template(:partial =>"itil/multiple_portals/_settings")
      end
    end

  	describe 'DELETE #delete_logo' do 
  		it 'deletes the logo of the portal' do
  			add_item(@portal1.id)
  			delete :delete_logo, params: { id: @portal1.id }
  			@account.portals.find_by(id: @portal1.id).logo.should eql nil
  		end
  	end

  	describe 'DELETE #delete_favicon' do 
  		it 'deletes the favicon of the portal' do
  			add_item(@portal1.id, "fav_icon")
  			delete :delete_favicon, params: { id: @portal1.id }
  			@account.portals.find_by(id: @portal1.id).fav_icon.should eql nil
  		end
  	end

    describe 'DELETE #destroy freshid enabled portal' do   
      it 'deletes the sso enabled portal and migrate to freshid' do
        portal2 = create_itil_portal(@department.id)
        @account.set_freshid_key(false)
        stub_request(:any,/freshidtest.local.dev/).to_rack(FakeFreshid)
        disable_sso(@account.main_portal)
        enable_sso(portal2)
        name = portal2.name
        allow_any_instance_of(Portal).to receive(:delete_cert).and_return(true)
        allow_any_instance_of(Portal).to receive(:update_citadel_portal_domains).and_return(true)
        Sidekiq::Testing.inline! do
          delete :destroy, params: { id: portal2.id }
        end
        @account.remove_instance_variable(:@freshid_enabled) if @account.instance_variable_defined?(:@freshid_enabled)
        @account.freshid_enabled?.should eql(true)
        @agent.reload.freshid_authorization.should_not be_nil
        @account.portals.find_by(id: portal2.id).should be nil
        flash[:notice].should include(name)
        response.should redirect_to "/itil/portals"
      ensure
        @account.remove_freshid_key
      end
    end

  	describe 'PUT #update and POST #create' do 

  		before_all do
  			@url = Faker::Internet.domain_name << ".com"
  		end

  		it 'updates existing portal with sso and ssl settings' do
        allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
        allow_any_instance_of(ActiveRecord::Validations::UniquenessValidator).to receive(:validate_each).and_return(true)
        put :update, params: { id: @portal1.id, product: {portal_attributes: {name: @portal1.name, portal_url:@url}.merge(sso_params)} }
  			updated_portal = @account.portals.find_by(id: @portal1.id)
        updated_portal.portal_url.should eql @url
        updated_portal.ssl_enabled.should eql true
        updated_portal.sso_enabled.should eql true
        updated_portal.sso_options.key?(:login_url).should be_truthy
  			flash[:notice] =~ /updated/
  			response.should redirect_to "/itil/portals"
  		end

      it 'updates existing portal with sso and ssl settings disabled' do
        allow_any_instance_of(ActiveRecord::Validations::UniquenessValidator).to receive(:validate_each).and_return(true)
        put :update, params: { id: @portal1.id, product: {portal_attributes: {name:@portal1.name, portal_url:@url, ssl_enabled: "0", sso_enabled: "0"}} }
        updated_portal = @account.portals.find_by(id: @portal1.id)
        updated_portal.ssl_enabled.should eql false
        updated_portal.sso_enabled.should eql false
        updated_portal.sso_options.should be_nil
        flash[:notice] =~ /updated/
        response.should redirect_to "/itil/portals"
      end

  		it 'renders error message on update' do 
  			put :update, params: { id: @portal1.id, :product => {:portal_attributes => {:portal_url => @url}} }
        expect(@portal1.portal_url).not_to eq @url
  		end
 
  		it 'creates new portal' do 
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
  			url = "#{Faker::Internet.domain_name}.com"
        post :create, params: { product: {portal_attributes: change_params(url).merge(sso_params)} }
        expected_portal = @account.portals.find_by(portal_url: url)
        expect(expected_portal).to_not be_nil
        expect(expected_portal.template).to_not be_nil
        expected_domain_mapping = DomainMapping.find_by(account_id: expected_portal.account_id, portal_id: expected_portal.id)
        expect(expected_domain_mapping).to_not be_nil
  			flash[:notice] =~ /created/
  			response.should redirect_to "/itil/portals"
        @account.portals.find_by(portal_url: url).delete
  		end

      it 'creates new portal with sso enabled and revert freshid', freshid: true do
        url = "#{Faker::Internet.domain_name}.com"
        disable_sso(@account.main_portal)
        disable_sso(@portal1)
        Sidekiq::Testing.inline! do
          post :create, params: { :product => { :portal_attributes => change_params(url).merge(sso_params)} }
        end
        @account.portals.find_by(portal_url: url).should_not be nil
        session[:flash][:notice] =~ /created/
        response.should redirect_to "/itil/portals"
        # @account.remove_instance_variable(:@freshid_enabled) if @account.instance_variable_defined?(:@freshid_enabled)
        # @account.freshid_enabled?.should eql(false)
        # @agent.reload.freshid_authorization.should be_nil
        @account.portals.find_by(portal_url: url).delete
      ensure
        @account.remove_freshid_key
      end

  		it 'renders customize template' do 
  			url = "#{Faker::Internet.domain_name}.com"
  			post :create, params: { :customize_portal => "customize_portal", :product => { :portal_attributes => change_params(url)} }
  			@account.portals.find_by(portal_url: url).should_not be nil
  			session[:flash][:notice] =~ /created/
   			response.should redirect_to "#{admin_portal_template_path(@account.portals.find_by(portal_url: url).id)}"
        @account.portals.find_by(portal_url: url).delete
   		end

  		it 'renders error message on create' do
  			post :create, params: { :product => {:portal_attributes => change_params("!@#*&&%")} }
  			@account.portals.find_by(portal_url: "!@#*&&%").should be nil
  			response.body.should =~ /#{assigns(:obj).errors.full_messages[0]}/
  		end

      it 'update helpdesk permissible domains' do 
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
        @account.features.restricted_helpdesk.create
        update_params = {"account"=>{"features"=>{"anonymous_tickets"=>"1", "open_solutions"=>"1", "auto_suggest_solutions"=>"1", "google_signin"=>"0", 
          "signup_link"=>"1", "captcha"=>"1"}, "permissible_domains"=>"#{@url}"}, "enable_restricted_helpdesk"=>"create"}
        put :update_settings, params: update_params
        @account.helpdesk_permissible_domains.find_by(domain: @url).should_not be_nil
        @account.reload
        @account.reset_feature_from_cache_variable
        @account.features.restricted_helpdesk.destroy
      end

      it 'enable restricted helpdesk feature' do 
        @account.features.restricted_helpdesk.destroy
        update_params = {"account"=>{"features"=>{"anonymous_tickets"=>"1", "open_solutions"=>"1", "auto_suggest_solutions"=>"1", "google_signin"=>"0", 
          "signup_link"=>"1", "captcha"=>"1"}, "permissible_domains"=>"new.com"}, "enable_restricted_helpdesk"=>"create"}
        put :update_settings, params: update_params
        @account.features.restricted_helpdesk.should_not be_blank
        @account.features.restricted_helpdesk.destroy
      end

      it 'should not enable freshid when any one of the portals has sso enabled' do
        @account.set_freshid_key(false)
        stub_request(:any,/freshidtest.local.dev/).to_rack(FakeFreshid)
        enable_sso(@account.main_portal)
        enable_sso(@portal1)
        Sidekiq::Testing.inline! do
          put :update, params: { id: @portal1.id, :product => {:portal_attributes => {sso_enabled: "0"}} }
        end
        @account.remove_instance_variable(:@freshid_enabled) if @account.instance_variable_defined?(:@freshid_enabled)
        @account.freshid_enabled?.should eql(false)
        @agent.reload.freshid_authorization.should be_nil
        disable_sso(@account.main_portal)
      ensure
        @account.remove_freshid_key
      end

      it 'should enable freshid when none of the portals has sso enabled' do
        @account.set_freshid_key(false)
        stub_request(:any,/freshidtest.local.dev/).to_rack(FakeFreshid)
        disable_sso(@account.main_portal)
        enable_sso(@portal1)
        allow_any_instance_of(ActiveRecord::Validations::UniquenessValidator).to receive(:validate_each).and_return(true)
        Sidekiq::Testing.inline! do
          put :update, params: { id: @portal1.id, product: {portal_attributes: {portal_url: @portal1.portal_url, name: 'Test Portal', sso_enabled: "0"}} }
        end
        @account.remove_instance_variable(:@freshid_enabled) if @account.instance_variable_defined?(:@freshid_enabled)
        @account.freshid_enabled?.should eql(true)
        @agent.reload.freshid_authorization.should_not be_nil
      ensure
        @account.remove_freshid_key
      end

      context "Portal Requester search feature" do

        it 'enable portal requester search feature' do 
          @account.features.portal_requester_search.destroy
          update_params = {"account"=>{"features"=>{"signup_link"=>"1", "google_signin"=>"1", "anonymous_tickets"=>"1", "captcha"=>"0", "open_solutions"=>"1", "auto_suggest_solutions"=>"1", "portal_requester_search"=>"1"}, "permissible_domains"=>""}, "enable_restricted_helpdesk"=>"destroy"}
          put :update_settings, params: update_params
          @account.reset_feature_from_cache_variable
          @account.features_included?(:portal_requester_search).should be_truthy
        end

        it 'disable portal requester search feature' do 
          @account.features.portal_requester_search.create
          update_params = {"account"=>{"features"=>{"signup_link"=>"1", "google_signin"=>"1", "anonymous_tickets"=>"1", "captcha"=>"0", "open_solutions"=>"1", "auto_suggest_solutions"=>"1", "portal_requester_search"=>"0"}, "permissible_domains"=>""}, "enable_restricted_helpdesk"=>"destroy"}
          put :update_settings, params: update_params
          @account.reset_feature_from_cache_variable
          @account.features_included?(:portal_requester_search).should be_falsey
        end

        after(:each) do
          @account.features.reload
        end
      end

  	end

    describe 'PUT #update_settings - Request for Change' do   

      before(:each) do 
        @account.features.request_for_change.create unless @account.features_included?(:request_for_change)
      end

      it 'enable request for change feature' do
        update_params = {"account"=>{"features"=>{"signup_link"=>"1", "google_signin"=>"1", "anonymous_tickets"=>"1", "captcha"=>"0", "open_solutions"=>"1", "auto_suggest_solutions"=>"1", "portal_requester_search"=>"1", "request_for_change"=>"1"}, "account_additional_settings"=>{"change_request_group_ids"=>[10,11]}, "permissible_domains"=>""}, "enable_restricted_helpdesk"=>"destroy"}
        put :update_settings, params: update_params
        @account.features_included?(:request_for_change).should be_truthy
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        account_additional_settings.additional_settings[:change_request_group_ids].should eql ['10','11']
      end

      it 'Do backup change for portal config as well' do
        update_params = {"account" => {"features" => {"signup_link" => "1", "google_signin" => "1", "anonymous_tickets" => "1", "captcha" => "0", "open_solutions" => "1", "auto_suggest_solutions" => "1", "portal_requester_search" => "1", "request_for_change" => "1"}, "account_additional_settings" => {"change_request_group_ids" => [10, 11]}, "permissible_domains" => ""}, "enable_restricted_helpdesk" => "destroy"}
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
        put :update_settings, params: update_params
        @account.features_included?(:request_for_change).should be_truthy
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        account_additional_settings.additional_settings[:change_request_group_ids].should eql %w[10 11]
      end

      it 'disable request for change feature' do
        update_params = {"account"=>{"features"=>{"signup_link"=>"1", "google_signin"=>"1", "anonymous_tickets"=>"1", "captcha"=>"0", "open_solutions"=>"1", "auto_suggest_solutions"=>"1", "portal_requester_search"=>"1", "request_for_change"=>"0"}, "permissible_domains"=>""}, "enable_restricted_helpdesk"=>"destroy"}
        put :update_settings, params: update_params
        Account.current.features_included?(:request_for_change).should be_falsey
        account_additional_settings = Account.current.account_additional_settings_from_cache.reload
        account_additional_settings.additional_settings[:change_request_group_ids].should be_nil
      end

    end

  	describe 'DELETE #destroy' do 	
  		it 'deletes the portal' do 
        name = @portal1.name
  			delete :destroy, params: { id: @portal1.id }
  			@account.portals.find_by(id: @portal1.id).should be nil
  			flash[:notice].should include(name)
  			response.should redirect_to "/itil/portals"
  		end
  	end

    describe 'Custom SSL Service' do

      before(:each) do
        allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_cname_domain).and_return([Fcm::DomainDTO.new(custom_domain: 'rspec.freshservice.com', region: PodConfig['CURRENT_REGION'], cname_domain: 'test.freshservice-dev.com'), 200])
        allow_any_instance_of(Fcm::ApiWrapper).to receive(:get_certificate).and_return([Fcm::GetCertificateResponseDTO.new(certificate_requests: [Fcm::CertificateRequestDTO.new(custom_domain: 'rspec.freshservice.com', cname_domain: 'test.freshservice-dev.com', status: 'IN_PROGRESS', updated_at: Time.zone.now, type: 'CREATE_CERTIFICATE')]), 200])
        allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({status: true})
        allow_any_instance_of(Fcm::ApiWrapper).to receive(:delete_certificate).and_return(true)
        allow_any_instance_of(Fcm::ApiWrapper).to receive(:validate_custom_domain).and_return([nil, 200])
      end

      after(:each) do
        @account.main_portal.update(portal_url: '')
      end

      it 'creates new portal' do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
        url = "#{Faker::Internet.domain_word}.freshservice.com"
        post :create, params: { product: {portal_attributes: change_params(url).merge(sso_params)} }
        expected_portal = @account.portals.find_by(portal_url: url)
        expect(expected_portal).to_not be_nil
        expect(expected_portal.template).to_not be_nil
        expected_domain_mapping = DomainMapping.find_by(account_id: expected_portal.account_id, portal_id: expected_portal.id)
        expect(expected_domain_mapping).to_not be_nil
        flash[:notice] =~ /created/
        response.should redirect_to "/itil/portals"
        @account.portals.find_by(portal_url: url).delete
      end

      it 'updates existing portal with sso and ssl settings' do
        portal = create_itil_portal(@department.id)
        url = "#{Faker::Internet.domain_word}.freshservice.com"
        allow_any_instance_of(ActiveRecord::Validations::UniquenessValidator).to receive(:validate_each).and_return(true)
        put :update, params: { id: portal.id, product: {portal_attributes: {name: 'Test Portal', portal_url: url}} }
        updated_portal = @account.portals.find_by(id: portal.id)
        updated_portal.portal_url.should eql url
        flash[:notice] =~ /updated/
        response.should redirect_to "/itil/portals"
      ensure
        portal&.delete
      end
    end

  it 'updates existing portal with portal name, portal_url, language and preferences' do
    @url = Faker::Internet.domain_name << ".com"
    allow_any_instance_of(ActiveRecord::Validations::UniquenessValidator).to receive(:validate_each).and_return(true)
    put :update, params: { id: @portal1.id, product: {portal_attributes: {portal_url: @url, name: 'Test Portal', language: 'zh-CN', preferences: {'logo_link': '', 'contact_info': '1234'}}}}
    updated_portal = @account.portals.find_by(id: @portal1.id)
    updated_portal.name.should eql 'Test Portal'
    updated_portal.portal_url.should eql @url
    updated_portal.language.should eql 'zh-CN'
    updated_portal.preferences.should eql({'logo_link' => '', 'contact_info' => '1234'})
    flash[:notice] =~ /updated/
    response.should redirect_to '/itil/portals'
  end

  it 'updates coverage for attachments' do
    @url = Faker::Internet.domain_name << ".com"
    attachment_dummy = instance_double(Helpdesk::Attachment, destroy: true)
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    allow_any_instance_of(Portal).to receive(:logo).and_return(attachment_dummy)
    allow_any_instance_of(Portal).to receive(:fav_icon).and_return(attachment_dummy)
    allow_any_instance_of(Portal).to receive(:update).and_return(true)
    put :update, params: { id: @portal1.id, product: {portal_attributes: {fav_icon_attributes: { content:'' }, logo_attributes: { content:'' }, portal_url: @url, name: 'Test Portal', language: 'zh-CN', preferences: {'logo_link': '', 'contact_info': '1234'}}}}
    response.should redirect_to '/itil/portals'
  end

  it 'updates coverage for attachments failure case' do
    @url = Faker::Internet.domain_name << ".com"
    attachment_dummy = instance_double(Helpdesk::Attachment, destroy: true)
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    allow_any_instance_of(Portal).to receive(:logo).and_return(attachment_dummy)
    allow_any_instance_of(Portal).to receive(:fav_icon).and_return(attachment_dummy)
    allow_any_instance_of(Portal).to receive(:update).and_return(true)
    put :update, params: { id: @portal1.id, product: {portal_attributes: {fav_icon_attributes: { content:'test' }, logo_attributes: { content:'test' }, portal_url: @url, name: 'Test Portal', language: 'zh-CN', preferences: {'logo_link': '', 'contact_info': '1234'}}}}
    response.should redirect_to '/itil/portals'
  end

  it 'updates coverage for attachments failure case with empty attributes' do
    @url = Faker::Internet.domain_name << ".com"
    attachment_dummy = instance_double(Helpdesk::Attachment, destroy: true)
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
    allow_any_instance_of(Portal).to receive(:logo).and_return(attachment_dummy)
    allow_any_instance_of(Portal).to receive(:fav_icon).and_return(attachment_dummy)
    allow_any_instance_of(Portal).to receive(:update).and_return(true)
    put :update, params: { id: @portal1.id, product: {portal_attributes: {portal_url: @url, name: 'Test Portal', language: 'zh-CN', logo_delete: 'true', fav_icon_delete: 'true', configs: {request_for_change: '1'}, preferences: {'logo_link': '', 'contact_info': '1234'}}}}
    response.location.should match(%r{/admin/portals})
  end

  it 'updates coverage for attachments failure case with empty attributes' do
    @url = Faker::Internet.domain_name << ".com"
    attachment_dummy = instance_double(Helpdesk::Attachment, destroy: true)
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
    allow_any_instance_of(Portal).to receive(:logo).and_return(attachment_dummy)
    allow_any_instance_of(Portal).to receive(:fav_icon).and_return(attachment_dummy)
    allow_any_instance_of(Portal).to receive(:update).and_return(true)
    put :update, params: { id: @portal1.id, product: {portal_attributes: {fav_icon_attributes: {}, logo_attributes: {}, portal_url: @url, name: 'Test Portal', language: 'zh-CN', configs: {request_for_change: '0'}, preferences: {'logo_link': '', 'contact_info': '1234'}}}}
    response.location.should match(%r{/admin/portals})
  end

  it 'updates existing portal with portal name, portal_url, language and preferences for coverage for freshid' do
    @url = Faker::Internet.domain_name << ".com"
    allow_any_instance_of(Portal).to receive(:preferences).and_return({'logo_link' => '', 'contact_info' => '1234', :freshid_portal => true})
    allow_any_instance_of(Portal).to receive(:ssl_enabled?).and_return(false)
    allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
    allow_any_instance_of(Portal).to receive(:update).and_return(true)
    put :update, params: { id: @portal1.id, product: {portal_attributes: {portal_url: @url, name: 'Test Portal', language: 'zh-CN'}}}
    expect(response.status).to eq(302)
  end

  it 'updates existing portal with portal name, portal_url, language and preferences for coverage for freshid negative case' do
    @url = Faker::Internet.domain_name << ".com"
    allow_any_instance_of(Portal).to receive(:preferences).and_return({'logo_link' => '', 'contact_info' => '1234', :freshid_portal => true})
    allow_any_instance_of(Portal).to receive(:ssl_enabled?).and_return(false)
    allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(false)
    allow_any_instance_of(Portal).to receive(:update).and_return(true)
    put :update, params: { id: @portal1.id, product: {portal_attributes: {portal_url: @url, name: 'Test Portal', language: 'zh-CN', preferences: {'logo_link': '', 'contact_info': '1234', 'freshid_portal': true}}}}
    response.should redirect_to '/itil/portals'
  end

  it 'covers the else case for any random failure' do
    @url = Faker::Internet.domain_name << ".com"
    allow_any_instance_of(Portal).to receive(:update).and_return(false)
    put :update, params: { id: @portal1.id, product: {portal_attributes: {portal_url: @url, name: 'Test Portal', language: 'zh-CN', preferences: {'logo_link': '', 'contact_info': '1234', 'freshid_portal': true}}}}
    response.should render_template 'itil/multiple_portals/edit'
  end

  it 'updates logo attributes' do
    allow_any_instance_of(ActiveRecord::Validations::UniquenessValidator).to receive(:validate_each).and_return(true)
    put :update, params: { id: @portal1.id, product: {portal_attributes: {name:@portal1.name, portal_url:@portal1.portal_url, logo_attributes: {content: "data:image/png;base64,#{Base64.encode64(File.read('spec/fixtures/files/facebook.png'))}"}}}}
    updated_portal = @account.portals.find_by(id: @portal1.id)
    updated_portal.logo.should_not be_nil
    flash[:notice] =~ /updated/
    response.should redirect_to '/itil/portals'
  end

  it 'updates fav icon attributes' do
    allow_any_instance_of(ActiveRecord::Validations::UniquenessValidator).to receive(:validate_each).and_return(true)
    put :update, params: { id: @portal1.id, product: {portal_attributes: {name:@portal1.name, portal_url:@portal1.portal_url, fav_icon_attributes: {content: "data:image/png;base64,#{Base64.encode64(File.read('spec/fixtures/files/favicon.ico'))}"}}}}
    updated_portal = @account.portals.find_by(id: @portal1.id)
    updated_portal.fav_icon.should_not be_nil
    flash[:notice] =~ /updated/
    response.should redirect_to '/itil/portals'
  end

  describe 'When account is in msp mode', account_mode: :msp do
    context 'onboarding progress' do
      before(:each) do
        allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(true)
        allow_any_instance_of(Account).to receive(:personalized_onboarding?).and_return(true)
      end

      context 'when portal is created' do
        it 'should update the onboarding progress data' do
          post :create, params: portal_create_params(nil, { workspaces: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] })
          expect(Config.nuo_progress[:config]['onboarding']).to include({'setup_portal' => true})
        end

        context 'when can_save_progress? is false' do
          before do
            allow(controller).to receive(:can_save_progress?).and_return(false)
          end

          it 'should not update the onboarding progress data' do
            post :create, params: portal_create_params(nil, { workspaces: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] })
            expect(Config.nuo_progress_config).to be_nil
          end
        end
      end

      context 'when portal is updated' do
        let(:portal) { Portal.create!({name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: Faker::Internet.domain_name}) }

        before do
          allow_any_instance_of(Portal).to receive(:update).and_return(true)
        end

        it 'should update the onboarding progress data' do
          put :update, params: portal_update_params(portal.id, nil, { workspaces: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] })
          expect(Config.nuo_progress[:config]['onboarding']).to include({'setup_portal' => true})
        end

        context 'when can_save_progress? is false' do
          before do
            allow(controller).to receive(:can_save_progress?).and_return(false)
          end

          it 'should not update the onboarding progress data' do
            put :update, params: portal_update_params(portal.id, nil, { workspaces: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] })
            expect(Config.nuo_progress_config).to be_nil
          end
        end
      end
    end
  end

  describe 'New MSP Mode' do
    let(:workspace1) { create_workspace(primary: false, state: 3) }
    before(:each) do
      allow(Account).to receive(:current).and_return(@account)
      allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:multi_account_msp_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(true)
    end
    context 'when portal is created without workspace mapping' do
      it 'mandates workspace id' do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
  			url = "#{Faker::Internet.domain_name}.com"
        post :create, params: { product: {portal_attributes: change_params(url).merge(sso_params)} }
        expect(assigns["_validator"].errors[:workspaces]).not_to be_empty
      end
    end
    context 'when portal is created with workspace mapping' do
      it 'passes the validation' do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
  			url = "#{Faker::Internet.domain_name}.com"
        post :create, params: { product: {portal_attributes: change_params(url).merge(sso_params).merge({workspaces: [1, 2]})} }
        expect(assigns["_validator"].errors[:workspaces]).to be_empty
      end
    end
    context 'when the update is valid' do
      it 'updates the portal successfully' do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
        url = "#{Faker::Internet.domain_name}.com"
        department = create_itil_department
        portal = create_itil_portal(department.id)
        allow_any_instance_of(Portal).to receive(:update).and_return(true)
        put :update, params: { id: portal.id, product: {portal_attributes: change_params(url).merge(sso_params).merge({workspaces: [1, 2]})} }
        response.should redirect_to "/itil/portals"
      end
    end
    context 'when workspaces are inactive' do
      it 'returns an error', account_mode: :msp do
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:esm_multiple_portals_itsm?).and_return(false)
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
        url = "#{Faker::Internet.domain_name}.com"
        department = create_itil_department
        portal = create_itil_portal(department.id)
        put :update, params: { id: portal.id, product: {portal_attributes: change_params(url).merge(sso_params).merge({workspaces: [workspace1.display_id]})} }
        expect(assigns["_validator"].errors[:workspaces]).not_to be_empty
      end
    end
    context 'when workspaces are dedicated' do
      it 'returns an error' do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
        allow_any_instance_of(Itil::MultiPortal::Email::Sender).to receive(:call).and_return(true)
        url = "#{Faker::Internet.domain_name}.com"
        allow_any_instance_of(ActiveRecord::Validations::UniquenessValidator).to receive(:validate_each).and_return(true)
        workspace2 = create_workspace(primary: false)
        department = create_itil_department
        portal = create_itil_portal(department.id)
        put :update, params: { id: portal.id, product: {portal_attributes: change_params(url).merge(sso_params).merge({workspaces: [workspace2.display_id]})} }
        department2 = create_itil_department
        portal2 = create_itil_portal(department2.id)
        allow_any_instance_of(Portal::MultiplePortalValidator).to receive(:dedicated_client).and_return(workspace2)
        put :update, params: { id: portal2.id, product: {portal_attributes: change_params(url).merge(sso_params).merge({workspaces: [workspace2.display_id]})} }
        expect(assigns["_validator"].errors[:workspaces]).not_to be_empty
      end
      it 'returns an error on create' do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
        allow_any_instance_of(Itil::MultiPortal::Email::Sender).to receive(:call).and_return(true)
        url = "#{Faker::Internet.domain_name}.com"
        workspace2 = create_workspace(primary: false)
        department = create_itil_department
        portal = create_itil_portal(department.id)
        allow_any_instance_of(ActiveRecord::Validations::UniquenessValidator).to receive(:validate_each).and_return(true)
        put :update, params: { id: portal.id, product: {portal_attributes: change_params(url).merge(sso_params).merge({workspaces: [workspace2.display_id]})} }
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
        url = "#{Faker::Internet.domain_name}.com"
        controller.instance_variable_set('@_validator', nil)
        allow_any_instance_of(Workspace).to receive(:portal).and_return(portal)
        post :create, params: { product: {portal_attributes: change_params(url).merge(sso_params).merge({workspaces: [workspace2.display_id]})} }
      end
    end
    context 'when MSP workspace is required but missing' do
      it 'returns pass if it does not have the MSP Client' do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
        allow_any_instance_of(Itil::MultiPortal::Email::Sender).to receive(:call).and_return(true)
        workspace2 = create_workspace(primary: false, display_id: 4)
        url = "#{Faker::Internet.domain_name}.com"
        department = create_itil_department
        portal = create_itil_portal(department.id)
        allow_any_instance_of(Portal).to receive(:update).and_return(true)
        allow_any_instance_of(ActiveRecord::Validations::UniquenessValidator).to receive(:validate_each).and_return(true)
        put :update, params: { id: portal.id, product: {portal_attributes: change_params(url).merge(sso_params).merge({workspaces: [workspace2.display_id]})} }
        expect(assigns["_validator"].errors[:workspaces]).to be_empty
      end
      it 'returns pass if it has MSP client and the same id is sent in the payload' do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
        allow_any_instance_of(Itil::MultiPortal::Email::Sender).to receive(:call).and_return(true)
        workspace2 = create_workspace(primary: false, display_id: 3)
        url = "#{Faker::Internet.domain_name}.com"
        department = create_itil_department
        portal = create_itil_portal(department.id)
        allow_any_instance_of(Portal).to receive(:msp_client).and_return(workspace2)
        allow_any_instance_of(ActiveRecord::Validations::UniquenessValidator).to receive(:validate_each).and_return(true)
        put :update, params: { id: portal.id, product: {portal_attributes: change_params(url).merge(sso_params).merge({workspaces: [workspace2.display_id]})} }
        expect(assigns["_validator"].errors[:workspaces]).to be_empty
      end
      it 'returns error if id is not sent' do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
        workspace2 = create_workspace(primary: false, display_id: 3)
        url = "#{Faker::Internet.domain_name}.com"
        department = create_itil_department
        portal = create_itil_portal(department.id)
        allow_any_instance_of(Portal).to receive(:msp_client).and_return(workspace2)
        put :update, params: { id: portal.id, product: {portal_attributes: change_params(url).merge(sso_params).merge({workspaces: [5]})} }
        expect(assigns["_validator"].errors[:workspaces]).not_to be_empty
      end
    end
    context 'when MSP portal is deleted' do
      it 'returns error and does not delete portal' do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
        msp_workspace = create_workspace(primary: false, display_id: 3)
        portal = create_itil_portal(nil)
        allow_any_instance_of(Portal).to receive(:msp_client).and_return(msp_workspace)
        delete :destroy, params: { id: portal.id }
        expect(flash[:error]).not_to be_empty
      end
    end
    context 'when Non MSP portal is deleted' do
      it 'deletes portal' do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
        create_workspace(primary: false, display_id: 3)
        portal = create_itil_portal(nil)
        allow_any_instance_of(Portal).to receive(:msp_client).and_return([])
        delete :destroy, params: { id: portal.id }
        expect(flash[:error]).to be_nil
      end
    end
    context 'Coverage Cases' do
      it 'Notification for deleting a portal with workspace' do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
        allow_any_instance_of(ActiveRecord::Validations::UniquenessValidator).to receive(:validate_each).and_return(true)
        # domain_mappings.domain is globally unique; @portal1 (before_all) and other rows use Faker URLs — avoid collisions.
        unique = SecureRandom.hex(8)
        url = "multi-portal-coverage-#{unique}-a.example.invalid"
        workspace2 = create_workspace_with_display_id(false, Faker::Name.name, Workspace::WORKSPACE_GLOBAL_TEMPLATE, 4)
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
        portal = create_itil_portal(nil)
        allow_any_instance_of(Itil::MultiPortal::Email::Notifier).to receive(:call).and_return(true)
        put :update, params: { id: portal.id, product: {portal_attributes: change_params(url).merge(sso_params).merge({workspaces: [workspace2.display_id]})} }
        url_new = "multi-portal-coverage-#{unique}-b.example.invalid"
        put :update, params: { id: portal.id, product: {portal_attributes: change_params(url_new).merge(sso_params).merge({workspaces: [workspace2.display_id]})} }
        delete :destroy, params: { id: portal.id }
        expect(flash[:error]).to be_nil
      end
    end
  end

  describe 'Default Configurations' do
    before(:each) do
      allow(Account).to receive(:current).and_return(@account)
      allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:multi_account_msp_enabled?).and_return(false)
    end
    context 'when multiple_portals erm is disabled' do
      it 'returns empty config values' do
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(false)
        get :new
        multiple_portal = assigns(:multiple_portal)
        expect(multiple_portal.configs).to be_empty
      end
    end
    context 'when multiple_portals erm is enabled - new MSP' do
      it 'loads default config values' do
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(true)
        get :new
        multiple_portal = assigns(:multiple_portal)
        expect(multiple_portal.configs).to eq(Portal::DEFAULT_ATTRIBUTES[:configs])
      end
    end
    context 'when multiple_portals erm is enabled - ITSM mode' do
      it 'loads default config values' do
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(false)
        get :new
        multiple_portal = assigns(:multiple_portal)
        expect(multiple_portal.configs).to include(request_for_change: true)
      end
    end
  end

  describe 'Non MSP Mode' do
    context 'when multiple portal create is called in native mobile mode' do
      it 'returns json' do
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals_itsm).and_return(false)
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(false)
        allow_any_instance_of(Account).to receive(:features_included?).with(:msp_plugin).and_return(false)
        allow_any_instance_of(Account).to receive(:features_included?).with(:multi_account_msp).and_return(false)
        allow(controller).to receive(:esm_edit_flow?).and_return(false)
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
        allow(controller).to receive(:is_native_mobile?).and_return(true)
        expect(controller).to receive(:render).with(json: { requires_feature: false })

  			url = "#{Faker::Internet.domain_name}.com"
        post :create, params: { product: {portal_attributes: change_params(url).merge(sso_params)} }
      end
    end
    context 'when multiple portal create is called in non native mobile mode' do
      it 'renders template' do
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals_itsm).and_return(false)
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(false)
        allow_any_instance_of(Account).to receive(:features_included?).with(:msp_plugin).and_return(false)
        allow_any_instance_of(Account).to receive(:features_included?).with(:multi_account_msp).and_return(false)
        allow(controller).to receive(:esm_edit_flow?).and_return(false)
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
        allow(controller).to receive(:is_native_mobile?).and_return(false)
        expect(controller).to receive(:render).with(template: '/errors/non_covered_feature', formats: [:html], locals: { feature: :msp_plugin })

  			url = "#{Faker::Internet.domain_name}.com"
        post :create, params: { product: {portal_attributes: change_params(url).merge(sso_params)} }
      end
    end
  end

  it 'updates account features' do
    update_params = { 'account' => { 'features' => { 'anonymous_tickets' => '1', 'open_solutions' => '1', 'auto_suggest_solutions' => '1', 'google_signin' => '0',
                                                     'signup_link' => '1', 'captcha' => '1' }, 'permissible_domains' => 'new.com' }, 'enable_restricted_helpdesk' => 'destroy' }
    allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
    put :update_settings, params: update_params
    @account.reload
    @account.reset_feature_from_cache_variable
    @account.features_included?(:anonymous_tickets).should be_truthy
    @account.features_included?(:open_solutions).should be_truthy
    @account.features_included?(:auto_suggest_solutions).should be_truthy
    @account.features_included?(:google_signin).should be_falsey
    @account.features_included?(:signup_link).should be_truthy
    @account.features_included?(:captcha).should be_truthy
  end

  context "when loading categories for new portal/category/settings page" do
    before do
      @archived_workspace = create_workspace_with_display_id
      @archived_workspace.state = Workspace::WORKSPACE_STATE[:archived]
      @archived_workspace.save!(validate: false)
      @archived_category = create_category(workspace_id: @archived_workspace.display_id, name: "Archived Category")
      @active_workspace = create_workspace_with_display_id
      @active_category = create_category(workspace_id: @active_workspace.display_id, name: "Active Category")
    end

    it "excludes categories from archived workspaces in @solution_categories" do
      get :new, params: { format: :json }
      expect(assigns(:solution_categories)).to include(["Active Category", @active_category.id])
      expect(assigns(:solution_categories)).not_to include(["Archived Category", @archived_category.id])
    end
  end

  describe '#update_settings' do
    let(:features) do
      {
        signup_link: '1',
        anonymous_tickets: '1'
      }
    end

    let(:valid_va_params) do
      {
        testing_mode: '1',
        enabled: '0',
        testing_group: {
          users: [1],
          start_date: '2024-01-01T00:00:00Z',
          end_date: '2024-12-31T23:59:59Z'
        }
      }
    end

    before do
      allow(@account).to receive(:va_controlled_rollout_permitted?).and_return(true)
    end

    it 'saves VA config to portal with valid params' do
      update_params = {
        account: {
          virtual_agent: valid_va_params,
          features: features,
          permissible_domains: ''
        },
        enable_restricted_helpdesk: 'destroy'
      }

      put :update_settings, params: update_params
      @account.main_portal_from_cache.reload
      va_config = @account.main_portal_from_cache.va_testing_config

      expect(va_config['testing_mode']).to be_truthy
      expect(va_config['enabled']).to be_falsey
      expect(FreddyConfigs.virtual_agent_portal_enabled?).to eq(false)
    end

    it 'saves VA config to portal with valid params enabled true' do
      update_params = {
        account: {
          virtual_agent: valid_va_params.merge(enabled: '1'),
          features: features,
          permissible_domains: ''
        },
        enable_restricted_helpdesk: 'destroy'
      }

      put :update_settings, params: update_params
      @account.main_portal_from_cache.reload
      va_config = @account.main_portal_from_cache.va_testing_config

      expect(va_config['testing_mode']).to be_truthy
      expect(va_config['enabled']).to be_truthy
      expect(va_config['testing_group']['users']).to eq([1])
      expect(FreddyConfigs.virtual_agent_portal_enabled?).to eq(true)
    end

    it 'processes normally without virtual agent params' do
      update_params = {
        account: {
          features: features,
          permissible_domains: ''
        },
        enable_restricted_helpdesk: 'destroy'
      }

      put :update_settings, params: update_params
      expect(response).to be_successful
    end

    context 'when virtual agent rollout flag disabled' do
      before do
        allow(@account).to receive(:va_controlled_rollout_permitted?).and_return(false)
        @account.main_portal_from_cache.va_testing_config = {}
        @account.main_portal_from_cache.save!
      end

      it 'ignores virtual agent params' do
        update_params = {
          account: {
            virtual_agent: valid_va_params,
            features: features,
            permissible_domains: ''
          },
          enable_restricted_helpdesk: 'destroy'
        }

        expect do
          put :update_settings, params: update_params
        end.not_to change { @account.main_portal_from_cache.reload.va_testing_config }

        expect(response).to be_successful
        expect(FreddyConfigs.virtual_agent_portal_enabled?).to eq(false)
      end
    end

    describe 'PUT #update virtual agent config' do
      before(:each) do
        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:mee_multiple_portals_erm?).and_return(true)
        allow_any_instance_of(ActiveRecord::Validations::UniquenessValidator).to receive(:validate_each).and_return(true)
        @initial_va_config = { 'enabled' => false }
      end

      it 'processes VA config when rollout permitted and config present with enabled=true' do
        allow(@account).to receive(:va_controlled_rollout_permitted?).and_return(true)
        config = { 'enabled' => true, 'testing_mode' => true, 'testing_group' => { 'users' => [1] } }
        put :update, params: {
          id: @portal1.id,
          product: {
            portal_attributes: {
              name: @portal1.name,
              portal_url: @portal1.portal_url,
              configs: { 'virtual_agent' => config }
            }
          }
        }

        updated_portal = @account.portals.find_by(id: @portal1.id)
        expect(updated_portal.va_testing_config).to include("enabled" => true, "testing_mode" => true)
        expect(updated_portal.va_testing_config["testing_group"]).to include("users" => [1], "start_date" => be_present, "end_date" => nil)
        expect(FreddyConfigs.virtual_agent_portal_enabled?).to eq(true)
      end

      it 'processes VA config when rollout permitted and config present with enabled=false' do
        allow(@account).to receive(:va_controlled_rollout_permitted?).and_return(true)

        config = { 'enabled' => false, 'testing_mode' => true }
        put :update, params: {
          id: @portal1.id,
          product: {
            portal_attributes: {
              name: @portal1.name,
              portal_url: @portal1.portal_url,
              configs: { 'virtual_agent' => config }
            }
          }
        }

        updated_portal = @account.portals.find_by(id: @portal1.id)
        expect(updated_portal.va_testing_config).to include('enabled' => false)
        expect(updated_portal.va_testing_config).to include('testing_mode' => true)
        expect(FreddyConfigs.virtual_agent_portal_enabled?).to eq(false)
      end

      it 'skips VA processing when rollout not permitted' do
        allow(@account).to receive(:va_controlled_rollout_permitted?).and_return(false)

        put :update, params: {
          id: @portal1.id,
          product: {
            portal_attributes: {
              name: @portal1.name,
              portal_url: @portal1.portal_url,
              configs: { 'virtual_agent' => { 'enabled' => true } }
            }
          }
        }

        updated_portal = @account.portals.find_by(id: @portal1.id)
        expect(updated_portal.va_testing_config).to eq({})
        expect(FreddyConfigs.virtual_agent_portal_enabled?).to eq(false)
      end
    end

    describe 'GET #launch_to_everyone' do
      let(:portal) { @account.main_portal_from_cache }
      let(:va_testing_config) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: {
            users: [1],
            start_date: '2024-01-01T00:00:00Z',
            end_date: '2024-12-31T23:59:59Z'
          }
        }
      end

      before do
        allow_any_instance_of(Account).to receive(:virtual_agent_portal_enabled?).and_return(true)
        portal.va_testing_config = va_testing_config
        portal.save!
        portal.reload
      end

      context 'when user has permission' do
        it 'launches virtual agent to everyone by disabling testing mode' do
          expect_any_instance_of(ServiceBot::VaTestingConfig).to receive(:call).and_call_original
          get :launch_to_everyone, params: { id: portal.id }
          expect(response).to have_http_status(:success)
          json_response = JSON.parse(response.body)
          expect(json_response['success']).to be_truthy
          expect(json_response['va_testing_config']['testing_mode']).to be_falsey
        end

        it 'updates portal va_testing_config' do
          get :launch_to_everyone, params: { id: portal.id }
          portal.reload
          expect(portal.va_testing_config['testing_mode']).to be_falsey
          expect(portal.va_testing_config['enabled']).to be_truthy
        end

        it 'calls build_va_testing_config method' do
          expect(controller).to receive(:build_va_testing_config).and_call_original
          get :launch_to_everyone, params: { id: portal.id }
          expect(response).to have_http_status(:success)
        end

        it 'saves the portal after updating config' do
          expect_any_instance_of(Portal).to receive(:save!).and_call_original
          get :launch_to_everyone, params: { id: portal.id }
          expect(response).to have_http_status(:success)
        end
      end

      context 'when user does not have permission' do
        before do
          allow_any_instance_of(Account).to receive(:virtual_agent_portal_enabled?).and_return(false)
        end

        it 'returns unauthorized error' do
          get :launch_to_everyone, params: { id: portal.id }
          expect(response).to have_http_status(:forbidden)
          json_response = JSON.parse(response.body)
          expect(json_response['error']).to eq('Unauthorized')
        end

        it 'does not update portal config' do
          original_config = portal.va_testing_config.dup
          get :launch_to_everyone, params: { id: portal.id }
          portal.reload
          expect(portal.va_testing_config).to eq(original_config)
        end
      end

      context 'when va_controlled_rollout feature is disabled' do
        before do
          allow_any_instance_of(Account).to receive(:virtual_agent_portal_enabled?).and_return(false)
        end

        it 'blocks access with forbidden status' do
          get :launch_to_everyone, params: { id: portal.id }
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when portal has no existing va_testing_config' do
        before do
          portal.va_testing_config = {}
          portal.save!
          portal.reload
        end

        it 'initializes config with testing_mode false' do
          allow_any_instance_of(ServiceBot::VaTestingConfig).to receive(:call).and_return({ testing_mode: false, enabled: false })
          get :launch_to_everyone, params: { id: portal.id }
          expect(response).to have_http_status(:success)
          json_response = JSON.parse(response.body)
          expect(json_response['va_testing_config']['testing_mode']).to be_falsey
        end
      end

    end

    describe '#check_va_permission' do
      context 'when permission check passes' do
        before do
          allow_any_instance_of(Account).to receive(:virtual_agent_portal_enabled?).and_return(true)
        end

        it 'allows the request to proceed' do
          get :launch_to_everyone, params: { id: @account.main_portal_from_cache.id }
          expect(response).to have_http_status(:success)
        end
      end

      context 'when permission check fails' do
        before do
          allow_any_instance_of(Account).to receive(:virtual_agent_portal_enabled?).and_return(false)
          User.first.make_current
        end

        it 'renders forbidden error' do
          get :launch_to_everyone, params: { id: @portal1.id }
          expect(response).to have_http_status(:forbidden)
          json_response = JSON.parse(response.body)
          expect(json_response['error']).to eq('Unauthorized')
        end
      end
    end
  end

  def portal_create_params(domain_name = Faker::Internet.domain_name, additional_params = {})
    {
      product: {
        portal_attributes: change_params(domain_name).merge(sso_params).merge(additional_params)
      }
    }
  end

  def portal_update_params(portal_id, domain_name = Faker::Internet.domain_name, additional_params = {})
    {
      id: portal_id,
      product: {
        portal_attributes: change_params(domain_name).merge(sso_params).merge(additional_params)
      }
    }
  end

    def change_params(url)
      {
        :portal_url => url,
        :name => "#{Faker::Lorem.words(number: 1).join}", 
        :solution_category_id => @account.solution_categories.map(&:id),
        :preferences =>{},
        :department_id => @department.id,
        :language => "en"
      }
    end

    def sso_params
      { 
        ssl_enabled: "1", sso_enabled: "1", sso_options: { 
          sso_type: "2", login_url: "https://freshservice-dev.onelogin.com/trust/saml2/http-post/sso/609230", 
          logout_url: "", cert_fingerprint: "52:75:2F:43:B3:8B:39:30:3E:D2:16:E0:1D:25:97:F4:AA:46:59:D6"
        }
      }
    end

    def enable_sso(portal)
      portal.update_column(:sso_enabled, "1")
      portal.update_column(:sso_options, '{
        "sso_type":"2", "login_url":"https://freshservice-dev.onelogin.com/trust/saml2/http-post/sso/609230",
        "logout_url": "", "cert_fingerprint":"52:75:2F:43:B3:8B:39:30:3E:D2:16:E0:1D:25:97:F4:AA:46:59:D6"
      }')
    end

    def disable_sso(portal)
      portal.update_column(:sso_enabled, "0")
      portal.update_column(:sso_options, nil)
    end
 end
