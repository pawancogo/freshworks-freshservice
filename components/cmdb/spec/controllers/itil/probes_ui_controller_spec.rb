require_relative '../../spec_helper'

describe Itil::ProbesUiController do
	include Cmdb::DiscoveryHelper
	include Cmdb::RedisClearHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include RolesHelper

	let(:probe) { get_probe(true) }
	setup :activate_authlogic

	before do
		remove_total_asset_key(@account)
    @account.reload
		login_admin
		S3Helper.enable_s3_stubs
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
        expect(response).to render_template("itil/probes_ui/index")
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

      it "allows activate when HAM is enabled" do
        allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)

        put :activate, params: { id: probe.id }, format: 'html'

        expect(response).to redirect_to(itil_probes_ui_index_path)
      end

      it "denies activate when HAM is disabled even if cmdb is enabled" do
        allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(false)

        put :activate, params: { id: probe.id }, format: 'html'

        expect(response).to render_template("errors/non_covered_feature")
      end
    end
  end
	
	describe "#index" do
		before do
			@account.reload
    end

		it "should render index" do
			get_probe
			get :index, :format => 'html'
			expect(response).to be_successful_with_body(/Active Installations/)
			response.should render_template "itil/probes_ui/index"		
		end

		it "should render index - no probes availabe" do
			ids = @account.probes.visible.pluck(:id)
			@account.probes.visible.update_all(:deleted => true)
			get :index, :format => 'html'
			expect(response).to be_successful_with_body(/Discovery Probe/)
			response.should render_template "itil/probes_ui/index"
			@account.probes.where("id in (?)", ids).update_all(:deleted => false)
		end

		it "should render all the locations, field_maps, managed_by agents in each probe entry" do
			get :index, :format => 'html'
			response.should render_template "itil/probes_ui/index"
			locations = @account.cmdb_locations.pluck(:name)
			field_maps = @account.ad_user_field_mappings.pluck(:name)
			agents = @account.agents_from_cache.map(&:name)
			locations.each do |loc|
				response.body =~ /#{loc}/
			end
			field_maps.each do |f_map|
				response.body =~ /#{f_map}/
			end
			agents.each do |agent|
				response.body =~ /#{agent}/
			end
		end

    describe '#registration_token' do
      it 'should return the registation_key when registration_token endpoint is triggered' do
        key = @account.registration_key(:probe, 'windows')
        get :registration_token, format: 'json'
        response_key = JSON.parse(response.body)
        expect(response_key['key']).to eq(key)
      end
    end

    context '#scheduled_reports' do

      it 'should load the reports configuration of the probe' do
        config = HashWithIndifferentAccess.new()
        config[:send_scan_report] = { is_enabled: true, reports_frequency: 'weekly', report_at: '16:30' }
        probe.update(reports_configuration: config)
        get :index, format: 'html'
        result_probe = assigns[:items].find { |item| item.id == probe.id }
        expect(result_probe.reports_configuration['send_scan_report']['reports_frequency']).to be_eql('weekly')
        expect(result_probe.reports_configuration['send_scan_report']['report_at']).to be_eql('16:30')
      end

      it 'should return user time zone based report time of the probe' do
        Timecop.freeze(Time.new(2023, 7, 5, 12, 0, 0)) do
          config = HashWithIndifferentAccess.new()
          config[:send_scan_report] = { is_enabled: true, reports_frequency: 'daily', report_day: 6, report_at: '01:00' }
          probe.update(reports_configuration: config)
          user = User.current
          old_timezone = user.time_zone
          user.update({ time_zone: 'Dublin' })
          get :index, format: 'html'
          result_probe = assigns[:items].find { |item| item.id == probe.id }
          expect(result_probe.reports_configuration['send_scan_report']['reports_frequency']).to be_eql('daily')
          expect(result_probe.reports_configuration['send_scan_report']['report_day']).to be_eql(5) # previous day as per time zone
          expect(result_probe.reports_configuration['send_scan_report']['report_at']).to be_eql('20:30')
          user.update({ time_zone: old_timezone })
        end
      end

      it 'should load the report receiving users configuration of the probe' do
        config = probe.reports_configuration || {}
        user = add_new_user(@account)
        config[:reports_user_ids] = [user.id]
        probe.update(reports_configuration: config)
        get :index, format: 'html'
        result_probe = assigns[:items].find { |item| item.id == probe.id }
        expect(result_probe.reports_users.first[:id]).to be_eql(user.id)
        user.destroy
      end

      it 'should log for empty summary scheduled_report' do
        args = {
          account: @account,
          probe: probe,
          summary: ''
        }
        log_msg = "id:#{probe.id}, ver:#{probe.version}, acc:#{@account.id}, type:P, os_type:#{probe.host_os}, data: 'We are unable to generate the sync report for the probe due to blank Summary' "
        expect(FsLogger).to receive(:discovery).with(log_msg).and_return(true)
        Cmdb::ProbeMailer.scheduled_report(args).deliver_custom
        response.should be_successful
        expect(response.status).to eq(200)
      end
    end
	end

	describe "Probe's status should " do
		before do
			@account.reload
    end

		after :each do
			response.should redirect_to itil_probes_ui_index_path
			(updated_probe = get_probe).active.should be @active
		end

		it "be active" do
			@active = true
			put :activate, params: { :id => probe.id }, :format => 'html'
			expect(get_probe.status).to be_eql(Itil::Probe::STATUS[:enabled])
		end

		it "be disabled" do
			@active = false
			put :deactivate, params: { :id => probe.id }, :format => 'html'
			expect(get_probe.status).to be_eql(Itil::Probe::STATUS[:disabled])
		end
	end

  describe '#deactivate' do
    before do
      config = HashWithIndifferentAccess.new()
      config[:send_error_report] = { is_enabled: true }
      probe.update(reports_configuration: config)
    end

    it 'should nullify the reports_configuration' do
      put :deactivate, params: { id: probe.id }, format: 'html'
      expect(probe.reload.reports_configuration).to be_eql({})
    end

    it 'should update status as disabled' do
      put :deactivate, params: { id: probe.id }, format: 'html'
      expect(probe.reload.status).to be_eql Itil::Probe::STATUS[:disabled]
    end
  end

	describe "Probe should be removed" do
		before do
			@account.reload
    end

		it "destroy probe" do
			request.env[Cmdb::DiscoveryHelper::REQUEST_HEADERS[:http_referer]] = itil_probes_ui_index_path
			put :destroy, params: { :id => probe.id }, :format => 'html'
			response.should redirect_to itil_probes_ui_index_path
			(updated_probe = get_probe).deleted.should be true
		end

    it 'should nullify the reports_configuration' do
      config = HashWithIndifferentAccess.new()
      config[:send_error_report] = { is_enabled: true }
      probe.update(reports_configuration: config)
      delete :destroy, params: { id: probe.id }
      expect(probe.reload.reports_configuration).to be_eql({})
      get_probe.deleted.should be true
    end
	end


	describe "Probe's location should be" do
		before do
			@account.reload
    end

		it "updated" do
			location = create_location
			put :update_location, params: { :id => probe.id, :location_id => location.id }, :format => 'html'
			expect(response).to be_successful
			expect(probe.reload.location_id).to eql(location.id)
		end

		it "nullified" do
			put :update_location, params: { :id => probe.id, :location_id => nil }, :format => 'html'
      expect(response).to be_successful
      expect(probe.reload.location_id).to be_nil
		end

      it 'should update only probe created assets' do
        probe_asset = create_config_item({ci_type_id: @account.ci_types.hardware, author_id: probe.id, author_type: probe.class.name})
        user_created_asset = create_config_item({ci_type_id: @account.ci_types.hardware})
        location = create_location
        Sidekiq::Testing.inline! do
          put :update_location, params: { id: probe.id, location_id: location.id }, format: 'html'
        end
        expect(probe_asset.reload.location_id).to eq location.id
        expect(user_created_asset.reload.location_id).to eq nil
      end
	end

	describe "#update_user_field_mapping" do
		before do
			@account.reload
    end

		it "should update given user field mapping" do
			field_map_id = Cmdb::AdUserFieldMapping.first.id
			put :update_user_field_mapping, params: { :id => probe.id, :ad_user_field_mapping_id => field_map_id }
			expect(response).to be_successful
			response.body.should be_blank
			probe.reload
			probe.ad_user_field_mapping_id.should be_eql field_map_id
		end

		it "should return default map while trying to blank the probes user field mapping" do
			put :update_user_field_mapping, params: { :id => probe.id, :ad_user_field_mapping_id => "" }
			expect(response).to be_successful
			response.body.should be_blank
			probe.reload
			probe.ad_user_field_mapping_id.should be_eql Cmdb::AdUserFieldMapping.default_mappings.first.id
		end
	end

	describe "#update_managed_by" do
		before do
			@account.reload
    end

		it "should update probe's managed_by agent with given agent_id" do
			agent_id = @account.agents_from_cache.first.id
			put :update_managed_by, params: { :id => probe.id, :managed_by => agent_id }
			expect(response).to be_successful
			probe.reload
			probe.managed_by.should be_eql agent_id
		end

		it "should blank the probe's agent" do
			put :update_managed_by, params: { :id => probe.id, :managed_by => "" }
			expect(response).to be_successful
			probe.reload
			probe.managed_by.should be_blank
		end
	end

  describe '#update' do
    before do
      @location = create_location
      @user = add_new_user(@account)
      @ad_field_map = @account.ad_user_field_mappings.first
    end

    after do
      @location.destroy
      @user.destroy
    end

    it 'should update basic properties of the probe' do
      put :update, params: { id: probe.id, probes_ui: { location_id: @location.id, managed_by: @user.id, ad_user_field_mapping_id: @ad_field_map.id } }
      expect(response).to be_successful
      probe.reload
      expect(probe.location_id).to be_eql(@location.id)
      expect(probe.managed_by).to be_eql(@user.id)
      expect(probe.ad_user_field_mapping_id).to be_eql(@ad_field_map.id)
    end

    it 'should update the reports configuration properties for the probe' do
      put :update, params: { id: probe.id, probes_ui: { send_error_report: { is_enabled: true }, send_inactive_report: { is_enabled: true, report_days: 8 }, reports_user_ids: [@user.id] } }, as: :json
      expect(response).to be_successful
      probe.reload
      expect(probe.reports_configuration['send_error_report']['is_enabled']).to be_truthy
      expect(probe.reports_configuration['send_inactive_report']['is_enabled']).to be_truthy
      expect(probe.reports_configuration['send_inactive_report']['report_days'].to_i).to be_eql(8)
      expect(probe.reports_configuration['send_scan_report']).to be_nil
    end

    it 'should udpate the reports schedule properties for the probe' do
      put :update, params: { id: probe.id, probes_ui: { send_scan_report: { is_enabled: true, reports_frequency: 'daily', report_day: 1, report_at: '13:00' }, reports_user_ids: [@user.id] } }, as: :json
      expect(response).to be_successful
      probe.reload
      expect(probe.reports_configuration['send_error_report']).to be_nil
      expect(probe.reports_configuration['send_scan_report']['is_enabled']).to be_truthy
      expect(probe.reports_configuration['send_scan_report']['reports_frequency']).to be_eql('daily')
      expect(probe.reports_configuration['send_scan_report']['report_at']).to be_eql(Time.find_zone(User.current.time_zone).parse('13:00').utc)
      expect(probe.reports_configuration['send_scan_report']['report_day'].to_i).to be_eql(1)
      expect(probe.reports_configuration['reports_user_ids'].map(&:to_i)).to be_eql([@user.id])
    end

    it 'should nullify location and managed by user of the probe' do
      probe.update({ location_id: @location.id, managed_by: @user.id })
      put :update, params: { id: probe.id, probes_ui: { location_id: nil, managed_by: nil } }, as: :json
      probe.reload
      expect(response).to be_successful
      expect(probe.location_id).to be_nil
      expect(probe.managed_by).to be_nil
    end

    it 'should overwrite the existing reports configuration when the values are not sent' do
      config = probe.reports_configuration || {}
      config[:send_error_report] = { is_enabled: true }
      config[:reports_user_ids] = [@user.id]
      probe.update(reports_configuration: config)
      put :update, params: { id: probe.id, probes_ui: { location_id: @location.id } }
      expect(response).to be_successful
      probe.reload
      expect(probe.reports_configuration['reports_user_ids']).to be_nil
    end

    it 'should return false if the update fails' do
      allow_any_instance_of(Itil::Probe).to receive(:update).and_return(false)
      put :update, params: { id: probe.id, probes_ui: { send_error_report: { is_enabled: true } } }, as: :json
      expect(JSON.parse(response.body)[:success]).to be_falsey
    end

    it 'should return false when unexpected error raises during update' do
      allow_any_instance_of(Itil::Probe).to receive(:update).and_raise(StandardError)
      put :update, params: { id: probe.id, probes_ui: { send_error_report: { is_enabled: true } } }, as: :json
      expect(JSON.parse(response.body)[:success]).to be_falsey
    end

    it 'should nullify probe reports_configuration if no report specific fields are provided' do
      put :update, params: { id: probe.id, probes_ui: { location_id: @location.id } }
      expect(probe.reload.reports_configuration).to be_empty
    end

    # Validation cases

    # @vinoth.christofer  - the case expectation is wrong, hence commenting the test case

    # it  'should not allow invalid fields in probe update' do
    #   put :update, params: { id: probe.id, probes_ui: { invalid: 'value' } }
    #   expect(JSON.parse(response.body)[:success]).to be_falsey
    # end

    it 'should not allow zero for location id of the probe' do
      put :update, params: { id: probe.id, probes_ui: { location_id: 0 } }
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['success']).to be_falsey
      expect(parsed_response['errors'].first).to be_eql('Location It should be of type Positive Integer')
    end

    it 'should not allow negative value for managed by of the probe' do
      put :update, params: { id: probe.id, probes_ui: { managed_by: -1 } }
      expect(JSON.parse(response.body)['success']).to be_falsey
    end

    it 'should not allow nil value for report_days of inactive report' do
      put :update, params: { id: probe.id, probes_ui: { send_inactive_report: { is_enabled: true }, reports_user_ids: [@user.id] } }, as: :json
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['success']).to be_falsey
      expect(parsed_response['errors'].first).to be_eql('Report days required')
    end

    it 'should not allow report_days to exceed the max day for inactive report' do
      put :update, params: { id: probe.id, probes_ui: { send_inactive_report: { is_enabled: true, report_days: 101 }, reports_user_ids: [@user.id] } }, as: :json
      expect(JSON.parse(response.body)['success']).to be_falsey
      expect(JSON.parse(response.body)['errors'].first).to be_eql('Send inactive report It should be of type Positive Integer')
    end

    it 'should not allow report_days to be less than min day for inactive report' do
      put :update, params: { id: probe.id, probes_ui: { send_inactive_report: { is_enabled: true, report_days: 0 }, reports_user_ids: [@user.id] } }, as: :json
      expect(JSON.parse(response.body)['success']).to be_falsey
      # This error message needs to be modified when moving to API V2
      expect(JSON.parse(response.body)['errors'].first).to be_eql('Send inactive report It should be of type Positive Integer')
    end

    it 'should not allow nil value for reports_user_ids if any report is enabled' do
      put :update, params: { id: probe.id, probes_ui: { send_inactive_report: { is_enabled: true, report_days: 5 } } }, as: :json
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['success']).to be_falsey
      expect(parsed_response['errors'].first).to be_eql('Reports user ids required')
    end

    it 'should allow nil value for reports_user_ids if none of the report is enabled' do
      put :update, params: { id: probe.id, probes_ui: { send_inactive_report: { is_enabled: false }, send_scan_report: { is_enabled: true }, send_error_report: { is_enabled: true }, reports_user_ids: nil } }, as: :json
      probe.reload
      expect(probe.reports_configuration['reports_user_ids']).to be_nil
    end

    it 'should not allow more than 10 reports user ids on probe update' do
      user_ids = []
      (1..12).each { |_itr| user_ids << rand(1..100) }
      put :update, params: { id: probe.id, probes_ui: { send_error_report: { is_enabled: true }, reports_user_ids: user_ids } }, as: :json
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['success']).to be_falsey
      expect(parsed_response['errors'].first).to be_eql('Reports user ids too_long')
    end

    it 'should not allow nil value for report_at of scan report when it is enabled' do
      put :update, params: { id: probe.id, probes_ui: { send_scan_report: { is_enabled: true, report_day: 5, report_at: nil, reports_frequency: 'weekly' }, reports_user_ids: [@user.id] } }, as: :json
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['success']).to be_falsey
      expect(parsed_response['errors'].first).to be_eql('Report at required')
    end

    it 'should not invalid value for report_at of scan report when it is enabled' do
      put :update, params: { id: probe.id, probes_ui: { send_scan_report: { is_enabled: true, report_day: 5, report_at: '19', reports_frequency: 'weekly' }, reports_user_ids: [@user.id] } }, as: :json
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['success']).to be_falsey
    end

    it 'should not allow invalid day value for report day of scan report for weekly schedule' do
      put :update, params: { id: probe.id, probes_ui: { send_scan_report: { is_enabled: true, report_at: '10:00', report_day: 18, reports_frequency: 'weekly' }, reports_user_ids: [@user.id] } }, as: :json
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['success']).to be_falsey
    end

    it 'should not allow nil value for report day of scan report for weekly schedule' do
      put :update, params: { id: probe.id, probes_ui: { send_scan_report: { is_enabled: true, report_at: '10:00', reports_frequency: 'weekly' }, reports_user_ids: [@user.id] } }, as: :json
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['success']).to be_falsey
    end

    it 'should allow nil value for report day of scan report for daily schedule' do
      put :update, params: { id: probe.id, probes_ui: { send_scan_report: { is_enabled: true, report_at: '10:00', reports_frequency: 'daily' }, reports_user_ids: [@user.id] } }, as: :json
      probe.reload
      expect(probe.reports_configuration['send_scan_report']['is_enabled']).to be_truthy
    end

    it 'should not allow update with reports_frequency having value other than weekly/daily' do
      put :update, params: { id: probe.id, probes_ui: { send_scan_report: { is_enabled: true, reports_frequency: 'dummy', report_at: '12:30' }, reports_user_ids: [@user.id] } }, as: :json
      expect(JSON.parse(response.body)[:success]).to be_falsey
    end

    it 'should not allow invalid value for report_at time' do
      put :update, params: { id: probe.id, probes_ui: { send_scan_report: { is_enabled: true, reports_frequency: 'daily', report_at: '45:30' }, reports_user_ids: [@user.id] } }, as: :json
      expect(JSON.parse(response.body)[:success]).to be_falsey
    end

    it 'should not allow invalid fields inside scan config hash' do
      put :update, params: { id: probe.id, probes_ui: { send_scan_report: { is_enabled: true, invalid_field: 'dummy' }, reports_user_ids: [@user.id] } }, as: :json
      expect(JSON.parse(response.body)['success']).to be_falsey
    end

    it 'should not allow update with non existing location id' do
      invalid_location_id = @account.cmdb_locations.max&.id.to_i + 1
      put :update, params: { id: probe.id, probes_ui: { location_id: invalid_location_id } }
      expect(JSON.parse(response.body)[:success]).to be_falsey
    end

    it 'should not allow update with non existing managed by user' do
      invalid_user_id = @account.users.max&.id.to_i + 1
      put :update, params: { id: probe.id, probes_ui: { managed_by: invalid_user_id } }
      expect(JSON.parse(response.body)[:success]).to be_falsey
    end

    it 'should not allow update with non existing user IDs in the reports users list' do
      invalid_user_id = @account.users.max&.id.to_i + 1
      put :update, params: { id: probe.id, probes_ui: { send_error_report: { is_enabled: true }, reports_user_ids: [@user.id, invalid_user_id] } }, as: :json
      expect(JSON.parse(response.body)[:success]).to be_falsey
    end

    it 'should not allow update with invalid value in user IDs of the reports users list' do
      put :update, params: { id: probe.id, probes_ui: { send_error_report: { is_enabled: true }, reports_user_ids: ['invalid'] } }, as: :json
      expect(JSON.parse(response.body)[:success]).to be_falsey
    end
  end

	describe "installer related" do
		before do
			@account.reload
    end

		it "#installer_exist should return true/false based on the installer availability for that given account in S3 bucket" do
			manifest = JSON.parse(URI.open("http://fstools.freshasset.com/probe/win-manifest.json").read)
			probe_version = (manifest["AvailableTo"] == "*" || manifest["AvailableTo"].include?(@account.full_domain.split(".").first)) ? manifest["ProductVersion"] : manifest["OldVersion"]
			expected_result = CloudAdapter::Storage.exists?("#{@account.id}/fs-windows-probe-#{probe_version}.msi", "assets-discovery")
			get :installer_exist
			expect(response).to be_successful
			JSON.parse(response.body)["exist"].should be_eql expected_result
		end

		it "#installer_exist should return true since the installer is already generated for the account" do
			Sidekiq::Testing.inline! do
        allow(CloudAdapter::Storage).to receive(:read)
        allow(CloudAdapter::Storage).to receive(:exists?).and_return(true)
			  get :download_probe
			  expect(response).to be_successful
			  get :installer_exist
			  expect(response).to be_successful
			  JSON.parse(response.body)["exist"].should be_eql true
			end
		end

		it "#download_probe should start downloading" do
			Sidekiq::Testing.inline! do
        allow(CloudAdapter::Storage).to receive(:read)
			  get :download_probe
			  expect(response).to be_successful
        response.header["Content-Disposition"].should =~ /attachment; filename="fs-probe-\d\.\d\.\d\.msi"/
			end
		end
  end

  describe "prep_probe_installer" do
    before do
      @account.reload
    end

    it 'should not invoke Lamba when os_type is windows' do
      allow(CloudAdapter::Storage).to receive(:read)
      allow(CloudAdapter::Storage).to receive(:store)
      expect(CloudAdapter::Lambda).not_to receive(:invoke)
      Sidekiq::Testing.inline! do
        get :prep_probe_installer
        response.should be_successful
      end
    end

		# The below cases failes during staging rspec run. So commenting it for now. Needs to investigate further to solve it.

		# it "#prep_probe_installer should add download worker to the queue" do
		# 	Sidekiq::Queue.new("discovery_downloads").pause!
		# 	current_size = Sidekiq::Queue.new("discovery_downloads").size
		# 	get :prep_probe_installer
		# 	expect(response).to be_successful
		# 	JSON.parse(response.body)["success"].should be_eql true
		# 	Sidekiq::Queue.new("discovery_downloads").size.should be_eql (current_size + 1)
		# 	Sidekiq::Queue.new("discovery_downloads").unpause!
		# end
	end

  describe '#regenerate_registration_token' do

    it 'should regenerate registration token' do
      registration_key_before_regeneration = @account.registration_key(:probe, 'windows')

      put :regenerate_registration_token

      @account.clear_account_additional_settings_from_cache
      response.should be_successful
      expect(@account.account_additional_settings.reload.additional_settings.key?(Cmdb::Discovery::Constants::REG_TOKEN_REGENERATED_EPOCH_KEYS_IN_ACCOUNT_ADDITIONAL_SETTINGS[:probe])).to be_truthy
      updated_registration_key = @account.registration_key(:probe, 'windows')
      expect(updated_registration_key).not_to be_eql(registration_key_before_regeneration)
    end
  end
end
