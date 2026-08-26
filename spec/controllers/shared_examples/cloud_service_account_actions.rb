shared_examples_for :CloudServiceAccountActions do

  before do
    @account.features.saas_app_management.create
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
  end

  before(:each) do
    login_admin
    @account.cloud_services.delete_all
    stub_request(:post, "#{ORCHESTRATOR_CONFIG[:api_domain]}/api/v2/application/registration").
      with(
        headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'Flint-Secret-Key' => ORCHESTRATOR_CONFIG[:token],
          'User-Agent' => 'Freshdesk'
      }).
      to_return(status: 200, body: "", headers: {})
  end

  describe '#index' do
    it 'should go to new form page if no cloud service account present' do
      get :index
      response.should redirect_to "/integrations/#{app_name}_accounts/new?first=true"
    end

    it 'should render index page if atlease one cloud service account present' do
      cloud_service_account = FactoryBot.create("#{app_name}_account".to_sym)
      get :index
      expect(response).to be_successful
      response.should render_template 'integrations/saas_discovery/index'
      response.body.should =~ /#{cloud_service_account.name}/
    end

    it 'should render access denied page if no saas_app_management feature enabled' do
      @account.reload
      @account.features.saas_app_management.destroy
      get :index
      expect(response).to be_successful
      response.should render_template 'integrations/saas_discovery/index'
      response.should render_template 'integrations/saas_discovery/_access_denied'
      response.body.should =~ /#{I18n.t('integrations.saas_common.access_denied.content')}/
      response.body.should =~ /#{I18n.t('integrations.saas_common.access_denied.header')}/
      @account.reload
      @account.features.saas_app_management.create
    end
  end

  describe '#new' do
    it 'should open up a new form for the integration' do
      get :new
      expect(response).to be_successful
      response.should render_template 'integrations/saas_discovery/new'
      response.should render_template "integrations/saas_discovery/#{app_name}/_fields"
    end
  end

  describe '#edit' do
    it 'should open up a form filled with configured integration credentials' do
      cloud_service_account = FactoryBot.create("#{app_name}_account".to_sym)
      get :edit, params: { id: cloud_service_account.id }
      expect(response).to be_successful
      response.should render_template 'integrations/saas_discovery/edit'
      response.should render_template 'integrations/saas_discovery/_form'
      configuration_params.each do |label, value|
        response.body =~ /#{value}/
      end
      last_sync_date = formated_date(cloud_service_account.last_audit_time,{:include_year => true})
      response.body =~ /#{last_sync_date}/
    end
  end

  describe '#create' do
    it 'should accept config params and create a cloud service account' do
      config_name = "Test #{app_name} integration - #{Time.now.to_f}"
      post :create, params: { :"integrations_#{app_name}_account" => { name: config_name }.merge(configuration_params) }
      response.should redirect_to action: :index
      request.flash[:notice].should =~ /#{I18n.t('integrations.saas_common.create.success')}/
      new_cloud_service_account = @account.send("#{app_name}_accounts").find_by(name: config_name)
      new_cloud_service_account.should_not be_nil
    end

    it 'should render new form page if create failed' do
      allow_any_instance_of(model_klass).to receive(:save!).and_throw(Exception)
      config_name = "Test #{app_name} integration - #{Time.now.to_f}"
      post :create, params: { :"integrations_#{app_name}_account" => { name: config_name }.merge(configuration_params) }
      response.should render_template 'integrations/saas_discovery/new'
      request.flash[:notice].should =~ /#{I18n.t('integrations.saas_common.create.error')}/
    end
  end

  describe '#update' do
    it 'should update the cloud service account configuration' do
      old_cloud_service_account = FactoryBot.create("#{app_name}_account".to_sym, configuration_params)
      put :update, params: { id: old_cloud_service_account.id, :"integrations_#{app_name}_account" => { name: "#{old_cloud_service_account.name} - #{Time.now.to_f}" } }
      response.should redirect_to action: :index
      request.flash[:notice].should =~ /#{I18n.t('integrations.saas_common.update.success')}/
    end

    it 'should render edit page if cloud service account update failed' do
      old_cloud_service_account = FactoryBot.create("#{app_name}_account".to_sym, configuration_params)
      allow_any_instance_of(model_klass).to receive(:update).and_return(false)
      put :update, params: { id: old_cloud_service_account.id, :"integrations_#{app_name}_account" => { name: "#{old_cloud_service_account.name} - #{Time.now.to_f}" } }
      response.should render_template 'integrations/saas_discovery/edit'
      request.flash[:notice].should =~ /#{I18n.t('integrations.saas_common.update.error')}/
    end

    it 'should set failed/unknown status if update action failed to share cloud service account config to orchestrator' do
      old_cloud_service_account = FactoryBot.create("#{app_name}_account".to_sym, configuration_params)
      stub_request(:post, "#{ORCHESTRATOR_CONFIG[:api_domain]}/api/v2/application/registration").
        with(
          headers: {
            'Accept' => 'application/json',
            'Content-Type' => 'application/json',
            'Flint-Secret-Key' => ORCHESTRATOR_CONFIG[:token],
            'User-Agent' => 'Freshdesk'
        }).
        to_return(status: 401, body: "", headers: {})
      put :update, params: { id: old_cloud_service_account.id, :"integrations_#{app_name}_account" => { name: "#{old_cloud_service_account.name} - #{Time.now.to_f}" }}
      response.should redirect_to action: :index
      request.flash[:notice].should =~ /#{I18n.t('integrations.saas_common.update.success')}/
      old_cloud_service_account.reload
      expect(old_cloud_service_account.status).to be_eql 'failed'
      expect(old_cloud_service_account.status_code).to be_eql status_constant.key('unknown')
    end
  end

  describe '#destroy' do
    it 'should delete the cloud service account configuration through a JSON request' do
      old_cloud_service_account = FactoryBot.create("#{app_name}_account".to_sym, configuration_params)
      delete :destroy, :format => 'json', params: { :id => old_cloud_service_account.id }
      expect(response).to be_successful
      expect(JSON.parse(response.body)["status"]).to be true
    end

    it 'should throw error while deleting the cloud service account configuration through a JSON request if deletion failed' do
      old_cloud_service_account = FactoryBot.create("#{app_name}_account".to_sym, configuration_params)
      allow_any_instance_of(model_klass).to receive(:destroy!).and_throw(Exception)
      delete :destroy, :format => 'json', params: { :id => old_cloud_service_account.id }
      expect(response).to be_successful
      json_response = JSON.parse(response.body)
      expect(json_response["status"]).to be false
      expect(json_response["errors"]).to be_eql I18n.t('integrations.saas_common.delete.failure')
    end
  end

  describe '#update_status' do
    before_all do
      config = Psych.load_file("#{Rails.root}/config/service_configs.yml")[Rails.env].deep_symbolize_keys!
      @service_configs = config[:service_configs]
    end

    before(:each) do
      issuer = "orchestrator".to_sym
      exp = (Time.now + 5.minutes).to_i # setting 5 minute expiry for the token
      orchestrator_service_auth_token = JWT.encode({iss: issuer, exp: exp}, @service_configs[issuer], algorithm = 'HS256')
      request.headers["Authorization"] = "Token #{orchestrator_service_auth_token}"
    end

    it 'should update the scan status of the cloud service configuration' do
      old_cloud_service_account = nil
      Timecop.freeze(Time.zone.now  - 1.day) do
        old_cloud_service_account = FactoryBot.create("#{app_name}_account".to_sym, configuration_params)
      end
      old_sync_time = old_cloud_service_account.last_audit_time
      put :update_status, params: { id: old_cloud_service_account.id, status: status_constant.key('success') }
      expect(response).to be_successful
      expect(JSON.parse(response.body)["status"]).to be true
      old_cloud_service_account.reload
      expect(old_cloud_service_account.status_code).to be_eql status_constant.key('success')
      expect(old_cloud_service_account.status).to be_eql 'success'
      expect(old_cloud_service_account.last_audit_time).to be > old_sync_time
    end

    it 'should render error JSON if no cloud service account matched for the given ID' do
      put :update_status, params: { id: -1, status: status_constant.key('success') }
      expect(response.status).to be_eql 404
    end

    it 'should render error JSON if scan status update failed' do
      old_cloud_service_account = FactoryBot.create("#{app_name}_account".to_sym, configuration_params)
      allow_any_instance_of(model_klass).to receive(:save!).and_throw(Exception)
      put :update_status, params: { id: old_cloud_service_account.id, status: status_constant.key('success') }
      expect(response.status).to be_eql 400
      expect(JSON.parse(response.body)).to be_eql ({ 'status' => false, 'error' => 'Unable to update the app status' })
    end

    it 'should set unknown status if the given status is not in the list' do
      old_cloud_service_account = nil
      Timecop.freeze(Time.zone.now  - 1.day) do
        old_cloud_service_account = FactoryBot.create("#{app_name}_account".to_sym, configuration_params)
      end
      old_sync_time = old_cloud_service_account.last_audit_time
      put :update_status, params: { id: old_cloud_service_account.id, status: 1000 }
      expect(response).to be_successful
      expect(JSON.parse(response.body)["status"]).to be true
      old_cloud_service_account.reload
      expect(old_cloud_service_account.status_code).to be_eql status_constant.key('unknown')
      expect(old_cloud_service_account.status).to be_eql 'failed'
      expect(old_cloud_service_account.last_audit_time).to be > old_sync_time
    end

    it 'should render access denied JSON if no JWT service auth token passed' do
      request.headers["Authorization"] = ""
      old_cloud_service_account = FactoryBot.create("#{app_name}_account".to_sym, configuration_params)
      put :update_status, params: { id: old_cloud_service_account.id, status: status_constant.key('success') }
      expect(response.status).to be_eql 401
      expect(JSON.parse(response.body)).to be_eql ({ 'access_denied' => true })
    end

    it 'should render access denied JSON if invalid JWT service auth token passed' do
      request.headers["Authorization"] = request.headers["Authorization"] + "_INVALID"
      old_cloud_service_account = FactoryBot.create("#{app_name}_account".to_sym, configuration_params)
      put :update_status, params: { id: old_cloud_service_account.id, status: status_constant.key('success') }
      expect(response.status).to be_eql 401
      expect(JSON.parse(response.body)).to be_eql ({ 'access_denied' => true })
    end
  end
end
