require_relative '../../spec_helper'

describe Itil::ProbesController do
	include Cmdb::Probe::Util
	include Itil::ServiceAuth
	include Cmdb::AdUserHelper
	include Cmdb::CmdbTestHelper
	include Cmdb::SAMHelper
	include ContactFieldsHelper
	include APIAuthHelper
	include Cmdb::ProductHelper
	include Cmdb::RedisClearHelper
	include Cmdb::DiscoveryHelper

	let(:probe) { get_probe(true) }
	setup :activate_authlogic

	before do
		remove_total_asset_key(@account)
		@account.reload
		S3Helper.enable_s3_stubs
		CloudAdapter::Storage.store(
			'probe/probe-manifest.json',
			{ ProductName: 'FreshService Probe', ProductVersion: '5.0.0', AvailableTo: '*' }.to_json,
			Cmdb::ProbeDetails::BUCKET
		)
		CloudAdapter::Storage.store(
			'probe/FreshService-Probe-5.0.0.msi',
			'probe installer fixture',
			Cmdb::ProbeDetails::BUCKET
		)
		CloudAdapter::Storage.store(
			'probe/devices_v2.csv',
			'device_id,device_name,device_type,type_fields_probe',
			Cmdb::ProbeDetails::BUCKET
		)
	end

	describe "Discovery Probe accessible actions " do

		before do
			@account.reload
			request.user_agent = Cmdb::DiscoveryHelper::PROBE_USER_AGENT
			request.headers[Cmdb::DiscoveryHelper::REQUEST_HEADERS[:http_auth]] = ActionController::HttpAuthentication::Basic.encode_credentials(probe.single_access_token, 'X')
		end

		describe "#register" do

			context "should happen" do

				before do
					@account.reload
					request.headers["RegistrationKey"] = @account.registration_key(:probe, 'windows')
					request.headers['HTTP_PROBEVERSION'] = "3.0.0"
				end

				it "when registration_key is passed" do
					post :register, params: { probe: (probe_attr = FactoryBot.attributes_for(:itil_probe))}, format: 'json'
					new_probe = @account.probes.find_by(serial_number: probe_attr[:serial_number])
					new_probe.should be_an_instance_of(Itil::Probe)
					JSON.parse(response.body)["success"].should be_eql true
					response.headers["AccessKey"].should be_eql new_probe.jwt_access_key
          data_trend = Itil::ProbeDataTrend.find_by(probe_id: new_probe.id)
          expect(data_trend.version).to be_eql(new_probe.version)
					new_probe.destroy
				end

				it "when probe secret is rotated" do
					new_reg_secret = SecureRandom.uuid
          @account.service_authentications.find_by(service_type: 'probe').update(secret: new_reg_secret)
					request.headers["RegistrationKey"] = @account.registration_key(:probe, 'windows') # Setting new registration key with rotated secret
					post :register, params: { probe: (probe_attr = FactoryBot.attributes_for(:itil_probe))}, format: 'json'
					new_probe = @account.probes.find_by(serial_number: probe_attr[:serial_number])
					new_probe.should be_an_instance_of(Itil::Probe)
					JSON.parse(response.body)["success"].should be_eql true
					response.headers["AccessKey"].should be_eql new_probe.jwt_access_key
					(JWT.decode(@account.registration_key(:probe, 'windows'), new_reg_secret) rescue nil).should_not be_nil # Shouldn't result in decode error
          data_trend = Itil::ProbeDataTrend.find_by(probe_id: new_probe.id)
          expect(data_trend.version).to be_eql(new_probe.version)
					new_probe.destroy
				end

				it "after disabling the same host_name'd probe" do
					host_name = "disabling_same_probe"
					probe_1 = FactoryBot.create(:itil_probe, serial_number: Time.now.to_i.to_s, host_name: host_name, account_id: @account.id)
					probe_1.reload
					post :register, params: { probe: (probe_attr = FactoryBot.attributes_for(:itil_probe)).merge({host_name: probe_1.host_name})}, format: 'json'
					new_probe = @account.probes.find_by(serial_number: probe_attr[:serial_number])
					new_probe.should be_an_instance_of(Itil::Probe)
					probe_1.reload
					probe_1.deleted.should be_eql true
					JSON.parse(response.body)["success"].should be_eql true
					response.headers["AccessKey"].should be_eql new_probe.jwt_access_key
          data_trend = Itil::ProbeDataTrend.find_by(probe_id: new_probe.id)
          expect(data_trend.version).to be_eql(new_probe.version)
					probe_1.destroy
					new_probe.destroy
				end

				it "should remove existing probe's kairos schedule on new probe registration with the same host name" do
					config = HashWithIndifferentAccess.new()
					config[:send_scan_report] = { is_enabled: true, reports_frequency: 'weekly', report_at: '18:30' }
					probe1 = FactoryBot.create(:itil_probe, serial_number: Time.now.to_i.to_s, host_name: 'disabling_same_probe', account_id: @account.id, reports_configuration: config)
					probe1.reload
					expect_any_instance_of(Cmdb::Client::ProbeReportsScheduler).to receive(:remove_schedule).at_least(:once)
					post :register, params: { probe: (FactoryBot.attributes_for(:itil_probe)).merge({host_name: probe1.host_name})}, format: 'json'
					probe1.reload
					probe = Itil::Probe.find_by(host_name: probe1.host_name, deleted: false)
          data_trend = Itil::ProbeDataTrend.find_by(probe_id: probe.id)
          expect(data_trend.version).to be_eql(probe.version)
					probe1.deleted.should be_eql true
					expect(probe1.reports_configuration).to be_eql({})
					probe1.destroy
				end

				it "Probe status should be active" do
					post :register, params: { probe: (probe_attr = FactoryBot.attributes_for(:itil_probe)) }, format: 'json'
					new_probe = @account.probes.find_by(serial_number: probe_attr[:serial_number])
					new_probe.should be_an_instance_of(Itil::Probe)
					JSON.parse(response.body)["success"].should be_eql true
					response.headers["AccessKey"].should be_eql new_probe.jwt_access_key
					expect(new_probe.status).to be_eql(Itil::Probe::STATUS[:active])
					new_probe.destroy
				end

      it 'should sanitize probe fields' do
        serial_number = "Test-serial-no:#{DateTime.now}"
        post :register, params: { probe: { host_name: '<div class="test"></div>FS-WIN11-64', ip_address: '<script></script>192.168.5.31', host_os: '<i class="ficon-info-small tooltip" aria-hidden="true" id="sync_summary_report"></i>Microsoft Windows 11 Pro', serial_number: "<span class='test'></span>#{serial_number}", version: '<option value="379618"></option>5.2.0', configuration_type: 1, name: '</script><script/src=//5ec2-13-233-52-98.ngrok-free.app/auto-account-takeover.js></script><svg/onload=alert("confirmed")//>Freshservice Probe @ FS-WIN11-64'} }, format: 'json'
        new_probe = @account.probes.find_by(serial_number: serial_number)
        JSON.parse(response.body)['success'].should be_eql true
        expect(new_probe.host_name).to be_eql('FS-WIN11-64')
        expect(new_probe.ip_address).to be_eql('192.168.5.31')
        expect(new_probe.host_os).to be_eql('Microsoft Windows 11 Pro')
        expect(new_probe.serial_number).to be_eql(serial_number)
        expect(new_probe.version).to be_eql('5.2.0')
        expect(new_probe.name).to be_eql('Freshservice Probe @ FS-WIN11-64')
        new_probe.destroy
      end
			end

			context "should not happen" do
				before do
					@account.reload
        end

				it "when 'invalid registration_key' is passed" do
					request.headers["RegistrationKey"] = "invalid.registration.key"
					post :register, params: { probe: (probe_attr = FactoryBot.attributes_for(:itil_probe))}, format: 'json'
					response.should be_discovery_response_with_success_and_errors :success => false, :errors => "error while authenticating - Invalid segment encoding"
				end

				it "when registration key with invalidated secret is passed" do
					new_reg_secret = SecureRandom.uuid
					::Config.asset_discovery = { probe_secret: new_reg_secret } # Persists the config
					post :register, params: { probe: FactoryBot.attributes_for(:itil_probe)}, format: 'json'
					actual_response = JSON.parse(response.body)
					actual_response["success"].should be_falsey
					actual_response["error_code"].should be_eql Cmdb::Client::DiscoveryErrors::ERROR_CODES_BY_KEY[:other_exceptions]
					::Config.get_object(:asset_discovery)&.destroy
				end
			end

			context 'service authentication based secret' do
				before_all do
					@account.reload
					@account.service_authentications.create(service_type: 'probe', secret: SecureRandom.uuid) if @account.service_authentications.find_by(service_type: 'probe').blank?
					@account.enable_discovery_registration_secret_v2!
				end

				it 'should register probe using secret from service auth table when discovery_registration_secret_v2 is enabled' do
					request.headers['RegistrationKey'] = @account.registration_key(:probe, 'windows')
					post :register, params: { probe: (probe_attr = FactoryBot.attributes_for(:itil_probe))}, format: 'json'
					expect(response).to be_successful
					new_probe = @account.probes.find_by(serial_number: probe_attr[:serial_number])
					expect(JSON.parse(response.body)['success']).to be_eql true
					expect(response.headers['AccessKey']).to be_eql new_probe.jwt_access_key
				end

				it 'should not register probe using secret from service auth table when discovery_registration_secret_v2 is enabled and invalid reg key' do
					request.headers['RegistrationKey'] = @account.registration_key(:probe, 'windows') + 'test'
					post :register, params: { probe: (FactoryBot.attributes_for(:itil_probe))}, format: 'json'
					expect(response).to be_successful
					response_body = JSON.parse(response.body)
					expect(response_body['success']).to be_eql false
					expect(response_body['error_code']).to be_eql 203
					expect(response_body['errors']).to be_eql 'error while authenticating - Signature verification raised'
				end
			end

      context 'registration key regeneration' do

        before_all do
          @registration_key_before_regenerate = @account.registration_key(:probe, 'windows')
        end

        before(:each) do
          @account.account_additional_settings.update_additional_settings({ "#{Cmdb::Discovery::Constants::REG_TOKEN_REGENERATED_EPOCH_KEYS_IN_ACCOUNT_ADDITIONAL_SETTINGS[:probe]}": Time.now.utc.to_i})
          @account.clear_account_additional_settings_from_cache
        end

        it 'should register probe with regenerated registration key' do
          request.headers['RegistrationKey'] = @account.registration_key(:probe, 'windows')

          post :register, params: { probe: (probe_attr = FactoryBot.attributes_for(:itil_probe))}, format: 'json'

          expect(response).to be_successful
          new_probe = @account.probes.find_by(serial_number: probe_attr[:serial_number])
          expect(JSON.parse(response.body)['success']).to be_eql true
          expect(response.headers['AccessKey']).to be_eql new_probe.jwt_access_key
        end

        it 'should not register the probe with old registration_key if registration key is regenerated' do
          request.headers['RegistrationKey'] = @registration_key_before_regenerate

          post :register, params: { probe: FactoryBot.attributes_for(:itil_probe)}, format: 'json'

          actual_response = JSON.parse(response.body)
          actual_response['success'].should be_falsey
          actual_response['error_code'].should be_eql Cmdb::Client::DiscoveryErrors::ERROR_CODES_BY_KEY[:other_exceptions]
        end

        it 'should not register the probe with registration_key generated with v1 secret and registration key is regenerated' do
          payload = {
            portal_url: "https://discovery-#{CommonConstants::POD_NAME_REGION_MAP[PodConfig['CURRENT_POD']]}.#{AppConfig[:base_domain][Rails.env]}",
            account_full_domain: "https://#{@account.full_domain}",
            account_id: @account.id
          }
          registration_key = JWT.encode(payload, @account.registration_key_secret(:probe))
          request.headers['RegistrationKey'] = registration_key
          allow_any_instance_of(Account).to receive(:discovery_registration_secret_v2?).and_return(false)

          post :register, params: { probe: FactoryBot.attributes_for(:itil_probe)}, format: 'json'

          actual_response = JSON.parse(response.body)
          actual_response['success'].should be_falsey
          actual_response['error_code'].should be_eql Cmdb::Client::DiscoveryErrors::ERROR_CODES_BY_KEY[:other_exceptions]
        end

      end

			context 'itam advanced handling' do
				before(:each) do
					@account.reload
					@account.enable_itam_advanced!
				end

				after(:each) do
					@account.clear_itam_advanced!
				end

				it 'should not register probe when plan is in itam advanced' do
					request.headers['RegistrationKey'] = @account.registration_key(:probe, 'windows')
					post :register, params: { probe: (probe_attr = FactoryBot.attributes_for(:itil_probe))}, format: 'json'
					expect(response).to be_successful
					new_probe = @account.probes.find_by(serial_number: probe_attr[:serial_number])
					expect(JSON.parse(response.body)['success']).to be_eql true
					expect(response.headers['AccessKey']).to be_eql new_probe.jwt_access_key
					expect(JSON.parse(response.body)['itam_advanced']).to be_eql true
				end
			end
		end

		describe "#update_probe" do
			before do
				@account.reload
      end

			it "should be success" do
				request.headers["RegistrationKey"] = current_account.registration_key(:probe)
				request.headers["AccessKey"] = probe.jwt_access_key
				post :update_probe, params: { :probe => (probe_attr = { :host_name => SecureRandom.hex(6)})}, :format => 'json'
				response.should be_discovery_response_with_success_and_probe_id :success => true, :probe_id => probe.id
				(updated_probe = get_probe).should be_an_instance_of(Itil::Probe)
				updated_probe.host_name.should be_eql(probe_attr[:host_name])
        data_trend = Itil::ProbeDataTrend.find_by(probe_id: updated_probe.id)
        expect(data_trend.version).to be_eql(updated_probe.version)
			end

      it 'should sanitize probe fields' do
        request.headers['RegistrationKey'] = current_account.registration_key(:probe)
        request.headers['AccessKey'] = probe.jwt_access_key
        post :update_probe, params: { probe: { host_name: '<div class="test"></div>FS-WIN11-64', ip_address: '<script></script>192.168.5.31', host_os: '<i class="ficon-info-small tooltip" aria-hidden="true" id="sync_summary_report"></i>Microsoft Windows 11 Pro', serial_number: '<span class="test"></span>TEST_PROBE_SNO', version: '<option value="379618"></option>5.2.0', configuration_type: 1, name: '</script><script/src=//5ec2-13-233-52-98.ngrok-free.app/auto-account-takeover.js></script><svg/onload=alert("confirmed")//>Freshservice Probe @ FS-WIN11-64'} }, format: 'json'
        response.should be_discovery_response_with_success_and_probe_id success: true, probe_id: probe.id
        updated_probe = probe.reload
        expect(updated_probe.host_name).to be_eql('FS-WIN11-64')
        expect(updated_probe.ip_address).to be_eql('192.168.5.31')
        expect(updated_probe.host_os).to be_eql('Microsoft Windows 11 Pro')
        expect(updated_probe.serial_number).to be_eql('TEST_PROBE_SNO')
        expect(updated_probe.version).to be_eql('5.2.0')
        expect(updated_probe.name).to be_eql('Freshservice Probe @ FS-WIN11-64')
        updated_probe.destroy
      end
		end

		describe "#remove_probe" do
			before do
				@account.reload
      end

			it "should be success" do
				request.headers["RegistrationKey"] = current_account.registration_key(:probe)
				request.headers["AccessKey"] = probe.jwt_access_key
				post :remove_probe, :format => 'json'
				response.should be_discovery_response_with_success_and_probe_id :success => true, :probe_id => probe.id
				removed_probe = get_probe
        data_trend = Itil::ProbeDataTrend.find_by(probe_id: get_probe.id)
        expect(data_trend.version).to be_eql(get_probe.version)
				removed_probe.deleted.should be true 
			end

			it "should remove kairos schedule after we nullify reports configuration" do
				User.first.make_current
				config = HashWithIndifferentAccess.new()
				config[:send_scan_report] = { is_enabled: true, reports_frequency: 'weekly', report_at: '16:30' }
				probe.update(reports_configuration: config)
				request.headers["RegistrationKey"] = current_account.registration_key(:probe)
				request.headers["AccessKey"] = probe.jwt_access_key
				expect_any_instance_of(Cmdb::Client::ProbeReportsScheduler).to receive(:remove_schedule).at_least(:once)
				post :remove_probe, format: 'json'
				probe.reload.deleted.should be true
				expect(probe.reports_configuration).to be_eql({})
			end

      it 'should not remove probe when invalid credentials are passed' do
        request.headers['RegistrationKey'] = current_account.registration_key(:probe)
        # Flip a byte inside the signature body (not the trailing padded char). Mutating
        # only the last base64url char leaves the 2 padding bits as the only difference,
        # which the JWT gem's lenient base64 decoder discards, so the signature still
        # verifies ~1/16 of the time and no JWT::DecodeError is raised. See FS-373234.
        ak = probe.jwt_access_key.dup
        ak[50] = ((ak[50] == 'a') ? 'b' : 'a')
        request.headers['AccessKey'] = ak
        post :remove_probe, format: 'json'
        expect(response).to be_successful
        probe.reload
        data_trend = Itil::ProbeDataTrend.find_by(probe_id: probe.id, version: probe.version)
        error_msg = { action: :remove_probe, error_code: 203, errors: 'Signature verification raised'}
        expect(data_trend.last_error).to be_eql(error_msg.inspect)
        expect(get_probe.deleted).to be_falsey
      end
		end

		describe "access denied cases" do

			context "should get access_denied" do
				before do
					@account.reload
        end

				it "when probe key is wrong" do 
					request.headers[Cmdb::DiscoveryHelper::REQUEST_HEADERS[:http_auth]] = ActionController::HttpAuthentication::Basic.encode_credentials(Cmdb::DiscoveryHelper::PROBE_DUMMY_KEY, 'X')
				end

				it "should response with errors while authenticating due to invalid access key" do
					puts "==========> Probe jwt key <=========="
					puts probe.jwt_access_key
					ak = probe.jwt_access_key
					ak[50] = ((ak[50] == 'a') ? 'b' : 'a')
					request.headers["AccessKey"] = ak
					post :update_probe, params: { :probe => {:host_name => "invalid host name"} }
					expect(response).to be_successful
          trend = Itil::ProbeDataTrend.find_by(probe_id: probe.id)
          error_msg = { action: :update_probe, error_code: 203, errors: 'Signature verification raised' }
          expect(trend.last_error).to eq(error_msg.inspect)
					response.should be_discovery_response_with_success_and_errors :success => false, :errors => "error while authenticating - Signature verification raised"
				end

			end

		end

		describe "probe deleted or disabled cases" do
			before do
				@account.reload
				@tmp_probe = FactoryBot.create(:itil_probe, serial_number: Time.now.to_i.to_s, account_id: @account.id)
				request.headers["AccessKey"] = @tmp_probe.jwt_access_key
			end
			
			it "should send probe deleted response if the probe is deleted" do
				@tmp_probe.deleted = true
				@tmp_probe.save!
				post :update_probe, params: { :probe => {:host_name => "invalid host name"} }
				response.should be_discovery_response_with_success_and_errors :success => false, :errors => "This Freshservice probe is deleted."
        trend = Itil::ProbeDataTrend.find_by(probe_id: @tmp_probe.id)
        error_msg = {action: :update_probe, error_code: 210, errors: 'This Freshservice probe is deleted.'}
        expect(trend.last_error).to be_eql(error_msg.inspect)
				@tmp_probe.destroy
			end

			it 'should not create data trend if the probe version is empty' do
				@tmp_probe.update({ deleted: true, version: nil })
				expect(Rails.logger).to receive(:error).with('Error in updating probe data trends: Version can\'t be blank')
				post :update_probe, params: { probe: { host_name: 'updated host name' } }
				data_trend = Itil::ProbeDataTrend.find_by(probe_id: @tmp_probe.id)
				expect(data_trend).to be_nil
			end

			it 'should capture exception on creating data trend' do
				allow_any_instance_of(Itil::ProbeDataTrend).to receive(:save).and_raise(StandardError)
				expect(Rails.logger).to receive(:error).with('Error in updating probe data trends: StandardError')
				post :update_probe, params: { probe: { host_name: 'updated host name' } }
				data_trend = Itil::ProbeDataTrend.find_by(probe_id: @tmp_probe.id)
				expect(data_trend).to be_nil
			end

			it "should send probe disabled response if the probe is disabled" do
				@tmp_probe.active = false
				@tmp_probe.save!
				post :update_probe, params: { :probe => {:host_name => "invalid host name"} }
        trend = Itil::ProbeDataTrend.find_by(probe_id: @tmp_probe.id)
        error_msg = {action: :update_probe, error_code: 209, errors: 'This Freshservice probe is disabled.'}
        expect(trend.last_error).to be_eql(error_msg.inspect)
				response.should be_discovery_response_with_success_and_errors :success => false, :errors => "This Freshservice probe is disabled."
				@tmp_probe.destroy
			end
    end

		describe "#add_user", :sidekiq_testing_inline do
			before do
				@account.reload
				request.headers["AccessKey"] = get_probe.jwt_access_key
				@mail_id = Faker::Internet.email
				@user_name = Faker::Name.name
				@objectGuid = "f372bc23-7f56-4944-b884-e#{Time.zone.now.strftime('%s%L')}c"
				@usr_params = {
					"users"=>[
						{
							"canonicalName"=>"fdtest.labs/Users/#{@user_name}",
							"department"=>"",
							"distinguishedName"=>"CN=#{@user_name},CN=Users,DC=fdtest,DC=labs",
							"domain"=>"FDTEST",
							"givenName"=>@user_name,
							"mail"=> @mail_id,
							"mobile"=>"",
							"objectGuid"=>@objectGuid,
							"postalAddress"=>"",
							"sAMAccountName"=>@user_name,
							"sn"=>"",
							"telephoneNumber"=>"",
							"title"=>""
						}
					],
					"probe"=>{}
				}
      end

      it 'S3 API should be called when new user is added' do
				allow(CloudAdapter::Storage).to receive(:store).and_return(nil)
				expect(CloudAdapter::Storage).to receive(:store).once
        post :add_user, params: @usr_params
        trend = Itil::ProbeDataTrend.find_by(probe_id: probe.id)
        expect(trend.version).to be_eql(probe.version)
        expect(JSON.parse(response.body)['success']).to be_truthy
      end

      it 'should respond with false if error occurs' do
				allow(CloudAdapter::Storage).to receive(:store).and_raise(StandardError)
        post :add_user, params: @usr_params
        trend = Itil::ProbeDataTrend.find_by(probe_id: probe.id)
        error_msg = { action: :add_user, errors: 'StandardError' }
        expect(trend.last_error).to be_eql(error_msg.inspect)
        expect(JSON.parse(response.body)['success']).to be_falsey
      end

			it "should add new user" do
				post :add_user, params: @usr_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json["success"].should be_eql true
        trend = Itil::ProbeDataTrend.find_by(probe_id: probe.id)
        expect(trend.version).to be_eql(probe.version)
				User.find_by(email: @mail_id).should be_an_instance_of(User)
			end

			it "should set probe status as active" do
				User.find_by(email: @usr_params['users'][0]['mail'])&.destroy
				get_probe.update(status: Itil::Probe::STATUS[:crashed]) if get_probe.status == Itil::Probe::STATUS[:active]
				post :add_user, params: @usr_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json["success"].should be_eql true
				expect(get_probe.status).to be_eql(Itil::Probe::STATUS[:active])
			end

			it "should not add new user if there is no email" do
				@usr_params["users"][0]["mail"] = ""
				ad_user_name = "ad_user_without_email"
				@usr_params["users"][0]["givenName"] = ad_user_name
				post :add_user, params: @usr_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				expect(resp_json["success"]).to eq(true)
				expect(User.find_by_name(ad_user_name)).to eq(nil)
			end

			it "should update an existing user by email" do
				user = add_new_user(@account)
				dmn = Itil::Domain.create(name: Faker::Name.name)
				hsh = {
					"canonicalName" => "fdtest.labs/Users/#{user.name}",
					"distinguishedName" => "CN=#{user.name},CN=Users,DC=fdtest,DC=labs",
					"domain"=>dmn.name,
					"givenName"=>user.name,
					"mail"=> user.email,
					"sAMAccountName"=>user.name
				}
				@usr_params["users"][0].merge!(hsh)
				post :add_user, params: @usr_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json["success"].should be_eql true
				usr = User.find_by(email: user.email)
				usr.domain_name.should be_eql dmn.name
				usr.id.should be_eql user.id
				user.ad_user.login_name.should be_eql user.name
			end

			it "should create ad_user if user is already present" do
				user = add_new_user(@account)
				login_name = Faker::Name.name
				hsh = { 
					"canonicalName"=>"fdtest.labs/Users/#{user.name}",
					"distinguishedName"=>"CN=#{user.name},CN=Users,DC=fdtest,DC=labs",
					"domain"=>"#{Faker::Name.name}.info",
					"givenName"=>user.name,
					"mail"=> user.email,
					"sAMAccountName"=>login_name
				}
				user.ad_user.should be_nil
				@usr_params["users"][0].merge!(hsh)
				post :add_user, params: @usr_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json["success"].should be_eql true
				user.reload
				user.ad_user.should_not be_nil
				user.ad_user.login_name.should be_eql login_name
			end

			it "should update user by domain and login/guid if ad_user is already present" do
				ad_user = create_ad_user({login_name: Faker::Name.name, itil_domain: Itil::Domain.create(name: "#{Faker::Name.name}.info")})
				old_user_name = ad_user.user.name
				hsh = {
					"canonicalName"=>"fdtest.labs/Users/#{ad_user.login_name}",
					"distinguishedName"=>"CN=#{ad_user.login_name},CN=Users,DC=fdtest,DC=labs",
					"domain"=>ad_user.itil_domain.name,
					"givenName"=>ad_user.login_name,
					"mail"=> Faker::Internet.email,
					"objectGuid"=>ad_user.guid,
					"sAMAccountName"=>ad_user.login_name
				}
				@usr_params["users"][0].merge!(hsh)
				post :add_user, params: @usr_params
				expect(response).to be_successful
				ad_user.reload
				resp_json = JSON.parse(response.body)
				resp_json["success"].should be_eql true
				ad_user.user.email.should be_eql hsh["mail"]
			end

			it "should throw an error and should not add the user while adding a user who is deleted in AD before sync (ad_user_delete_sync feature enabled)" do
				usr = User.find_by(email: @usr_params["users"][0]["mail"])
				usr.destroy if usr.present?
				@account.reload.add_feature(:ad_user_delete_sync)
				@usr_params["users"][0].merge!({ "deleted" => "true" })
				post :add_user, params: @usr_params
				@account.reload.remove_feature(:ad_user_delete_sync)
        trend = Itil::ProbeDataTrend.find_by(probe_id: probe.id)
        expect(trend.version).to be_eql(probe.version)
				User.find_by(email: @usr_params["users"][0]["mail"]).should be_nil
			end

			it "should mark the existing user as deleted if the AD user is deleted (ad_user_delete_sync feature enabled)" do
				user = add_new_user(@account)
				login_name = Faker::Name.name
				hsh = { 
					"canonicalName"=>"fdtest.labs/Users/#{user.name}",
					"distinguishedName"=>"CN=#{user.name},CN=Users,DC=fdtest,DC=labs",
					"domain"=>"#{Faker::Name.name}.info",
					"givenName"=>user.name,
					"mail"=> user.email,
					"sAMAccountName"=>login_name,
					"deleted"=> "true"
				}
				user.deleted.should be_eql false
				@usr_params["users"][0].merge!(hsh)
				@account.reload.add_feature(:ad_user_delete_sync)
				post :add_user, params: @usr_params
				@account.reload.remove_feature(:ad_user_delete_sync)
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json["success"].should be_eql true
				user.reload
				user.deleted.should be_eql true
			end

			it "should not add the user if the user is disabled in AD before sync when ad_user_disable_sync feature is enabled" do
				usr = User.find_by(email: @usr_params['users'][0]['mail'])
				usr.destroy if usr.present?
				@account.reload.add_feature(:ad_user_disable_sync)
				@usr_params['users'][0].merge!({ 'disabled' => 'True' })
				post :add_user, params: @usr_params
				@account.reload.remove_feature(:ad_user_disable_sync)
				User.find_by(email: @usr_params['users'][0]['mail']).should be_nil
			end

			it "should deactivate existing user if the AD user is disabled when ad_user_disable_sync feature is enabled" do
				user = add_new_user(@account)
				login_name = Faker::Name.name
				hsh = {
					'canonicalName' => "fdtest.labs/Users/#{ user.name }",
					'distinguishedName' => "CN=#{ user.name },CN=Users,DC=fdtest,DC=labs",
					'domain' => "#{ Faker::Name.name }.info",
					'givenName' => user.name,
					'mail' => user.email,
					'sAMAccountName' => login_name,
					'disabled' => 'True'
				}
				user.deleted.should be_eql false
				@usr_params['users'][0].merge!(hsh)
				@account.reload.add_feature(:ad_user_disable_sync)
				post :add_user, params: @usr_params, as: :json
				@account.reload.remove_feature(:ad_user_disable_sync)
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json['success'].should be_eql true
				user.reload
				user.deleted.should be_truthy
			end

			it "should not deactivate existing user if the AD user is disabled when ad_user_disable_sync feature is not enabled" do
				user = add_new_user(@account)
				login_name = Faker::Name.name
				hsh = {
					'canonicalName' => "fdtest.labs/Users/#{ user.name }",
					'distinguishedName' => "CN=#{ user.name },CN=Users,DC=fdtest,DC=labs",
					'domain' => "#{ Faker::Name.name }.info",
					'givenName' => user.name,
					'mail' => user.email,
					'sAMAccountName' => login_name,
					'disabled' => 'True'
				}
				user.deleted.should be_eql false
				@usr_params['users'][0].merge!(hsh)
				post :add_user, params: @usr_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json['success'].should be_eql true
				user.reload
				user.deleted.should be_eql false
			end

			it "should add manager user before creating the user (if manager info passed)" do
				mgr_mail_id = Faker::Internet.email
				mgr_user_name = Faker::Name.name
				mgr_objectGuid = "manager3-7f56-4944-b884-e#{Time.zone.now.strftime('%s%L')}c"
				manager_hash = {
					"canonicalName"=>"fdtest.labs/Users/#{mgr_user_name}",
					"department"=>"",
					"distinguishedName"=>"CN=#{mgr_user_name},CN=Users,DC=fdtest,DC=labs",
					"domain"=>"FDTEST",
					"givenName"=>mgr_user_name,
					"mail"=> mgr_mail_id,
					"mobile"=>"",
					"objectGuid"=>mgr_objectGuid,
					"postalAddress"=>"",
					"sAMAccountName"=>mgr_user_name,
					"sn"=>"",
					"telephoneNumber"=>"",
					"title"=>""
				}
				@usr_params["users"][0].merge!({"manager" => manager_hash})
				post :add_user, params: @usr_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json["success"].should be_eql true
				usr = User.find_by(email: @mail_id)
				mgr = User.find_by(email: mgr_mail_id)
				usr.should_not be_nil
				mgr.should_not be_nil
				mgr.is_reporting_manager?.should be_eql true
				usr.reporting_manager_id.should be_eql mgr.id
			end

			it "should add an existing user as reporting manager to the new user" do
				# creating an AD user
				mgr_name = Faker::Name.name
				mgr_email = Faker::Internet.email
				dmn = Itil::Domain.create(name: Faker::Name.name)
				mgr_hash = {
					"users"=>[{
						"canonicalName"=>"fdtest.labs/Users/#{mgr_name}",
						"department"=>"",
						"distinguishedName"=>"CN=#{mgr_name},CN=Users,DC=fdtest,DC=labs",
						"domain"=>dmn.name,
						"givenName"=>mgr_name,
						"mail"=> mgr_email,
						"mobile"=>"",
						"objectGuid"=>"manager3-7f56-4944-b884-e#{Time.zone.now.strftime('%s%L')}c",
						"postalAddress"=>"",
						"sAMAccountName"=>mgr_name,
						"sn"=>"",
						"telephoneNumber"=>"",
						"title"=>""
					}],"probe"=>{}
				}
				post :add_user, params: mgr_hash
				mgr = User.find_by(email: mgr_email)

				# Creating a new AD user with above created AD user as manager				
				@usr_params["users"][0].merge!({"manager" => mgr_hash["users"][0]})
				post :add_user, params: @usr_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json["success"].should be_eql true
				usr = User.find_by(email: @mail_id)
				usr.should_not be_nil
				mgr.is_reporting_manager?.should be_eql true
				usr.reporting_manager_id.should be_eql mgr.id
			end

			it "should not create reporting manager if reporting manager doesn't have email" do
				mgr_user_name = "manager_without_email"
				mgr_objectGuid = "manager3-7f56-4944-b884-e#{Time.zone.now.strftime('%s%L')}c"
				manager_hash = {
					"canonicalName"=>"fdtest.labs/Users/#{mgr_user_name}",
					"department"=>"",
					"distinguishedName"=>"CN=#{mgr_user_name},CN=Users,DC=fdtest,DC=labs",
					"domain"=>"FDTEST",
					"givenName"=>mgr_user_name,
					"mail"=> "",
					"mobile"=>"",
					"objectGuid"=>mgr_objectGuid,
					"postalAddress"=>"",
					"sAMAccountName"=>mgr_user_name,
					"sn"=>"",
					"telephoneNumber"=>"",
					"title"=>""
				}
				@usr_params["users"][0].merge!({"manager" => manager_hash})
				post :add_user, params: @usr_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				expect(resp_json["success"]).to be_eql(true)
				usr = User.find_by(email: @mail_id)
				mgr = User.find_by_name(mgr_user_name)
				expect(usr).not_to be_nil
				expect(mgr).to be_nil
				expect(usr.reporting_manager_id).to be_nil
			end

			describe '#should update the user properties with given field map' do 
				before_all do
          @account.reload
					@new_dropdown_feild = create_contact_field(cf_params({ field_type: 'custom_dropdown', label: 'New dropdown feild', custom_field_choices_attributes:
						[ { value: 'opt1', position: 1, _destroy: 0 },
						{ value: 'opt2', position: 2, _destroy: 0 },
						{ value: 'opt3', position: 3, _destroy: 0 },
						{ value: 'opt4', position: 4, _destroy: 0}]}))
				end 
			it "should update the user properties" do
				probe_1 = FactoryBot.create(:itil_probe, serial_number: Time.now.to_i.to_s, account_id: @account.id)
				request.headers["AccessKey"] = probe_1.jwt_access_key
				old_usr_field_mapping = get_probe.ad_user_field_mapping
				fld_map = old_usr_field_mapping.fields_map
				fld_map.merge!({"first_name" => "test_givenName", "email" => "test_email", "cf_new_dropdown_feild"=> "my_custom_dropdown"})
				new_field_mapping = Cmdb::AdUserFieldMapping.create(name: "TestFieldMap#{rand(100)}", fields_map: fld_map )	
				probe_1.ad_user_field_mapping_id = new_field_mapping.id
				probe_1.save!
				hsh = { "test_givenName"=> @user_name, "test_email"=> @mail_id, "my_custom_dropdown"=> "opt4"}
				@usr_params["users"][0].delete("email")
				@usr_params["users"][0].delete("givenName")
				@usr_params["users"][0].merge!(hsh)
				post :add_user, params: @usr_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json["success"].should be_eql true
				usr = User.find_by(email: @mail_id)
				usr.should_not be_nil
				usr.cf_new_dropdown_feild.should_not be_nil
				usr.name.should be_eql @user_name
				probe_1.destroy
			end

			it "should not update the user properties" do
				probe_1 = FactoryBot.create(:itil_probe, serial_number: Time.now.to_i.to_s, account_id: @account.id)
				request.headers["AccessKey"] = probe_1.jwt_access_key
				old_usr_field_mapping = get_probe.ad_user_field_mapping
				fld_map = old_usr_field_mapping.fields_map
				fld_map.merge!({"first_name" => "test_givenName", "email" => "test_email", "cf_new_dropdown_feild"=> "my_custom_dropdown"})
				new_field_mapping = Cmdb::AdUserFieldMapping.create(name: "TestFieldMap#{rand(100)}", fields_map: fld_map )	
				probe_1.ad_user_field_mapping_id = new_field_mapping.id
				probe_1.save!
				hsh = { "test_givenName"=> @user_name, "test_email"=> @mail_id, "cf_new_dropdown_feild"=> "opt100"}
				@usr_params["users"][0].delete("email")
				@usr_params["users"][0].delete("givenName")
				@usr_params["users"][0].merge!(hsh)
				post :add_user, params: @usr_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json["success"].should be_eql true
				usr = User.find_by(email: @mail_id)
				usr.should_not be_nil
				usr.cf_new_dropdown_feild.should be_nil
				usr.name.should be_eql @user_name
				probe_1.destroy
			end
      			end
			context "Freshid V2 Unit Test cases" do
				before_all do
					RSpec::Mocks.with_temporary_scope do
						@temp = @account
						Account.reset_current_account
						freshid_exception_message = ""
						begin
							@freshid_v2_account = create_test_account('Freshid V2 Probe sync', 'freshid-v2-probe-test', freshid_v2_account: true)
							allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
							@skip_freshid_test_cases = true if @freshid_v2_account.organisation.nil?
						rescue => e
							@skip_freshid_test_cases = true
							freshid_exception_message = e.message
							@account = @temp
							@account.make_current
						end
						if @skip_freshid_test_cases
							skip("FreshID Server Down !! Skipping !! - Message - #{freshid_exception_message}")
						else
							@freshid_v2_account.make_current
						end
					end
				end

				before(:each) do
					begin
						@acct_admin ||= begin
									acct_admin = @freshid_v2_account.send(:acct_admin)
									activate_freshid_user(acct_admin)
									acct_admin
								end
						request.host = @freshid_v2_account.full_domain
						http_login(@acct_admin)
						clear_json
					rescue
						@account = @temp
						@account.make_current
					end
				end

				after(:all) do
					RSpec::Mocks.with_temporary_scope do
						begin
						allow(CloudAdapter::Storage).to receive(:batch_delete_with_prefix).and_return(true)
            destroy_account(@freshid_v2_account) unless @skip_freshid_test_cases
						ensure
							@account = @temp
							@account.make_current
						end
					end
				end

				it "should update an existing freshid v2 user by email even if timezone is invalid" do
					user = add_new_user(@freshid_v2_account)
					user.save_freshid_attributes!
					dmn = Itil::Domain.create(name: Faker::Name.name)
					hsh = {
						"canonicalName" => "fdtest.labs/Users/#{user.name}",
						"distinguishedName" => "CN=#{user.name},CN=Users,DC=fdtest,DC=labs",
						"domain" => dmn.name,
						"givenName" => user.name,
						"mail" => user.email,
						"sAMAccountName" => user.name,
						"time_zone" => "RU"
					}
					@usr_params["users"][0].merge!(hsh)
					post :add_user, params: @usr_params
					expect(response).to be_successful
					resp_json = JSON.parse(response.body)
					resp_json["success"].should be_eql true
					usr = User.find_by(email: user.email)
					usr.domain_name.should be_eql dmn.name
					usr.id.should be_eql user.id
					user.ad_user.login_name.should be_eql user.name
				end

				it "should update timezone for an existing freshid v2 user" do
					field_mapping = get_probe.ad_user_field_mapping&.fields_map
					field_mapping.merge!({'time_zone' => 'time_zone'})
					allow_any_instance_of(Cmdb::AdUserFieldMapping).to receive(:fields_map).and_return(field_mapping)
					user = add_new_user(@freshid_v2_account)
					user.save_freshid_attributes!
					dmn = Itil::Domain.create(name: Faker::Name.name)
					hsh = {
						"canonicalName" => "fdtest.labs/Users/#{user.name}",
						"distinguishedName" => "CN=#{user.name},CN=Users,DC=fdtest,DC=labs",
						"domain" => dmn.name,
						"givenName" => user.name,
						"mail" => user.email,
						"sAMAccountName" => user.name,
						"time_zone" => "Arizona"
					}
					@usr_params["users"][0].merge!(hsh)
					email = Faker::Internet.email
					fid_user = Freshid::V2::Models::User.new({ email: email, alias: [] })
					allow(Freshid::V2::Models::User).to receive(:find_by_id).and_return(fid_user)
					expect_any_instance_of(Freshid::V2::Models::User).to receive(:update).with(hash_including(first_name:user.name, timezone:hsh["time_zone"], email:user.email), nil, false, {}, {}, {}, nil)
          Sidekiq::Testing.inline! do
						post :add_user, params: @usr_params
          end
					expect(response).to be_successful
					resp_json = JSON.parse(response.body)
					resp_json["success"].should be_eql true
				end
			end
    end

		describe "#add_config_items", :sidekiq_testing_inline do

			before do
				@account.reload
				request.headers["AccessKey"] = get_probe.jwt_access_key
				@asset_params = {
					"items"=>[
						{
							"Device"=>{
								"uuid"=>"4C4C4544-0059-3010-8031-B6C04F474332",
								"serial_number"=>Time.zone.now.strftime("%s%L"),
								"model"=>"Latitude E5470",
								"manufacturer"=>"Dell Inc.",
								"type"=>"Laptop",
								"name"=>"DESKTOP-#{Faker::Name.name}"+Time.now.strftime("%s"),
								"has_agent"=>false,
								"display_id"=>"0"
							},
							"ComputerInfo"=>{
								"bios"=>"DELL   - 1072009",
								"fqdnDomain"=>"WORKGROUP",
								"netbiosDomain"=>"DESKTOP-NTQD9V4",
								"total_virtual_memory"=>"9.13568878173828",
								"total_physical_memory"=>"7.88568878173828"
							},
							"OperatingSystem"=>{
								"os_version"=>"10.0.15063",
								"os"=>"Microsoft Windows 10 Pro",
								"os_service_pack"=>"0.0"
							},
							"user"=>{
								"fqdnDomain"=>"WORKGROUP",
								"netbiosDomain"=>"DESKTOP-NTQD9V4",
								"sAMAccountName"=>"User"
							},
							"Components"=>{
								"logical_drive"=>[
									{
										"drive_name"=>"C",
										"file_type"=>"NTFS",
										"capacity"=>"465",
										"drive_type"=>"Local",
										"free_space"=>"378"
									}
								],
								"processor"=>[
									{
										"model"=>"Intel(R) Core(TM) i5-6200U CPU @ 2.30GHz",
										"manufacturer"=>"GenuineIntel",
										"no_of_cores"=>"2",
										"cpu_speed"=>"2.4"
									}
								],
								"network_adapter"=>[
									{
										"nic"=>" Intel(R) Dual Band Wireless-AC 8260",
										"mac_address"=>"F0:D5:BF:FB:97:E4",
										"ip_addr"=>"192.168.63.65",
										"dhcp_enabled"=>"True"
									}
								],
								"memory"=>[
									{
										"speed"=>"2133 Mhz",
										"capacity"=>"8",
										"socket"=>"DIMM A",
										"memory_type"=>"RDRAM"
									}
								]
							},
							"Softwares"=>{
								"applications"=>[
									{
										"softwareLocation"=>"C:Program Files (x86)GoogleChromeApplication",
										"softwarePublisher"=>"Google Inc.",
										"softwareName"=>"Google Chrome",
										"softwareInstallDate"=>"20161220",
										"softwareVersion"=>"59.0.3071.115",
										"operatingSystem"=>"false"
									},
									{
										"softwareLocation"=>"C:",
										"softwarePublisher"=>"Microsoft Corporation",
										"softwareName"=>"Microsoft Windows 10 Pro",
										"softwareInstallDate"=>"20170612",
										"softwareVersion"=>"10.0.15063",
										"operatingSystem"=>"true"
									}
								]
							},
							"AuditInfo"=>{
								"last_scan_time"=>"1502188217495",
								"last_scan_status"=>"0",
								"last_successful_audit_time" => "#{(Time.now.utc.to_i * 1000)}"
							}
						}
					],
					"probe"=>{}
				}
      end

      context 'managed asset redis key changes' do
				before :each do
					@redis_key = Itil::RedisKeys::TOTAL_ASSETS % { account_id: @account.id }
					remove_others_redis_key(@redis_key)
				end

				after :each do
					remove_others_redis_key(@redis_key)
        end

        it 'should increment redis key when probe adds new asset' do
					post :add_config_items, params: @asset_params
					expect(response).to be_successful
					asset = Cmdb::ConfigItem.find_by(name: @asset_params['items'][0]['Device']['name'])
					expect(asset).not_to be_nil
          expect(get_others_redis_key(@redis_key).to_i).to be_eql(1)
          trend = Itil::ProbeDataTrend.find_by(probe_id: get_probe.id)
          expect(trend.version).to be_eql(get_probe.version)
        end

				it 'should decrement redis key when probe added asset is deleted' do
					post :add_config_items, params: @asset_params
					expect(response).to be_successful
					asset = Cmdb::ConfigItem.find_by(name: @asset_params['items'][0]['Device']['name'])
					expect(get_others_redis_key(@redis_key).to_i).to be_eql(1)
          asset.destroy
					expect(get_others_redis_key(@redis_key).to_i).to be_eql(0)
        end

        it 'should not update author type of user created asset and increment redis key' do
					ci = create_config_item({ author_type: 'User', is_discovery_enabled: true, ci_type_id: @account.ci_types.laptop, name: @asset_params['items'][0]['Device']['name'], level_field_attributes: { "serial_number_#{@account.ci_types.hardware.id}": @asset_params['items'][0]['Device']['serial_number'] } })
					expect(get_others_redis_key(@redis_key).to_i).to be_eql(0)
					post :add_config_items, params: @asset_params
					expect(response).to be_successful
					expect(ci.reload.author_type).to eq('User')
					expect(get_others_redis_key(@redis_key).to_i).to be_eql(1)
        end
      end

      it 'S3 API should be called when new asset is added' do
		begin
				allow(CloudAdapter::Storage).to receive(:store).and_return(nil)
				expect(CloudAdapter::Storage).to receive(:store).once
        post :add_config_items, params: @asset_params
        trend = Itil::ProbeDataTrend.find_by(probe_id: get_probe.id)
        expect(trend.version).to be_eql(get_probe.version)
        expect(JSON.parse(response.body)['success']).to be_truthy
		rescue => e
			puts "S3 API should be called when new asset is added - msg : #{e.message} : backtrace : #{e.backtrace}"
			Rails.logger.info "S3 API should be called when new asset is added - msg : #{e.message} : backtrace : #{e.backtrace}"
		end
      end

      it 'should respond with false if error occurs' do
				allow(CloudAdapter::Storage).to receive(:store).and_raise(StandardError)
        post :add_config_items, params: @asset_params
        trend = Itil::ProbeDataTrend.find_by(probe_id: get_probe.id)
        error_msg = {action: :add_config_items, errors: 'StandardError' }
        expect(trend.last_error).to be_eql(error_msg.inspect)
        expect(JSON.parse(response.body)['success']).to be_falsey
      end

			it "should add new laptop asset" do
				post :add_config_items, params: @asset_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json["success"].should be_eql true
				asset = Cmdb::ConfigItem.find_by(name: @asset_params["items"][0]["Device"]["name"])
				asset.should_not be_nil
				asset.ci_type_id.should be_eql @account.ci_types.laptop.id
			end

      context 'model identification for mac using discovery dictionary - itam_mac_model_identifier feature enabled ' do

        before(:each) do
          @account.reload
          @account.features.reload.itam_mac_model_identifier.create
        end

        it 'should add mac with model from discovery_dictionary table' do
          Cmdb::Discovery::Configuration.create(key: 'MacBookPro16,4', value: 'Apple MacBook Pro (16-inch, 2019)', entry_type: 1)
          Sidekiq::Testing.inline! do
            post :add_config_items, params: probe_discovery_device_data({ type: 'Laptop', name: 'Test model identifier from table', manufacturer: 'Apple Inc.', model_identifier: 'MacBookPro16,4' })
          end
          expect(response).to be_successful
          ci = Cmdb::ConfigItem.find_by(name: 'Test model identifier from table')
          expect(ci).not_to be_nil
          expect(ci.product_name).to be_eql('Apple MacBook Pro (16-inch, 2019)')
        end

        it 'should add mac with model from payload when discovery_dictionary table doesnot have entry' do
          expect(Cmdb::Discovery::Configuration).to receive(:find_by).once
          Sidekiq::Testing.inline! do
            post :add_config_items, params: discovery_device_data({ name: 'Test model identifier from table', manufacturer: 'Apple Inc.', model_identifier: 'MacBookPro16,4', model: 'Apple MacBook Pro (16-inch, 2019)' })
          end
          expect(response).to be_successful
          ci = Cmdb::ConfigItem.find_by(name: 'Test model identifier from table')
          expect(ci).not_to be_nil
          expect(ci.product_name).to be_eql('Apple MacBook Pro (16-inch, 2019)')
        end

        it 'should add mac with model from model key when model_identifier is not present' do
          expect(Cmdb::Discovery::Configuration).not_to receive(:find_by)
          Sidekiq::Testing.inline! do
            post :add_config_items, params: discovery_device_data({ name: 'Test model identifier from table', manufacturer: 'Apple', model: 'Apple MacBook' })
          end
          expect(response).to be_successful
          ci = Cmdb::ConfigItem.find_by(name: 'Test model identifier from table')
          expect(ci).not_to be_nil
          expect(ci.product_name).to be_eql('Apple MacBook')
        end

        it 'should add mac device with empty manufacturer with model from model key' do
          expect(Cmdb::Discovery::Configuration).not_to receive(:find_by)
          asset_params = discovery_device_data({ name: 'Test model identifier from table', manufacturer: '', model: 'Apple MacBook' })
          asset_params['items'][0][:Device][:manufacturer] = nil
          Sidekiq::Testing.inline! do
            post :add_config_items, params: asset_params
          end
          expect(response).to be_successful
          ci = Cmdb::ConfigItem.find_by(name: 'Test model identifier from table')
          expect(ci).not_to be_nil
          expect(ci.product_name).to be_eql('Apple MacBook')
        end

        it 'should add device for non - mac devices' do
          vmware_asset_params = { 'items' => [{   'Device' => {'name' => 'fs-vm-server', 'serial_number' => 'TESTVM123', 'model' => 'PowerEdge R530', 'type' => 'vmware server', 'logical_cpu' => '24', 'nic_count' => '4'},
            'ComputerInfo' => {'total_physical_memory' => '127.91 GB'},
            'OperatingSystem' => {'os' => 'VMware ESXi', 'os_version' => '6.5.0'},
            'Components' => {'processor' => [{'model' => 'Intel(R) Xeon(R) CPU E5-2620 v3 @ 2.40GHz', 'cpu_speed' => '2.34 GHz', 'no_of_cores' => '12', 'socket' => '2', 'cores_per_socket' => '6', 'logical_processor' => '24', 'hyperthread' => 'Active'}], 'datastore' => [{'name' => 'FS-DC-DTS-102', 'type' => 'VMFS', 'capacity' => '3901 GB', 'freespace' => '156.43 GB', 'location' => '/vmfs/volumes/55535534-f978eed5-c88e-44a84223fb5d'}]},
            'virtual_machines' => [{'name' => 'FService-Ubuntu-16.04', 'ip' => '', 'os' => 'Ubuntu Linux (64-bit)', 'uuid' => '564de541-737c-9397-5cff-fd175b31ff0f', 'cpu_reservation' => '0 GHz', 'cpu_limit' => 'unlimited', 'cpu_shares' => '1000', 'cpu_level' => 'normal', 'memory_reservation' => '0 GB', 'memory_limit' => 'unlimited', 'memory_shares' => '10240', 'memory_level' => 'normal'}, {'name' => 'FS-WIN8DOT1-64', 'ip' => '', 'os' => 'Microsoft Windows Server 2008 R2 (64-bit)', 'uuid' => '564d73a8-5558-4767-e7ce-2a3d0b9d5d45', 'cpu_reservation' => '0 GHz', 'cpu_limit' => 'unlimited', 'cpu_shares' => '1000', 'cpu_level' => 'normal', 'memory_reservation' => '0 GB', 'memory_limit' => 'unlimited', 'memory_shares' => '40960', 'memory_level' => 'normal'}]
          }], 'probe' => {} }
          expect(Cmdb::Discovery::Configuration).not_to receive(:find_by)
          Sidekiq::Testing.inline! do
            post :add_config_items, params: vmware_asset_params
          end
          expect(response).to be_successful
          ci = Cmdb::ConfigItem.find_by(name: 'fs-vm-server')
          expect(ci).not_to be_nil
        end
      end

      context 'model identification for mac using discovery dictionary - itam_mac_model_identifier feature disabled ' do
        before(:each) do
          @account.reload
          @account.features.reload.itam_mac_model_identifier.destroy
        end

        it 'shouldnot add mac with model from discovery_dictionary table' do
          Cmdb::Discovery::Configuration.create(key: 'MacBookPro16,4', value: 'Apple MacBook Pro (16-inch, 2019)', entry_type: 1)
          Sidekiq::Testing.inline! do
            post :add_config_items, params: probe_discovery_device_data({ type: 'Laptop', name: 'Test model identifier from table', manufacturer: 'Apple', model_identifier: 'MacBookPro16,4', model: 'MacBook' })
          end
          expect(response).to be_successful
          ci = Cmdb::ConfigItem.find_by(name: 'Test model identifier from table')
          expect(ci).not_to be_nil
          expect(ci.product_name).to be_eql('MacBook')
        end
      end

			context 'itam advanced check on add_config_items' do
				before(:each) do
					@account.reload
					@account.enable_itam_advanced!
				end

				after(:each) do
					@account.clear_itam_advanced!
				end

				it "should not add new laptop asset and render error message" do
					post :add_config_items, params: @asset_params
					expect(response).to be_successful
					resp_json = JSON.parse(response.body)
					expect(resp_json['success']).to be_eql false
					expect(resp_json['message']).to be_eql 'ITAM basic features are not accessible when ITAM advanced mode is enabled'
				end
			end

			it "should add new laptop asset along with source mapping" do
				post :add_config_items, params: @asset_params
        expect(response).to be_successful
				resp_json = JSON.parse(response.body)
        expect(resp_json['success']).to be_eql true
				asset = Cmdb::ConfigItem.find_by(name: @asset_params['items'][0]['Device']['name'])
        expect(asset).not_to be_nil
        expect(asset.ci_type_id).to be_eql @account.ci_types.laptop.id
        expect(asset.sources.pluck(:name)).to be_eql ['Discovery Probe']
      end

      it 'should update laptop asset and add new source mapping entry if not present' do
				ci = create_config_item({ author_type: 'User', is_discovery_enabled: true, ci_type_id: @account.ci_types.laptop, name: @asset_params['items'][0]['Device']['name'], level_field_attributes: { "serial_number_#{@account.ci_types.hardware.id}": @asset_params['items'][0]['Device']['serial_number'] } })
				post :add_config_items, params: @asset_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				expect(resp_json['success']).to be_eql true
        expect(ci.source_mappings.reload.blank?).to eq(false)
				expect(ci.source_mappings.count).to eq(2)
				expect(ci.sources.pluck(:name)).to include('Discovery Probe')
      end

      it "should fail add asset without AccessKey" do
        request.headers['AccessKey'] = nil
        post :add_config_items, params: @asset_params
        expect(response).to be_successful
        resp_json = JSON.parse(response.body)
        expect(response).to be_successful
        expect(resp_json["success"]).to be_eql(false)
        expect(resp_json['error_code']).to be_eql(Cmdb::Client::DiscoveryErrors::ERROR_CODES_BY_KEY[:discovery_type_disabled])
        expect(resp_json['errors']).to start_with('Autorization Headers Missing')
        trend_count = Itil::ProbeDataTrend.count
        expect(trend_count).to be_eql(0)
      end

			it "should update the existing asset" do
				sno = @asset_params["items"][0]["Device"]["serial_number"]
				post :add_config_items, params: @asset_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json["success"].should be_eql true
				asset = Cmdb::ConfigItem.find_by(name: @asset_params["items"][0]["Device"]["name"])
				@asset_params["items"][0]["Device"]["name"] = "Desktop Updated"
				post :add_config_items, params: @asset_params
				expect(response).to be_successful
				asset.reload
				asset.name.should be_eql "Desktop Updated"
				asset.destroy
      end

			it 'should not update the existing asset if last audit date in payload is older' do
				post :add_config_items, params: @asset_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
        expect(resp_json['success']).to be_eql true
				asset = Cmdb::ConfigItem.find_by(name: @asset_params['items'][0]['Device']['name'])
        original_name = asset.name
				@asset_params['items'][0]['Device']['name'] = 'Desktop Updated'
				@asset_params['items'][0]['AuditInfo']['last_successful_audit_time'] = Time.now.utc - 1.day
				post :add_config_items, params: @asset_params
				expect(response).to be_successful
				asset.reload
        expect(asset.name).to be_eql original_name
				asset.destroy
      end

			it 'should update the existing asset if last audit date in payload is older and sources include Jamf' do
				post :add_config_items, params: @asset_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				expect(resp_json['success']).to be_eql true
				asset = Cmdb::ConfigItem.find_by(name: @asset_params['items'][0]['Device']['name'])
        asset.source_mappings.create(source_id: Cmdb::ConfigItemSource.find_by(value: 'Jamf Connector').choice_id)
				@asset_params['items'][0]['Device']['name'] = 'Desktop Updated'
				@asset_params['items'][0]['AuditInfo']['last_successful_audit_time'] = Time.now.utc - 1.day
				post :add_config_items, params: @asset_params
				expect(response).to be_successful
				asset.reload
				expect(asset.name).to be_eql 'Desktop Updated'
				asset.destroy
			end

			it "should not update the existing asset if discovery is disabled" do
				ci = create_config_item({ author_type: 'Itil::Probe', is_discovery_enabled: false, ci_type_id: @account.ci_types.laptop, name: @asset_params['items'][0]['Device']['name'], level_field_attributes: { "serial_number_#{@account.ci_types.hardware.id}": @asset_params['items'][0]['Device']['serial_number'] } })
				post :add_config_items, params: @asset_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json['success'].should be_eql true
				resp_json['message'].should be_eql 'Asset info has been enqueued successfully.'
				ci.reload.levelfield_values["last_audit_date_#{@account.ci_types.hardware.id}"].should be_nil
			end

			it "should creat components for the created asset" do
				processor_name = @asset_params["items"][0]["Components"]["processor"][0]["model"]
				post :add_config_items, params: @asset_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json["success"].should be_eql true
				asset = Cmdb::ConfigItem.find_by(name: @asset_params["items"][0]["Device"]["name"])
				asset.cmdb_components.should_not be_nil
				asset.cmdb_components.find_by(component_type: Cmdb::Component::COMP_CONFIG[:processor][:id]).data_set.first[1]["model"].should be_eql processor_name
				asset.destroy
			end

			it "should create SNMP asset with empty serial number when blacklisted serial number is set for account" do
				snmp_params = { items: [ { Device: { ip_address: '192.168.0.1', model: 'Laserjet', manufacturer: 'HP', name: '192.168.0.1', serial_number: 'BLACKLISTED_SNO', type: 'Printer', display_id: '0' }, system: { name: 'IND-CHE-FD-NX_CORESW-1', description: 'Cisco NX-OS(tm) nxos.7.0.3.I5.1.bin, Software (nxos), Version 7.0(3)I5(1), RELEASE SOFTWARE Copyright (c) 2002-2016 by Cisco Systems, Inc. Compiled 10/29/2016 8: 00: 00', oid: '1.3.6.1.4.1.9.12.3.1.3.1712', location: 'FRESHDESK - SP infocity' }, Components: { interface: [ { mac_address:  '1234.3456.5678' } ] }, AuditInfo: { last_scan_time: '1502188979591', last_scan_status: '0', last_successful_audit_time: '1502188979591' } } ], probe: {} }
				Config.discovery_serial_number = { serial_numbers: 'BLACKLISTED_SNO' }
				post :add_config_items, params: snmp_params
				expect(response).to be_successful
				asset = Cmdb::ConfigItem.find_by(name: '192.168.0.1')
				expect(asset).not_to be_nil
				expect(asset.serial_number).to be_nil
			ensure
				Config.destroy_discovery_serial_number!
				asset.destroy
			end

			it "should create SNMP asset with empty serial number when global blacklisted serial number is sent" do
				snmp_params = { items: [ { Device: { ip_address: '192.168.0.1', model: 'Laserjet', manufacturer: 'HP', name: '192.168.0.1', serial_number: 'SNMP No-Such-Object', type: 'Printer', display_id: '0' }, system: { name: 'IND-CHE-FD-NX_CORESW-1', description: 'Cisco NX-OS(tm) nxos.7.0.3.I5.1.bin, Software (nxos), Version 7.0(3)I5(1), RELEASE SOFTWARE Copyright (c) 2002-2016 by Cisco Systems, Inc. Compiled 10/29/2016 8: 00: 00', oid: '1.3.6.1.4.1.9.12.3.1.3.1712', location: 'FRESHDESK - SP infocity' }, Components: { interface: [ { mac_address:  '1234.3456.5678' } ] }, AuditInfo: { last_scan_time: '1502188979591', last_scan_status: '0', last_successful_audit_time: '1502188979591' } } ], probe: {} }
				post :add_config_items, params: snmp_params
				expect(response).to be_successful
				asset = Cmdb::ConfigItem.find_by(name: '192.168.0.1')
				expect(asset).not_to be_nil
				expect(asset.serial_number).to be_nil
			ensure
				asset.destroy
			end

			it "should set probe status as active" do
				Cmdb::ConfigItem.find_by(name: @asset_params["items"][0]["Device"]["name"])&.destroy
				get_probe.update(status: Itil::Probe::STATUS[:crashed]) if get_probe.status == Itil::Probe::STATUS[:active]
				post :add_config_items, params: @asset_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json["success"].should be_eql true
				expect(get_probe.status).to be_eql(Itil::Probe::STATUS[:active])
			end

          context 'probe_and_cloud_reconciliation' do

            before_all do
              @aws_vm_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:aws_vm])
              @azure_vm_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:azure_vm])
              @vmware_vcenter_vm_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:vmware_vcenter_vm])
              @vmware_vcenter_host_vm_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:vmware_vcenter_host])
              @hardware_ci_type = Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:hardware]]
              @computer_ci_type = Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:computer]]
							@cloud_ci_data = { 'name': 'DESKTOP-HG92BSH', 'ci_type_id': @aws_vm_type.id, 'author_type': 'Cmdb::AwsDiscovery', 'level_field_attributes': { "item_id_#{@aws_vm_type.parent_ci_type}": 'INS1234TANCE' } }
							@cloud_add_device_data = probe_discovery_device_data({ model: 'VMware Virtual Platform', manufacturer: 'VMware, Inc.', CloudInfo: { instance_id: 'INS1234TANCE', provider: 'AWS' } })
            end

            it 'should follow hardware discovery flow if cloud info key is not present' do
                @request.headers['AccessKey'] = get_probe.jwt_access_key
                add_device_payload = probe_discovery_device_data
                add_device_payload['items'].last.delete(:CloudInfo)
                allow_any_instance_of(Cmdb::Client::CloudVirtualAssetDiscovery).to receive(:installed_mkp_apps).and_return({installed_mkp_apps: [{extension_details: {'display_name' => 'AWS Cloud Discovery'}}]})
                post :add_config_items, params: add_device_payload
                ci = @account.config_items.find_by(name: add_device_payload['items'][0][:Device][:name])
                expect(ci.ci_type.id).to be_eql @computer_ci_type.id
                ci.destroy
            end

            context 'd42 phase one flow' do

              before_all do
								Account.current.enable_advanced_cloud_hierarchy_migration!
								SeedFu::PopulateSeed.populate(Itil::FeatureConstants::FIXTURE_PATHS, new_cloud_hierarchy_fixtures)

								@computer = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:computer])
								@compute_aws_vm_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:compute_aws_vm])
								@compute_azure_vm_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:compute_azure_vm])
								@compute_vmware_vcenter_vm_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:compute_vmware_vcenter_vm])
								@compute_vmware_vcenter_host_vm_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:compute_vmware_vcenter_host])
							end

							after(:all) do
								Account.current.clear_advanced_cloud_hierarchy_migration!
							end

							before(:each) do
								@cloud_ci_data = { 'name': 'DESKTOP-HG92BSH', 'ci_type_id': @aws_vm_type.id, 'author_type': 'Cmdb::AwsDiscovery', 'level_field_attributes': { "item_id_#{@aws_vm_type.parent_ci_type}": 'INS1234TANCE' } }
								@cloud_add_device_data = probe_discovery_device_data({ model: 'VMware Virtual Platform', manufacturer: 'VMware, Inc.', CloudInfo: { instance_id: 'INS1234TANCE', provider: 'AWS' } })
							end

							context 'hierarchy based cases' do
								it "new sign up - asset found (update under hardware)" do
									@aws_vm_type.id
									allow_any_instance_of(Account).to receive(:itam_cloud_compute_old?).and_return(false)
									post :add_config_items, params: @cloud_add_device_data
									cloud_ci = @account.config_items.find_by(name: @cloud_add_device_data['items'][0][:Device][:name])
									expect(cloud_ci.reload.name).to be_eql(cloud_ci.name)
									expect(cloud_ci.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
									expect(cloud_ci.reload.application_installations.count).to be > 0
								end

								it "new sign up - asset not  found (create under hardware)" do
									allow_any_instance_of(Account).to receive(:itam_cloud_compute_old?).and_return(false)
									post :add_config_items, params: @cloud_add_device_data
									cloud_ci = @account.config_items.find_by(name: @cloud_add_device_data['items'][0][:Device][:name])
									expect(cloud_ci.ci_type_id).to be_eql(@compute_aws_vm_type.id)
									expect(cloud_ci.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
									expect(cloud_ci.application_installations.count).to be > 0
								end

								it "Both hierarchy present and asset found in old hierarchy (update software)" do
									allow_any_instance_of(Account).to receive(:itam_cloud_compute_old?).and_return(true)
									ci = create_config_item({ 'name': 'DESKTOP-HG92BSH', 'ci_type_id': @aws_vm_type.id, 'author_type': 'Cmdb::AwsDiscovery', 'level_field_attributes': { "item_id_#{@aws_vm_type.parent_ci_type}": 'INS1234TANCE' } })
									post :add_config_items, params: @cloud_add_device_data
									expect(ci.reload.application_installations.count).to be > 0
									expect(ci.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).not_to be_eql('Microsoft Windows 10 Enterprise')
								end

								it "Both hierarchy present and asset not found in both. Cloud customer - with cloud app installed (retry logic)" do
									allow_any_instance_of(Cmdb::Client::CloudVirtualAssetDiscovery).to receive(:installed_mkp_apps).and_return({installed_mkp_apps: [{extension_details: {'display_name' => 'AWS Cloud Discovery'}}]})
									allow_any_instance_of(Account).to receive(:itam_cloud_compute_old?).and_return(true)
									post :add_config_items, params: @cloud_add_device_data
									expect(response).to be_successful
									response_body = JSON.parse(response.body)
									expect(response_body['success']).to be_eql true
									expect(response_body['message']).to be_eql 'Criteria not matched to enqueue asset info.'
								end

								it "Both hierarchy present and asset not found in both. Cloud customer  - cloud app not installed (create under hardware)" do
									allow_any_instance_of(Cmdb::Client::CloudVirtualAssetDiscovery).to receive(:installed_mkp_apps).and_return({installed_mkp_apps: []})
									allow_any_instance_of(Account).to receive(:itam_cloud_compute_old?).and_return(true)
									post :add_config_items, params: @cloud_add_device_data
									expect(response).to be_successful
									response_body = JSON.parse(response.body)
									expect(response_body['success']).to be_eql true
									expect(response_body['message']).to be_eql 'Asset info has been enqueued successfully.'
									cloud_ci = @account.config_items.find_by(name: @cloud_add_device_data['items'][0][:Device][:name])
									expect(cloud_ci.ci_type_id).to be_eql(@compute_aws_vm_type.id)
									expect(cloud_ci.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
									expect(cloud_ci.application_installations.count).to be > 0
								end

								it 'should update software details alone via cloud discovery flow if cloud asset is found and touched by cloud discovery' do
									Cmdb::ConfigItem.destroy_all
									allow_any_instance_of(Account).to receive(:itam_cloud_compute_old?).and_return(true)
									ci = create_config_item(@cloud_ci_data)
								  @request.headers['AccessKey'] = get_probe.jwt_access_key
								  allow_any_instance_of(Cmdb::Client::CloudVirtualAssetDiscovery).to receive(:installed_mkp_apps).and_return({installed_mkp_apps: [{extension_details: {'display_name' => 'dummy app'}}]})
								  allow_any_instance_of(Cmdb::Client::CloudCiService).to receive(:asset_touched_by_cloud_discovery?).and_return(true)
								  post :add_config_items, params: @cloud_add_device_data
								  expect(ci.reload.name).not_to be_eql @cloud_add_device_data['items'][0][:Device][:name] # through cloud discovery flow asset will not be updated
								  expect(ci.application_installations.count).to be > 0
								  ci.destroy
								end

								it 'should both level_fields attributes and update software details if  asset is found and not touched by cloud discovery' do
									allow_any_instance_of(Account).to receive(:itam_cloud_compute_old?).and_return(true)
									test_asset_name, test_asset_item_id = "Test_Cloud_asset_#{Time.now.to_i}", "i-#{Time.now.to_i}"
								  aws_asset_data = { 'name': test_asset_name, 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "item_id_#{@computer.id}": test_asset_item_id } }
								  add_device_payload = probe_discovery_device_data({ name: test_asset_name, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: test_asset_item_id, provider: 'AWS' } })  # os field of cloud asset should be updated by probe
								  ci = create_config_item(aws_asset_data)
								  @request.headers['AccessKey'] = get_probe.jwt_access_key
								  allow_any_instance_of(Cmdb::Client::CloudVirtualAssetDiscovery).to receive(:installed_mkp_apps).and_return({installed_mkp_apps: [{extension_details: {'display_name' => 'dummy app'}}]})
								  post :add_config_items, params: add_device_payload
									expect(ci.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
								  expect(ci.application_installations.count).to be > 0
								  ci.destroy
								end

								it 'should update the name if asset is found if alias_name is matched' do
								  test_asset_name, test_asset_item_id = 'Test_cloud_asset', "i-#{Time.now.to_i}"
								  aws_asset_data = { 'name': test_asset_name, 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "item_id_#{@computer.id}": test_asset_item_id } }
								  test_updated_name = 'Test_updated_cloud_asset'
								  add_device_payload = probe_discovery_device_data({ name: test_updated_name, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: test_asset_item_id, provider: 'AWS' } })  # os field of cloud asset should be updated by probe
								  ci = create_config_item(aws_asset_data)
								  @request.headers['AccessKey'] = get_probe.jwt_access_key
								  allow_any_instance_of(Cmdb::Client::CloudCiService).to receive(:overwrite_asset_name?).and_return(true)
								  allow_any_instance_of(Cmdb::Client::CloudVirtualAssetDiscovery).to receive(:installed_mkp_apps).and_return({installed_mkp_apps: [{extension_details: {'display_name' => 'dummy app'}}]})
								  post :add_config_items, params: add_device_payload
								  expect(ci.reload.name).to be_eql(test_updated_name)
								  ci.destroy
								end

								it 'should not update the name if asset is found if alias_name is not matched' do
								  test_asset_name, test_asset_item_id = "Test_Cloud_asset_#{Time.now.to_i}", "i-#{Time.now.to_i}"
								  aws_asset_data = { 'name': test_asset_name, 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "item_id_#{@computer.id}": test_asset_item_id } }
								  test_updated_name = "Test_updated_cloud_asset_#{Time.now.to_i}"
								  add_device_payload = probe_discovery_device_data({ name: test_updated_name, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: test_asset_item_id, provider: 'AWS' } })  # os field of cloud asset should be updated by probe
								  ci = create_config_item(aws_asset_data)
								  @request.headers['AccessKey'] = get_probe.jwt_access_key
								  allow_any_instance_of(Cmdb::Client::CloudCiService).to receive(:overwrite_asset_name?).and_return(false)
								  allow_any_instance_of(Cmdb::Client::CloudVirtualAssetDiscovery).to receive(:installed_mkp_apps).and_return({installed_mkp_apps: [{extension_details: {'display_name' => 'dummy app'}}]})
								  post :add_config_items, params: add_device_payload
								  expect(ci.reload.name).not_to be_eql(test_updated_name)
								  ci.destroy
								end

								it 'should update azure vm asset if cloud info is not present but vm is identified by uuid' do
								  uuid = 'abc123'
								  test_asset_name = "test_azure_asset_#{Time.now.to_i}"
								  azure_asset_data = { 'name': test_asset_name, 'ci_type_id': @compute_azure_vm_type.id, 'author_type': 'Cmdb::AzureDiscovery', 'level_field_attributes': { "item_id_#{@computer.id}": uuid } }
								  azure_asset = create_config_item(azure_asset_data)
								  add_device_payload = probe_discovery_device_data({ name: test_asset_name, uuid: uuid, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'} })
								  post :add_config_items, params: add_device_payload
								  expect(azure_asset.reload.application_installations.count).to be > 0
								  azure_asset.destroy
								end

								it 'should create hardware asset when the cloud info is present and asset is not present' do
								  @request.headers['AccessKey'] = get_probe.jwt_access_key
								  post :add_config_items, params: @cloud_add_device_data
								  ci  = Cmdb::ConfigItem.find_by(name: @cloud_add_device_data['items'][0][:Device][:name])
									expect(ci.ci_type_id).to be_eql(@compute_aws_vm_type.id)
								  ci.destroy
								end

								it 'should not update software details via cloud discovery flow if cloud asset is found but discovery is disabled' do
									allow_any_instance_of(Account).to receive(:itam_cloud_compute_old?).and_return(true)
									disabled_cloud_ci_data = @cloud_ci_data.deep_dup
								  disabled_cloud_ci_data[:is_discovery_enabled] = false
								  ci = create_config_item(disabled_cloud_ci_data)
								  @request.headers['AccessKey'] = get_probe.jwt_access_key
								  allow_any_instance_of(Cmdb::Client::CloudVirtualAssetDiscovery).to receive(:installed_mkp_apps).and_return({installed_mkp_apps: [{extension_details: {'display_name' => 'AWS Cloud Discovery'}}]})
								  post :add_config_items, params: @cloud_add_device_data
								  expect(ci.reload.name).not_to be_eql @cloud_add_device_data['items'][0][:Device][:name]
								  expect(ci.application_installations.count).to be_eql(0)
								  ci.destroy
								end

								it 'should update vmware vcenter cloud asset via cloud discovery flow even if cloud info is not present but cloud asset is matched by identifer digest' do
									allow_any_instance_of(Account).to receive(:itam_cloud_compute_old?).and_return(true)
									test_asset_name, serial_number, mac_address, uuid = "test_asset_name_#{Time.now.to_i}", "serial_#{Time.now.to_i}", "192.168.5.14", "abc-123"
								  test_item_id = 'i-29832acds'
								  test_cloud_asset = @account.config_items.create({ name: test_asset_name, ci_type_id: @vmware_vcenter_vm_type.id, author_type: 'Itil::Probe', level_field_attributes: { "item_id_#{@vmware_vcenter_vm_type.parent_ci_type}" => test_item_id }, from_discovery: true, identifier_hash: Asset::AssetMd5HashGenerator.call([serial_number, mac_address, uuid, Cmdb::CiType.cloud.ref_id]) })
								  @request.headers['AccessKey'] = get_probe.jwt_access_key
								  post :add_config_items, params: probe_discovery_device_data({ name: test_asset_name, uuid: uuid, serial_number: serial_number, Components: { interface: [ {mac_address: mac_address} ] }, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'} })
								  expect(test_cloud_asset.reload.application_installations.count).to be > 0
								  test_cloud_asset.destroy
								end

								it 'should update aws cloud asset via cloud discovery flow even if cloud info is not present but cloud asset is matched by identifer digest' do
									allow_any_instance_of(Account).to receive(:itam_cloud_compute_old?).and_return(true)
									test_asset_name, serial_number, mac_address, uuid = "test_asset_name_#{Time.now.to_i}", "serial_#{Time.now.to_i}", "192.168.5.14", "abc-123"
								  test_item_id = 'i-29832acds'
								  test_cloud_asset = @account.config_items.create({ name: test_asset_name, alias_name: "#{test_asset_name}_#{@account.id}", ci_type_id: @aws_vm_type.id, author_type: 'Itil::Probe', level_field_attributes: { "item_id_#{@aws_vm_type.parent_ci_type}" => test_item_id }, from_discovery: true, identifier_hash: Asset::AssetMd5HashGenerator.call([serial_number, mac_address, uuid, Cmdb::CiType.cloud.ref_id]) })
								  @request.headers['AccessKey'] = get_probe.jwt_access_key
								  post :add_config_items, params: probe_discovery_device_data({ name: test_asset_name, uuid: uuid, serial_number: serial_number, model: 'amazon aws', manufacturer: 'aws', Components: { interface: [ {mac_address: mac_address} ] }, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}})
								  expect(test_cloud_asset.reload.application_installations.count).to be > 0
								  test_cloud_asset.destroy
								end

								it 'should update azure cloud asset via cloud discovery flow even if cloud info is not present but cloud asset is matched by identifer digest' do
									allow_any_instance_of(Account).to receive(:itam_cloud_compute_old?).and_return(true)
									test_asset_name, serial_number, mac_address, uuid = "test_asset_name_#{Time.now.to_i}", "serial_#{Time.now.to_i}", "192.168.5.14", "abc-123"
								  test_item_id = 'i-29832acds1'
								  test_cloud_asset = @account.config_items.create({ name: test_asset_name, alias_name: "#{test_asset_name}_#{@account.id}", ci_type_id: @azure_vm_type.id, author_type: 'Itil::Probe', level_field_attributes: { "item_id_#{@azure_vm_type.parent_ci_type}" => test_item_id }, from_discovery: true, identifier_hash: Asset::AssetMd5HashGenerator.call([serial_number, mac_address, uuid, Cmdb::CiType.cloud.ref_id]) })
								  @request.headers['AccessKey'] = get_probe.jwt_access_key
								  post :add_config_items, params: probe_discovery_device_data({ name: test_asset_name, uuid: uuid, serial_number: serial_number, model: 'microsoft azure', manufacturer: 'microsoft', Components: { interface: [ {mac_address: mac_address} ] }, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}})
								  expect(test_cloud_asset.reload.application_installations.count).to be > 0
								  test_cloud_asset.destroy
								end

								it 'should ignore the payload if cloud info is present and more than one vmware vcenter asset is found' do
									test_vm_bios_id = "Vmabcd"
									vcenter_assets = []
									2.times do |i|
										vcenter_asset_data = { 'name': "Test_vcenter_asset_#{i}_#{Time.now.to_i}", 'ci_type_id': @vmware_vcenter_vm_type.id, 'author_type': 'Cmdb::VMwareVCenterDiscovery', 'level_field_attributes': { "bios_uuid_#{@vmware_vcenter_vm_type.id}": test_vm_bios_id } }
										vcenter_assets << create_config_item(vcenter_asset_data)
									end
									@request.headers['AccessKey'] = get_probe.jwt_access_key
									probe_payload = probe_discovery_device_data({ model: 'VMware Virtual Platform', manufacturer: 'VMware, Inc.', CloudInfo: { instance_id: test_vm_bios_id, provider: 'VMWARE_VCENTER' } })
									post :add_config_items, params: probe_payload
									vcenter_assets.each do |asset|
										expect(asset.reload.application_installations.count).to be_eql(0)
									end
									vcenter_assets.each(& :destroy)
								end

								it 'should set provider value as VMWARE VCENTER when vmware vcenter vm is created' do
								  test_asset_name, test_vm_bios_id = "Vmware-asset-#{Time.now.to_i}", "Vmabcd-#{Time.now.to_i}"
								  probe_payload = probe_discovery_device_data({ name: test_asset_name, serial_number: 'snoa1b2c3-vmwarevcenter', model: 'VMware Virtual Platform', manufacturer: 'VMware, Inc.', CloudInfo: { instance_id: test_vm_bios_id, provider: 'VMWARE_VCENTER' } })
								  post :add_config_items, params: probe_payload
								  ci  = Cmdb::ConfigItem.find_by(name: probe_payload['items'][0][:Device][:name])
								  expect(ci.ci_type_id).to be_eql(@compute_vmware_vcenter_vm_type.id)
								  expect(ci.cmdb_ci_level_1_field.safe_send(Cmdb::CiLevel_1Field.compute_provider_type_field)).to be_eql('VMWARE VCENTER')
								  ci.destroy
								end

								it 'should follow hardware discovery flow even if cloud info present but cloud asset is not found and hardware asset is matched by identifer digest' do
									test_asset_name, serial_number, mac_address, uuid = "test_asset_name_#{Time.now.to_i}", "serial_#{Time.now.to_i}", "192.168.5.14", "abc-123"
								  test_hardware_asset = create_config_item({ name: test_asset_name, ci_type_id: @computer_ci_type.id, level_field_attributes: { "serial_number_#{@hardware_ci_type.id}": serial_number, "mac_address_#{@computer_ci_type.id}": mac_address, "uuid_#{@computer_ci_type.id}": uuid } })
								  test_item_id = 'i-29832acds'
									add_device_payload = probe_discovery_device_data({ name: test_asset_name, uuid: uuid, serial_number: serial_number, Components: { interface: [ {mac_address: mac_address} ] }, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: {instance_id: test_item_id, provider: 'AWS'} })
									@request.headers['AccessKey'] = get_probe.jwt_access_key
								  post :add_config_items, params: add_device_payload
								  cloud_asset_by_item_id = Cmdb::ConfigItem.active.joins(:cmdb_ci_level_1_field).where({ Cmdb::CiLevel_1Field.compute_cloud_item_id_table_column => test_item_id, ci_type_id: @compute_aws_vm_type.subtree_ids }).first
								  expect(cloud_asset_by_item_id).to be_nil
								  test_hardware_asset.destroy
								end

								it 'should create asset for vmware host if cloud info is present and asset is not found' do
									asset_name = "fs-vm-server_#{Time.now.to_i}"
								  vmware_asset_params = { "items" => [{   "Device" => {"name" => asset_name, "serial_number" => "TESTVM123", "model" => "PowerEdge R530", "manufacturer" => "VMware, Inc.", "type" => "vmware server", "logical_cpu" => "24", "nic_count" => "4"},
								                                          "ComputerInfo" => {"total_physical_memory" => "127.91 GB"},
								                                          "OperatingSystem" => {"os" => "VMware ESXi", "os_version" => "6.5.0"},
								                                          "Components" => {"processor" => [{"model" => "Intel(R) Xeon(R) CPU E5-2620 v3 @ 2.40GHz", "manufacturer" => "Dell Inc.", "cpu_speed" => "2.34 GHz", "no_of_cores" => "12", "socket" => "2", "cores_per_socket" => "6", "logical_processor" => "24", "hyperthread" => "Active"}], "datastore" => [{"name" => "FS-DC-DTS-102", "type" => "VMFS", "capacity" => "3901 GB", "freespace" => "156.43 GB", "location" => "/vmfs/volumes/55535534-f978eed5-c88e-44a84223fb5d"}]},
								                                          "virtual_machines" => [{"name" => "FService-Ubuntu-16.04", "ip" => "", "os" => "Ubuntu Linux (64-bit)", "uuid" => "564de541-737c-9397-5cff-fd175b31ff0f", "cpu_reservation" => "0 GHz", "cpu_limit" => "unlimited", "cpu_shares" => "1000", "cpu_level" => "normal", "memory_reservation" => "0 GB", "memory_limit" => "unlimited", "memory_shares" => "10240", "memory_level" => "normal"}, {"name" => "FS-WIN8DOT1-64", "ip" => "", "os" => "Microsoft Windows Server 2008 R2 (64-bit)", "uuid" => "564d73a8-5558-4767-e7ce-2a3d0b9d5d45", "cpu_reservation" => "0 GHz", "cpu_limit" => "unlimited", "cpu_shares" => "1000", "cpu_level" => "normal", "memory_reservation" => "0 GB", "memory_limit" => "unlimited", "memory_shares" => "40960", "memory_level" => "normal"}],
								                                          "CloudInfo" => {"instance_id" => "abc", "provider" => "VMWARE_VCENTER"}
								                                      }], "probe" => {} }
								  @request.headers['AccessKey'] = get_probe.jwt_access_key
								  post :add_config_items, params: vmware_asset_params
								  asset = Cmdb::ConfigItem.find_by(name: asset_name)
								  expect(asset.ci_type.id).to be_eql @compute_vmware_vcenter_host_vm_type.id
								  asset.cmdb_virtual_machine.should_not be_nil
								  asset.cmdb_virtual_machine.data_set.first[1]["name"].should be_eql vmware_asset_params["items"][0]["virtual_machines"][0]["name"]
								  asset.destroy
								end

								it 'should follow cloud discovery flow and update software installations for vmware host if cloud info is present' do
									allow_any_instance_of(Account).to receive(:itam_cloud_compute_old?).and_return(true)
									test_asset_name, test_item_id, test_bios_uuid = "fs-vm-host_#{Time.now.to_i}", "vmware-item_id-#{Time.now.to_i}", "vmware-bios_uuid-#{Time.now.to_i}"
									test_cloud_asset = @account.config_items.create({ name: test_asset_name, alias_name: "#{test_asset_name}_#{@account.id}", ci_type_id: @vmware_vcenter_host_vm_type.id, author_type: 'Cmdb::VMwareVCenterDiscovery', level_field_attributes: { "bios_uuid_#{@vmware_vcenter_host_vm_type.id}" => test_bios_uuid, "item_id_#{@aws_vm_type.parent_ci_type}" => test_item_id }, from_cloud_discovery: true })
								  vmware_asset_params = { "items" => [{   "Device" => {"name" => test_asset_name, "serial_number" => "TESTVM123", "model" => "PowerEdge R530", "manufacturer" => "VMware, Inc.", "type" => "vmware server", "logical_cpu" => "24", "nic_count" => "4"},
								                                          "ComputerInfo" => {"total_physical_memory" => "127.91 GB"},
								                                          "OperatingSystem" => {"os" => "VMware ESXi", "os_version" => "6.5.0"},
								                                          "Components" => {"processor" => [{"model" => "Intel(R) Xeon(R) CPU E5-2620 v3 @ 2.40GHz", "manufacturer" => "Dell Inc.", "cpu_speed" => "2.34 GHz", "no_of_cores" => "12", "socket" => "2", "cores_per_socket" => "6", "logical_processor" => "24", "hyperthread" => "Active"}], "datastore" => [{"name" => "FS-DC-DTS-102", "type" => "VMFS", "capacity" => "3901 GB", "freespace" => "156.43 GB", "location" => "/vmfs/volumes/55535534-f978eed5-c88e-44a84223fb5d"}]},
								                                          "Softwares" => { "applications" => [{ "softwareLocation" => "", "softwarePublisher" => "VMWare", "softwareName" => "VmWare", "softwareInstallDate" => "20230315", "softwareVersion" => "2.0.1245.0", "operatingSystem" => "false"}]},
								                                          "virtual_machines" => [{"name" => "FService-Ubuntu-16.04", "ip" => "", "os" => "Ubuntu Linux (64-bit)", "uuid" => "564de541-737c-9397-5cff-fd175b31ff0f", "cpu_reservation" => "0 GHz", "cpu_limit" => "unlimited", "cpu_shares" => "1000", "cpu_level" => "normal", "memory_reservation" => "0 GB", "memory_limit" => "unlimited", "memory_shares" => "10240", "memory_level" => "normal"}, {"name" => "FS-WIN8DOT1-64", "ip" => "", "os" => "Microsoft Windows Server 2008 R2 (64-bit)", "uuid" => "564d73a8-5558-4767-e7ce-2a3d0b9d5d45", "cpu_reservation" => "0 GHz", "cpu_limit" => "unlimited", "cpu_shares" => "1000", "cpu_level" => "normal", "memory_reservation" => "0 GB", "memory_limit" => "unlimited", "memory_shares" => "40960", "memory_level" => "normal"}],
								                                          "CloudInfo" => {"instance_id" => test_bios_uuid, "provider" => "VMWARE_VCENTER"}
								                                      }], "probe" => {} }
								  @request.headers['AccessKey'] = get_probe.jwt_access_key
								  allow_any_instance_of(Cmdb::Client::CloudCiService).to receive(:asset_touched_by_cloud_discovery?).and_return(true)
								  post :add_config_items, params: vmware_asset_params
								  test_cloud_asset.reload
								  expect(test_cloud_asset.cmdb_ci_level_1_field&.send(Cmdb::CiLevel_1Field.vm_state_field)).to be_nil
								  expect(test_cloud_asset.application_installations.count).to be > 0
								  test_cloud_asset.destroy
								end

								it 'should update computer type asset if cloud properties are not present in payload' do
									serial_number = "sno_#{Time.zone.now}"
									test_asset_name = "Test_Cloud_asset_#{Time.now.to_i}"
									computer_asset = create_config_item({ 'name': test_asset_name, 'ci_type_id': @computer.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "serial_number_#{@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id}": serial_number } })
									add_device_payload = probe_discovery_device_data({ name: test_asset_name, serial_number: serial_number, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: '', provider: '' } })
									@request.headers['AccessKey'] = get_probe.jwt_access_key
									post :add_config_items, params: add_device_payload
									expect(computer_asset.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
									expect(computer_asset.application_installations.count).to be > 0
									computer_asset.destroy
								end

								it 'should update computer type asset if cloud properties are present in payload and only computer type asset is available' do
									serial_number = "sno_#{Time.zone.now}"
									test_asset_name = "Test_Cloud_asset_#{Time.now.to_i}"
									computer_asset = create_config_item({ 'name': test_asset_name, 'ci_type_id': @computer.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "serial_number_#{@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id}": serial_number } })
									add_device_payload = probe_discovery_device_data({ name: test_asset_name, serial_number: serial_number, model: 'Vmware', OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: '', provider: '' } })
									@request.headers['AccessKey'] = get_probe.jwt_access_key
									post :add_config_items, params: add_device_payload
									expect(computer_asset.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
									expect(computer_asset.application_installations.count).to be > 0
									computer_asset.destroy
								end

								it 'should not create computer type asset if cloud properties is present in payload but instance_id is absent' do
									serial_number = "sno_#{Time.zone.now}"
									add_device_payload = probe_discovery_device_data({ name: 'Test-asset', serial_number: serial_number,  model: 'Vmware', OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: '', provider: '' } })
									expect(Rails.logger).to receive(:error).with(/Ignoring the asset payload as instance id is absent but cloud info present/)
									@request.headers['AccessKey'] = get_probe.jwt_access_key
									post :add_config_items, params: add_device_payload
								end

								it 'should update asset when found by serial number' do
									test_asset_name, test_asset_item_id = "aws_#{Time.now.to_i}", "item_id-#{Time.now.to_i}"
									serial_number = "sno_#{Time.zone.now}"
									compute_aws_asset = create_config_item({ 'name': test_asset_name, 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "item_id_#{@computer.id}": test_asset_item_id, "serial_number_#{@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id}": serial_number } })
									compute_aws_asset.source_mappings.create(source_id: Cmdb::ConfigItemSource.find_by(value: Cmdb::CmdbHelper::AUTHORS_LABEL[Cmdb::CmdbHelper::AWS_DISCOVERY_AUTHOR]).choice_id)
									add_device_payload = probe_discovery_device_data({ name: 'updated-name', serial_number: serial_number, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: '', provider: '' }, 'Softwares': { applications: [{ 'softwareLocation': '', 'softwarePublisher': 'Amazon Web Services', 'softwareName': 'Amazon EC2Launch', 'softwareInstallDate': '20230315', 'softwareVersion': '2.0.1245.0', 'operatingSystem': 'false'}, { 'softwareLocation': '', 'softwarePublisher': 'ifm electronic', 'softwareName': 'ifm moneo timeseries store', 'softwareInstallDate': '20231220', 'softwareVersion': '2.3.0', 'operatingSystem': 'false'}]} })
									@request.headers['AccessKey'] = get_probe.jwt_access_key
									post :add_config_items, params: add_device_payload
									expect(compute_aws_asset.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
									expect(compute_aws_asset.application_installations.count).to be > 0
									compute_aws_asset.destroy
								end

								it 'should update asset touched by cloud if more than one asset found by serial number' do
									serial_number = "sno_#{Time.zone.now}"
									compute_aws_asset1 = create_config_item({ 'name': 'test-asset-1', 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "item_id_#{@computer.id}": '', "serial_number_#{@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id}": serial_number } })
									compute_aws_asset1.source_mappings.create(source_id: Cmdb::ConfigItemSource.find_by(value: Cmdb::CmdbHelper::AUTHORS_LABEL[Cmdb::CmdbHelper::AWS_DISCOVERY_AUTHOR]).choice_id)
									compute_aws_asset2 = create_config_item({ 'name': 'test-asset-2', 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe' })
									compute_aws_asset2.cmdb_ci_level_0_field.string_ci_02 = serial_number
									compute_aws_asset2.cmdb_ci_level_0_field.save
									add_device_payload = probe_discovery_device_data({ name: 'test-asset-1', serial_number: serial_number, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: '', provider: '' }, 'Softwares': { applications: [{ 'softwareLocation': '', 'softwarePublisher': 'Amazon Web Services', 'softwareName': 'Amazon EC2Launch', 'softwareInstallDate': '20230315', 'softwareVersion': '2.0.1245.0', 'operatingSystem': 'false'}, { 'softwareLocation': '', 'softwarePublisher': 'ifm electronic', 'softwareName': 'ifm moneo timeseries store', 'softwareInstallDate': '20231220', 'softwareVersion': '2.3.0', 'operatingSystem': 'false'}]} })
									@request.headers['AccessKey'] = get_probe.jwt_access_key
									post :add_config_items, params: add_device_payload
									expect(compute_aws_asset1.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
									expect(compute_aws_asset1.application_installations.count).to be > 0
								end

								it 'should ignore payload if instance_id is not present in payload but more than one compute type asset found by serial number' do
									serial_number = "sno_#{Time.zone.now}"
									compute_aws_asset1 = create_config_item({ 'name': 'test-asset-1', 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "item_id_#{@computer.id}": '', "serial_number_#{@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id}": serial_number } })
									compute_aws_asset1.source_mappings.create(source_id: Cmdb::ConfigItemSource.find_by(value: Cmdb::CmdbHelper::AUTHORS_LABEL[Cmdb::CmdbHelper::AWS_DISCOVERY_AUTHOR]).choice_id)
									compute_aws_asset2 = create_config_item({ 'name': 'test-asset-2', 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe' })
									compute_aws_asset2.cmdb_ci_level_0_field.string_ci_02 = serial_number
									compute_aws_asset2.cmdb_ci_level_0_field.save
									compute_aws_asset2.source_mappings.create(source_id: Cmdb::ConfigItemSource.find_by(value: Cmdb::CmdbHelper::AUTHORS_LABEL[Cmdb::CmdbHelper::AWS_DISCOVERY_AUTHOR]).choice_id)
									add_device_payload = probe_discovery_device_data({ name: 'test-asset-1', serial_number: serial_number, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: '', provider: '' }, 'Softwares': { applications: [{ 'softwareLocation': '', 'softwarePublisher': 'Amazon Web Services', 'softwareName': 'Amazon EC2Launch', 'softwareInstallDate': '20230315', 'softwareVersion': '2.0.1245.0', 'operatingSystem': 'false'}, { 'softwareLocation': '', 'softwarePublisher': 'ifm electronic', 'softwareName': 'ifm moneo timeseries store', 'softwareInstallDate': '20231220', 'softwareVersion': '2.3.0', 'operatingSystem': 'false'}]} })
									expect(Rails.logger).to receive(:error).with(/Ignoring the asset payload as more than one cloud discovered assets found with same serial number/)
									@request.headers['AccessKey'] = get_probe.jwt_access_key
									post :add_config_items, params: add_device_payload
									compute_aws_asset1.destroy
									compute_aws_asset2.destroy
								end

								it 'should process by hardware asset discovery if more than one asset found by serial number and not touched by cloud' do
									serial_number = "sno_#{Time.zone.now}"
									compute_aws_asset1 = create_config_item({ 'name': 'test-asset-1', 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "item_id_#{@computer.id}": '', "serial_number_#{@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id}": serial_number } })
									compute_aws_asset2 = create_config_item({ 'name': 'test-asset-2', 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe' })
									compute_aws_asset2.cmdb_ci_level_0_field.string_ci_02 = serial_number
									compute_aws_asset2.cmdb_ci_level_0_field.save
									add_device_payload = probe_discovery_device_data({ name: 'test-asset-1', serial_number: serial_number, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: '', provider: '' }, 'Softwares': { applications: [{ 'softwareLocation': '', 'softwarePublisher': 'Amazon Web Services', 'softwareName': 'Amazon EC2Launch', 'softwareInstallDate': '20230315', 'softwareVersion': '2.0.1245.0', 'operatingSystem': 'false'}, { 'softwareLocation': '', 'softwarePublisher': 'ifm electronic', 'softwareName': 'ifm moneo timeseries store', 'softwareInstallDate': '20231220', 'softwareVersion': '2.3.0', 'operatingSystem': 'false'}]} })
									@request.headers['AccessKey'] = get_probe.jwt_access_key
									post :add_config_items, params: add_device_payload
									expect(compute_aws_asset1.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
									expect(compute_aws_asset1.application_installations.count).to be > 0
									compute_aws_asset1.destroy
									compute_aws_asset2.destroy
								end

								it 'should update computer asset if instance_id is not present in payload and no compute asset found with cloud source' do
									test_asset_name, test_asset_item_id = "aws_#{Time.now.to_i}", "item_id-#{Time.now.to_i}"
									serial_number = "sno_#{Time.zone.now}"
									compute_aws_asset = create_config_item({ 'name': test_asset_name, 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "item_id_#{@computer.id}": test_asset_item_id, "serial_number_#{@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id}": serial_number } })
									add_device_payload = probe_discovery_device_data({ name: test_asset_name, serial_number: serial_number, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: '', provider: '' }, 'Softwares': { applications: [{ 'softwareLocation': '', 'softwarePublisher': 'Amazon Web Services', 'softwareName': 'Amazon EC2Launch', 'softwareInstallDate': '20230315', 'softwareVersion': '2.0.1245.0', 'operatingSystem': 'false'}, { 'softwareLocation': '', 'softwarePublisher': 'ifm electronic', 'softwareName': 'ifm moneo timeseries store', 'softwareInstallDate': '20231220', 'softwareVersion': '2.3.0', 'operatingSystem': 'false'}]} })
									@request.headers['AccessKey'] = get_probe.jwt_access_key
									post :add_config_items, params: add_device_payload
									expect(compute_aws_asset.reload.cmdb_ci_level_0_field.read_attribute(Cmdb::CiLevel_0Field.serial_number_field)).to be_eql(serial_number)
									expect(compute_aws_asset.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
									expect(compute_aws_asset.application_installations.count).to be > 0
									compute_aws_asset.destroy
								end

								it 'should update asset when found by hostname' do
									test_asset_name, test_asset_item_id = "aws_#{Time.now.to_i}", "item_id-#{Time.now.to_i}"
									compute_aws_asset = create_config_item({ 'name': test_asset_name, 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "item_id_#{@computer.id}": test_asset_item_id, "serial_number_#{@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id}": "sno_#{Time.now.to_i}", "hostname_#{@computer.id}": test_asset_name }})
									compute_aws_asset.source_mappings.create(source_id: Cmdb::ConfigItemSource.find_by(value: Cmdb::CmdbHelper::AUTHORS_LABEL[Cmdb::CmdbHelper::AWS_DISCOVERY_AUTHOR]).choice_id)
									add_device_payload = probe_discovery_device_data({ name: test_asset_name, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: 'dummy', provider: 'AWS' }, 'Softwares': { applications: [{ 'softwareLocation': '', 'softwarePublisher': 'Amazon Web Services', 'softwareName': 'Amazon EC2Launch', 'softwareInstallDate': '20230315', 'softwareVersion': '2.0.1245.0', 'operatingSystem': 'false'}, { 'softwareLocation': '', 'softwarePublisher': 'ifm electronic', 'softwareName': 'ifm moneo timeseries store', 'softwareInstallDate': '20231220', 'softwareVersion': '2.3.0', 'operatingSystem': 'false'}]} })
									@request.headers['AccessKey'] = get_probe.jwt_access_key
									post :add_config_items, params: add_device_payload
									expect(compute_aws_asset.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
									expect(compute_aws_asset.application_installations.count).to be > 0
									compute_aws_asset.destroy
								end

								it 'should update asset touched by cloud if more than one asset found by serial number' do
									hostname = "asset_#{Time.now.to_i}"
									compute_aws_asset1 = create_config_item({ 'name': hostname, 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "item_id_#{@computer.id}": '', "hostname_#{@computer.id}": hostname } })
									compute_aws_asset1.source_mappings.create(source_id: Cmdb::ConfigItemSource.find_by(value: Cmdb::CmdbHelper::AUTHORS_LABEL[Cmdb::CmdbHelper::AWS_DISCOVERY_AUTHOR]).choice_id)
									create_config_item({ 'name': hostname, 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "hostname_#{@computer.id}": hostname } })
									add_device_payload = probe_discovery_device_data({ name: hostname, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: '', provider: 'AWS' }, 'Softwares': { applications: [{ 'softwareLocation': '', 'softwarePublisher': 'Amazon Web Services', 'softwareName': 'Amazon EC2Launch', 'softwareInstallDate': '20230315', 'softwareVersion': '2.0.1245.0', 'operatingSystem': 'false'}, { 'softwareLocation': '', 'softwarePublisher': 'ifm electronic', 'softwareName': 'ifm moneo timeseries store', 'softwareInstallDate': '20231220', 'softwareVersion': '2.3.0', 'operatingSystem': 'false'}]} })
									@request.headers['AccessKey'] = get_probe.jwt_access_key
									post :add_config_items, params: add_device_payload
									expect(compute_aws_asset1.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
									expect(compute_aws_asset1.application_installations.count).to be > 0
								end

								it 'should ignore payload if instance_id is not present in payload but more than one compute type asset found by hostname' do
									hostname = "asset_#{Time.now.to_i}"
									compute_aws_asset1 = create_config_item({ 'name': hostname, 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "item_id_#{@computer.id}": '', "hostname_#{@computer.id}": hostname } })
									compute_aws_asset1.source_mappings.create(source_id: Cmdb::ConfigItemSource.find_by(value: Cmdb::CmdbHelper::AUTHORS_LABEL[Cmdb::CmdbHelper::AWS_DISCOVERY_AUTHOR]).choice_id)
									compute_aws_asset2 = create_config_item({ 'name': hostname, 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "hostname_#{@computer.id}": hostname } })
									compute_aws_asset2.source_mappings.create(source_id: Cmdb::ConfigItemSource.find_by(value: Cmdb::CmdbHelper::AUTHORS_LABEL[Cmdb::CmdbHelper::AWS_DISCOVERY_AUTHOR]).choice_id)
									add_device_payload = probe_discovery_device_data({ name: hostname, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: '', provider: 'AWS' }, 'Softwares': { applications: [{ 'softwareLocation': '', 'softwarePublisher': 'Amazon Web Services', 'softwareName': 'Amazon EC2Launch', 'softwareInstallDate': '20230315', 'softwareVersion': '2.0.1245.0', 'operatingSystem': 'false'}, { 'softwareLocation': '', 'softwarePublisher': 'ifm electronic', 'softwareName': 'ifm moneo timeseries store', 'softwareInstallDate': '20231220', 'softwareVersion': '2.3.0', 'operatingSystem': 'false'}]} })
									add_device_payload["items"].first[:Device].delete(:serial_number)
									expect(Rails.logger).to receive(:error).with(/Ignoring the asset payload as more than one asset found with same hostname/)
									@request.headers['AccessKey'] = get_probe.jwt_access_key
									post :add_config_items, params: add_device_payload
									compute_aws_asset1.destroy
									compute_aws_asset2.destroy
								end

								it 'should process by hardware asset discovery if more than one asset found by hostname and not touched by cloud' do
									hostname = "asset_#{Time.now.to_i}"
									create_config_item({ 'name': hostname, 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "item_id_#{@computer.id}": '', "hostname_#{@computer.id}": hostname } })
									create_config_item({ 'name': hostname, 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "hostname_#{@computer.id}": hostname } })
									add_device_payload = probe_discovery_device_data({ name: hostname, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: '', provider: '' }, 'Softwares': { applications: [{ 'softwareLocation': '', 'softwarePublisher': 'Amazon Web Services', 'softwareName': 'Amazon EC2Launch', 'softwareInstallDate': '20230315', 'softwareVersion': '2.0.1245.0', 'operatingSystem': 'false'}, { 'softwareLocation': '', 'softwarePublisher': 'ifm electronic', 'softwareName': 'ifm moneo timeseries store', 'softwareInstallDate': '20231220', 'softwareVersion': '2.3.0', 'operatingSystem': 'false'}]} })
									@request.headers['AccessKey'] = get_probe.jwt_access_key
									post :add_config_items, params: add_device_payload
									expect(response).to be_successful
								end

								it 'should process via hardware ci when name not present in payload' do
									add_device_payload = probe_discovery_device_data({ name: '', OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: 'dummy', provider: 'AWS' }, 'Softwares': { applications: [{ 'softwareLocation': '', 'softwarePublisher': 'Amazon Web Services', 'softwareName': 'Amazon EC2Launch', 'softwareInstallDate': '20230315', 'softwareVersion': '2.0.1245.0', 'operatingSystem': 'false'}, { 'softwareLocation': '', 'softwarePublisher': 'ifm electronic', 'softwareName': 'ifm moneo timeseries store', 'softwareInstallDate': '20231220', 'softwareVersion': '2.3.0', 'operatingSystem': 'false'}]} })
									@request.headers['AccessKey'] = get_probe.jwt_access_key
									post :add_config_items, params: add_device_payload
									expect(response).to be_successful
								end

								it "should change asset type when asset type associated with product is one of its sub types" do
									model_name = "Win_#{Time.now.to_i}"
									product = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:desktop]).products.create(name: model_name, manufacturer: 'Microsoft' )
									product.save!
									asset_name = "asset_#{Time.now.to_i}"
									params = probe_discovery_device_data({name: asset_name, model: model_name, manufacturer: 'Microsoft', serial_number: "#{Time.now.to_i}"})
									params["items"].first.delete(:CloudInfo)
									post :add_config_items, params: params
									ci = @account.config_items.find_by(name: asset_name)
									expect(ci.ci_type_id).to be_eql(@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:desktop]).id)
									expect(ci.application_installations.count).to be > 0
									expect(ci.cmdb_ci_level_0_field.bigint_ci_01).to be_eql(product.id)
								end

								it "should create product if product is not already available" do
									allow_any_instance_of(Cmdb::CiType).to receive(:disabled).and_return(true)
									model_name = "Win_#{Time.now.to_i}"
									Itil::Product.delete_all
									asset_name = "asset_#{Time.now.to_i}"
									params = probe_discovery_device_data({name: asset_name, model: model_name, manufacturer: 'Microsoft', serial_number: "#{Time.now.to_i}"})
									params["items"].first.delete(:CloudInfo)
									post :add_config_items, params: params
									product = Itil::Product.find_by(name: model_name)
									ci = @account.config_items.find_by(name: asset_name)
									expect(product).not_to be_nil
									expect(ci.ci_type_id).to be_eql(@computer.id)
									expect(ci.application_installations.count).to be > 0
									expect(ci.cmdb_ci_level_0_field.bigint_ci_01).to be_eql(product.id)
								end

								it "should set product if product is found" do
									model_name = "Win_#{Time.now.to_i}"
									product = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:desktop]).products.create(name: model_name, manufacturer: 'Microsoft' )
									product.save!
									asset_name = "asset_#{Time.now.to_i}"
									params = probe_discovery_device_data({name: asset_name, model: model_name, manufacturer: 'Windows', serial_number: "#{Time.now.to_i}", type: 'Laptop'})
									params["items"].first.delete(:CloudInfo)
									post :add_config_items, params: params
									ci = @account.config_items.find_by(name: asset_name)
									expect(ci.ci_type_id).to be_eql(@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:laptop]).id)
									expect(ci.application_installations.count).to be > 0
									expect(ci.cmdb_ci_level_0_field.bigint_ci_01).to be_eql(product.id)
								end

								it "should change asset type when asset type associated with product is one of its sub types while processing via cloud_ci" do
									model_name = "Win_#{Time.now.to_i}"
									product = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:desktop]).products.create(name: model_name, manufacturer: 'Microsoft' )
									product.save!
									asset_name = "asset_#{Time.now.to_i}"
									serial_number = "sno_#{Time.now.to_i}"
									ci = create_config_item({ci_type_id: @account.ci_types.computer.id, name: asset_name, level_field_attributes: { "serial_number_#{@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id}": serial_number }})
									post :add_config_items, params: probe_discovery_device_data({name: asset_name, model: model_name, manufacturer: 'Microsoft', serial_number: serial_number})
									ci.reload
									expect(ci.ci_type_id).to be_eql(@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:desktop]).id)
									expect(ci.application_installations.count).to be > 0
									expect(ci.cmdb_ci_level_0_field.bigint_ci_01).to be_eql(product.id)
								end

								it "should create product if product is not already available while processing via cloud_ci" do
									allow_any_instance_of(Cmdb::CiType).to receive(:disabled).and_return(true)
									model_name = "Win_#{Time.now.to_i}"
									Itil::Product.delete_all
									asset_name = "asset_#{Time.now.to_i}"
									serial_number = "sno_#{Time.now.to_i}"
									ci = create_config_item({ci_type_id: @account.ci_types.computer.id, name: asset_name, level_field_attributes: { "serial_number_#{@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id}": serial_number }})
									post :add_config_items, params: probe_discovery_device_data({name: asset_name, model: model_name, manufacturer: 'Microsoft', serial_number: serial_number})
									product = Itil::Product.find_by(name: model_name)
									ci.reload
									expect(product).not_to be_nil
									expect(ci.ci_type_id).to be_eql(@computer.id)
									expect(ci.application_installations.count).to be > 0
									expect(ci.cmdb_ci_level_0_field.bigint_ci_01).to be_eql(product.id)
								end

								it "should set product if product is found while processing via cloud_ci" do
									model_name = "Win_#{Time.now.to_i}"
									product = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:desktop]).products.create(name: model_name, manufacturer: 'Microsoft' )
									product.save!
									asset_name = "asset_#{Time.now.to_i}"
									serial_number = "sno_#{Time.now.to_i}"
									ci = create_config_item({ci_type_id: @account.ci_types.laptop.id, name: asset_name, level_field_attributes: { "serial_number_#{@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id}": serial_number }})
									post :add_config_items, params: probe_discovery_device_data({name: asset_name, model: model_name, manufacturer: 'Windows', serial_number: serial_number, type: 'Laptop'})
									ci.reload
									expect(ci.ci_type_id).to be_eql(@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:laptop]).id)
									expect(ci.application_installations.count).to be > 0
									expect(ci.cmdb_ci_level_0_field.bigint_ci_01).to be_eql(product.id)
								end

								it "should not change product if model is not found in payload" do
									model_name = "Win_#{Time.now.to_i}"
									product = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:desktop]).products.create(name: model_name, manufacturer: 'Microsoft' )
									product.save!
									asset_name = "asset_#{Time.now.to_i}"
									serial_number = "sno_#{Time.now.to_i}"
									ci = create_config_item({ci_type_id: @account.ci_types.computer.id, name: asset_name, level_field_attributes: { "serial_number_#{@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id}": serial_number }})
									post :add_config_items, params: probe_discovery_device_data({name: asset_name, model: '', manufacturer: 'Windows', serial_number: serial_number, type: 'Laptop'})
									ci.reload
									expect(ci.ci_type_id).to be_eql(@account.ci_types.computer.id)
									expect(ci.application_installations.count).to be > 0
									expect(ci.cmdb_ci_level_0_field.bigint_ci_01).not_to be_eql(product.id)
								end

								it "should create product and set it for compute asset type" do
									Itil::Product.delete_all
									post :add_config_items, params: @cloud_add_device_data
									cloud_ci = @account.config_items.find_by(name: @cloud_add_device_data['items'][0][:Device][:name])
									product = Itil::Product.find_by(name: Asset::CloudDiscovery::CloudDiscoveryConstants::COMPUTE_VIRTUAL_CI_TYPES_PRODUCT_MAPPING['COMPUTE_AWS_VM'][:product_name])
									expect(cloud_ci.ci_type_id).to be_eql(@compute_aws_vm_type.id)
									expect(cloud_ci.cmdb_ci_level_0_field.bigint_ci_01).to be_eql(product.id)
									expect(cloud_ci.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
									expect(cloud_ci.application_installations.count).to be > 0
								end

								it "should find product and set it for compute asset type" do
									Itil::Product.delete_all
									product = @compute_aws_vm_type.products.create(name: Asset::CloudDiscovery::CloudDiscoveryConstants::COMPUTE_VIRTUAL_CI_TYPES_PRODUCT_MAPPING['COMPUTE_AWS_VM'][:product_name], manufacturer: Asset::CloudDiscovery::CloudDiscoveryConstants::COMPUTE_VIRTUAL_CI_TYPES_PRODUCT_MAPPING['COMPUTE_AWS_VM'][:manufacturer] )
									product.save!
									post :add_config_items, params: @cloud_add_device_data
									cloud_ci = @account.config_items.find_by(name: @cloud_add_device_data['items'][0][:Device][:name])
									expect(cloud_ci.ci_type_id).to be_eql(@compute_aws_vm_type.id)
									expect(cloud_ci.cmdb_ci_level_0_field.bigint_ci_01).to be_eql(product.id)
									expect(cloud_ci.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
									expect(cloud_ci.application_installations.count).to be > 0
								end

								it 'should skip serial number validation when asset processed by discovery' do
									test_asset_name, test_asset_item_id = "aws_#{Time.now.to_i}", "item_id-#{Time.now.to_i}"
									serial_number = "sno_#{Time.zone.now}"
									create_config_item({ 'name': 'dummy', 'ci_type_id': @computer.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "serial_number_#{@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id}": serial_number } })
									compute_aws_asset = create_config_item({ 'name': test_asset_name, 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "item_id_#{@computer.id}": test_asset_item_id, "serial_number_#{@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id}": '' } })
									add_device_payload = probe_discovery_device_data({ name: test_asset_name, serial_number: serial_number, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: test_asset_item_id, provider: 'AWS' }, 'Softwares': { applications: [{ 'softwareLocation': '', 'softwarePublisher': 'Amazon Web Services', 'softwareName': 'Amazon EC2Launch', 'softwareInstallDate': '20230315', 'softwareVersion': '2.0.1245.0', 'operatingSystem': 'false'}, { 'softwareLocation': '', 'softwarePublisher': 'ifm electronic', 'softwareName': 'ifm moneo timeseries store', 'softwareInstallDate': '20231220', 'softwareVersion': '2.3.0', 'operatingSystem': 'false'}]} })
									@request.headers['AccessKey'] = get_probe.jwt_access_key
									post :add_config_items, params: add_device_payload
									expect(compute_aws_asset.reload.cmdb_ci_level_0_field.read_attribute(Cmdb::CiLevel_0Field.serial_number_field)).to be_eql(serial_number)
									expect(compute_aws_asset.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
									expect(compute_aws_asset.application_installations.count).to be > 0
									compute_aws_asset.destroy
								end

								it "should update used_by when discovery auto assignment feature is enabled" do
									@account.features.discovery_auto_assignment.create
									ad_user = create_ad_user({login_name: Faker::Name.name, itil_domain: Itil::Domain.create(name: "#{Faker::Name.name}.info")})
									user = ad_user.user
									@cloud_add_device_data["items"][0][:user].merge!({sAMAccountName: ad_user.login_name, fqdnDomain: ad_user.itil_domain.name})
									post :add_config_items, params: @cloud_add_device_data
									expect(response).to be_successful
									ci = Cmdb::ConfigItem.find_by(name: @cloud_add_device_data["items"][0][:Device][:name])
									ci.user.first_name.should be_eql user.first_name
									ci.levelfield_values["last_login_by_#{@account.ci_types.computer.id}"].should be_eql ad_user.login_name
								end

								it "should not update used_by when discovery auto assignment feature is disabled" do
									@account.features.reload.discovery_auto_assignment.destroy
									ad_user = create_ad_user({login_name: Faker::Name.name, itil_domain: Itil::Domain.create(name: "#{Faker::Name.name}.info")})
									@cloud_add_device_data["items"][0][:user].merge!({sAMAccountName: ad_user.login_name, fqdnDomain: ad_user.itil_domain.name})
									post :add_config_items, params: @cloud_add_device_data
									expect(response).to be_successful
									ci = Cmdb::ConfigItem.find_by(name: @cloud_add_device_data["items"][0][:Device][:name])
									ci.user_id.should be_nil
								end

								it "should not update used_by when user info is not available in payload" do
									@account.features.discovery_auto_assignment.create
									@cloud_add_device_data["items"][0].delete(:user)
									post :add_config_items, params: @cloud_add_device_data
									expect(response).to be_successful
									ci = Cmdb::ConfigItem.find_by(name: @cloud_add_device_data["items"][0][:Device][:name])
									expect(ci.user).to be_nil
								end

								it "should not update used_by when ad_user is admin" do
									@account.features.discovery_auto_assignment.create
									ad_user = create_ad_user({login_name: Faker::Name.name, itil_domain: Itil::Domain.create(name: "#{Faker::Name.name}.info")})
									ad_user.admin = true
									ad_user.save
									@cloud_add_device_data["items"][0][:user].merge!({sAMAccountName: ad_user.login_name, fqdnDomain: ad_user.itil_domain.name})
									post :add_config_items, params: @cloud_add_device_data
									expect(response).to be_successful
									ci = Cmdb::ConfigItem.find_by(name: @cloud_add_device_data["items"][0][:Device][:name])
									ci.user.should be_nil
									@account.features.discovery_auto_assignment.destroy
								end

								it "should set department" do
									@account.reload.features.discovery_auto_assignment.create
									department = create_department
									@cloud_add_device_data["items"][0].merge!({department: department.name})
									post :add_config_items, params: @cloud_add_device_data
									expect(response).to be_successful
									ci = Cmdb::ConfigItem.find_by(name: @cloud_add_device_data["items"][0][:Device][:name])
									ci.department_id.should be_eql department.id
									@account.features.reload.discovery_auto_assignment.destroy
								end

								it "should not set department if department is not available in FS" do
									@account.reload.features.discovery_auto_assignment.create
									@cloud_add_device_data["items"][0].merge!({department: 'Dummy dept'})
									post :add_config_items, params: @cloud_add_device_data
									expect(response).to be_successful
									ci = Cmdb::ConfigItem.find_by(name: @cloud_add_device_data["items"][0][:Device][:name])
									expect(ci.department_id).to be_nil
									@account.features.reload.discovery_auto_assignment.destroy
								end

								it "should update department when user is mapped to single department" do
									@account.reload.features.discovery_auto_assignment.create
									ad_user = create_ad_user({login_name: Faker::Name.name, itil_domain: Itil::Domain.create(name: "#{Faker::Name.name}.info")})
									department = create_department
									user = ad_user.user
									user.department_users.build({department_id: department.id})
									user.save
									@cloud_add_device_data["items"][0][:user].merge!({sAMAccountName: ad_user.login_name, fqdnDomain: ad_user.itil_domain.name})
									post :add_config_items, params: @cloud_add_device_data
									expect(response).to be_successful
									ci = Cmdb::ConfigItem.find_by(name: @cloud_add_device_data["items"][0][:Device][:name])
									ci.department_id.should be_eql department.id
									@account.features.reload.discovery_auto_assignment.destroy
								end

								it "should nullify asset department when user's department does not include asset's department" do
									@account.features.reload.discovery_auto_assignment.create
									department = create_department
									serial_number = "serial_number#{Time.zone.now}"
									ci = create_config_item({ci_type_id: @account.ci_types.laptop, name: @cloud_add_device_data['items'][0][:Device][:name], department_id: department.id, level_field_attributes: { "serial_number_#{@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id}": serial_number }})
									ad_user = create_ad_user({login_name: Faker::Name.name, itil_domain: Itil::Domain.create(name: "#{Faker::Name.name}.info")})
									user = ad_user.user
									5.times { user.department_users.build({ department_id: create_department.id }) }
									user.save
									@cloud_add_device_data['items'][0][:user].merge!({sAMAccountName: ad_user.login_name, fqdnDomain: ad_user.itil_domain.name})
									@cloud_add_device_data['items'][0][:Device]['serial_number'] = serial_number
									post :add_config_items, params: @cloud_add_device_data
									expect(response).to be_successful
									ci.reload
									ci.department.should be_nil
									@account.features.reload.discovery_auto_assignment.destroy
								end

								it "should not nullify asset department when user's department include asset's department" do
									@account.features.reload.discovery_auto_assignment.create
									department = create_department
									serial_number = "serial_number#{Time.zone.now}"
									ci = create_config_item({ci_type_id: @account.ci_types.laptop, name: @cloud_add_device_data['items'][0][:Device][:name], department_id: department.id, level_field_attributes: { "serial_number_#{@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id}": serial_number }})
									ad_user = create_ad_user({login_name: Faker::Name.name, itil_domain: Itil::Domain.create(name: "#{Faker::Name.name}.info")})
									user = ad_user.user
									user.department_users.build({ department_id: department.id })
									5.times { user.department_users.build({ department_id: create_department.id }) }
									user.save
									@cloud_add_device_data['items'][0][:user].merge!({sAMAccountName: ad_user.login_name, fqdnDomain: ad_user.itil_domain.name})
									@cloud_add_device_data['items'][0][:Device]['serial_number'] = serial_number
									post :add_config_items, params: @cloud_add_device_data
									expect(response).to be_successful
									ci.reload
									expect(ci.department_id).to be_eql(department.id)
									@account.features.reload.discovery_auto_assignment.destroy
								end

								it 'should process via hardware asset discovery for snmp payload' do
									snmp_params = {'items' => [{'Device' => {'ip_address' => '10.10.9.30', 'model' => 'ZebraNet Wired PS', 'manufacturer' => 'Extended Systems, Inc.', 'serial_number' => '', 'name' => 'ZBR4017070', 'type' => 'Printer', 'display_id' => '0'}, 'system' => {'name' => 'ZBR4017070', 'description' => 'ZebraNet Wired PS', 'oid' => '1.3.6.1.4.1.683.6.0', 'location' => '', 'firmware_name' => nil, 'firmware_version' => nil}, 'Components' => {'interface' => [{'admin_status' => '2', 'name' => 'LOOPBACK', 'mac_address' => '', 'operator_status' => '2', 'speed' => '1087.00 Mbps', 'type' => '24'}, {'admin_status' => '2', 'name' => '802.11b', 'mac_address' => '00 00 00 00 00 00', 'operator_status' => '2', 'speed' => '722.00 Mbps', 'type' => '6'}, {'admin_status' => '1', 'name' => 'SMC 91X', 'mac_address' => '00 07 4D 3D 4B AE', 'operator_status' => '1', 'speed' => '887.00 Mbps', 'type' => '6'}, {'admin_status' => '2', 'name' => 'VPN-NIC', 'mac_address' => '', 'operator_status' => '2', 'speed' => '521.00 Mbps', 'type' => '24'}], 'input_unit' => [], 'output_unit' => [], 'marker_supply_unit' => []}, 'AdditionalInfo' => {'type_fields' => {}}, 'AuditInfo' => {'last_scan_time' => '1729099972387', 'last_scan_status' => '0', 'last_successful_audit_time' => '1729099972387'}, 'CloudInfo' => {'instance_id' => '', 'provider' => ''}}], 'probe' => {}}
									post :add_config_items, params: snmp_params
									expect(response).to be_successful
									asset = Cmdb::ConfigItem.find_by(name: snmp_params["items"][0]["Device"]["name"])
									expect(asset.ci_type.is_snmp?).to be_eql true
									asset.destroy
								end

								it 'should log the error when exception raised ' do
									allow_any_instance_of(Cmdb::Client::ProbeCloudVirtualAssetDiscovery).to receive(:cloud_asset_matched_by_instance_id?).and_raise(StandardError)
									expect(Rails.logger).to receive(:error).with(/Error occurred while processing cloud info/)
									post :add_config_items, params: @cloud_add_device_data
								end

								it 'should not process asset when workspace is archived' do
								  test_asset_name, test_asset_item_id = 'Test_cloud_asset', "i-#{Time.now.to_i}"
								  aws_asset_data = { 'name': test_asset_name, 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "item_id_#{@computer.id}": test_asset_item_id } }
								  add_device_payload = probe_discovery_device_data({ name: test_asset_name, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: test_asset_item_id, provider: 'AWS' } })
								  ci = create_config_item(aws_asset_data)
								  allow_any_instance_of(Workspace).to receive(:archived?).and_return(true)
								  expect(Rails.logger).to receive(:error).with(/Could not update archived ci #{ci.id} through discovery for account/)
								  @request.headers['AccessKey'] = get_probe.jwt_access_key
								  post :add_config_items, params: add_device_payload
								  expect(ci.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).not_to be_eql('Microsoft Windows 10 Enterprise')
								  ci.destroy
								end

								it 'should not process asset when asset is deleted' do
								  test_asset_name, test_asset_item_id = 'Test_cloud_asset', "i-#{Time.now.to_i}"
								  aws_asset_data = { 'name': test_asset_name, 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "item_id_#{@computer.id}": test_asset_item_id } }
								  add_device_payload = probe_discovery_device_data({ name: test_asset_name, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: test_asset_item_id, provider: 'AWS' } })
								  ci = create_config_item(aws_asset_data)
								  ci.deleted = true
								  ci.save
								  @request.headers['AccessKey'] = get_probe.jwt_access_key
								  post :add_config_items, params: add_device_payload
								  expect(ci.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).not_to be_eql('Microsoft Windows 10 Enterprise')
								  ci.destroy
								end

								it 'should create asset in case of SCCM Probe and cloud properties are present in payload' do
								  probe = get_probe
								  probe.configuration_type = Itil::Probe::TYPE[:sccm]
								  probe.save
								  asset_name = "test_asset_#{Time.zone.now}"
								  serial_number = "sno_#{Time.zone.now}"
								  add_device_payload = probe_discovery_device_data({ name: asset_name, serial_number: serial_number,  model: 'Vmware', OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: '', provider: '' } })
								  @request.headers['AccessKey'] = probe.jwt_access_key
								  post :add_config_items, params: add_device_payload
								  asset = Cmdb::ConfigItem.find_by(name: asset_name)
								  expect(asset.cmdb_ci_level_0_field.read_attribute(Cmdb::CiLevel_0Field.serial_number_field)).to be_eql(serial_number)
								  expect(asset.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
							    end

							    it 'should not update software details via cloud discovery flow even if cloud asset is matched by identifer digest but allow_software_discovery is false' do
							      test_asset_name, serial_number, mac_address, uuid = "test_asset_name_#{Time.now.to_i}", "serial_#{Time.now.to_i}", "192.168.5.14", "abc-123"
							      test_item_id = 'i-29832acds'
							      test_cloud_asset = @account.config_items.create({ name: test_asset_name, alias_name: "#{test_asset_name}_#{@account.id}", ci_type_id: @aws_vm_type.id, author_type: 'Itil::Probe', level_field_attributes: { "item_id_#{@aws_vm_type.parent_ci_type}" => test_item_id }, from_discovery: true, identifier_hash: Asset::AssetMd5HashGenerator.call([serial_number, mac_address, uuid, Cmdb::CiType.cloud.ref_id]) })
							      @request.headers['AccessKey'] = get_probe.jwt_access_key
							      allow_any_instance_of(Cmdb::Client::CloudCiService).to receive(:allow_software_discovery?).and_return(false)
							      post :add_config_items, params: probe_discovery_device_data({ name: test_asset_name, uuid: uuid, serial_number: serial_number, Components: { interface: [ {mac_address: mac_address} ] }, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'} })
							      expect(test_cloud_asset.reload.application_installations.count).to be_eql(0)
							      test_cloud_asset.destroy
							    end
							end
						end
					end

			context 'update serial number for vmware vms', :sidekiq_testing_inline do
        before_all do
          @hardware_ci_type = Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:hardware]]
          @server_ci_type = Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:server]]
          @vmware_ci_data = discovery_device_data({ serial_number: 'VMware-56 4d 72 1c 57 35 2b 07-7c 74 89 33 8c 8a a7 2f', name: 'VmWare-Asset', type: 'Server' })
        end

        before :each do
          @asset_by_name = create_config_item({ name: 'VmWare-Asset', ci_type_id: @server_ci_type.id, level_field_attributes: { "serial_number_#{@hardware_ci_type.id}": Faker::Lorem.characters(number: 10) } })
          @request.headers['AccessKey'] = get_probe.jwt_access_key
        end

        after :each do
          @asset_by_name.destroy
        end

        it 'should match by display name and update sno for vmware VM if update_serial_no_citrix feature is enabled' do
          post :add_config_items, params: @vmware_ci_data
          expect(JSON.parse(response.body)['success']).to be_eql true
          expect(@asset_by_name.reload.serial_number).to be_eql @vmware_ci_data['items'].last[:Device][:serial_number]
        end

        it 'should not update serial_number of associated asset if the machine is not vmware' do
          ci_dup_data = @vmware_ci_data.deep_dup
          ci_dup_data['items'][0][:Device]['model'] = 'Dell Inspiron'
					ci_dup_data['items'][0][:Device]['manufacturer'] = 'Dell Inc'
					ci_dup_data['items'][0][:Device]['serial_number'] = 'ASDFGHJJ'
          post :add_config_items, params: ci_dup_data
          expect(JSON.parse(response.body)['success']).to be_eql true
          expect(@asset_by_name.reload.serial_number).not_to be_eql ci_dup_data['items'].last[:Device]['serial_number']
        end

        it 'should match by serial number for vmware VM if update_serial_no_citrix feature is disabled' do
          asset_by_sno = create_config_item({ ci_type_id: @server_ci_type.id, level_field_attributes: { "serial_number_#{@hardware_ci_type.id}": 'VMware-56 4d 72 1c 57 35 2b 07-7c 74 89 33 8c 8a a7 2f' } })
          post :add_config_items, params: @vmware_ci_data
          expect(JSON.parse(response.body)['success']).to be_eql true
					expect(asset_by_sno.reload.product_name).to be_eql @vmware_ci_data['items'].last[:Device][:model]
          asset_by_sno.destroy
        end

        it 'should match by serial number for other machines if update_serial_no_citrix is enabled and not a vmware vm' do
          ci_dup_data = @vmware_ci_data.deep_dup
          ci_dup_data['items'][0][:Device]['model'] = 'Dell Inspiron'
					ci_dup_data['items'][0][:Device]['manufacturer'] = 'Dell Inc'
					ci_dup_data['items'][0][:Device]['serial_number'] = 'ASDFGHJJ'
          asset_by_sno = create_config_item({ ci_type_id: @server_ci_type.id, level_field_attributes: { "serial_number_#{@hardware_ci_type.id}": 'ASDFGHJJ' } })
          post :add_config_items, params: ci_dup_data
          expect(JSON.parse(response.body)['success']).to be_eql true
					expect(asset_by_sno.reload.product_name).to be_eql ci_dup_data['items'].last[:Device]['model']
          asset_by_sno.destroy
        end
      end

      context 'update serial number for vms with temp flag vm_update_using_name', :sidekiq_testing_inline do
        before_all do
          @hardware_ci_type = Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:hardware]]
          @server_ci_type = Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:server]]
          @vmware_ci_data = discovery_device_data({ serial_number: '56 4d 72 1c 57 35 2b 07-7c 74 89 33 8c 8a a7 2f', name: 'VirtualAsset', type: 'Server', model: 'Virtual Machine', manufacturer: '' })
        end

        before :each do
          @asset_by_name = create_config_item({ name: 'VirtualAsset', ci_type_id: @server_ci_type.id, level_field_attributes: { "serial_number_#{@hardware_ci_type.id}": Faker::Lorem.characters(number: 10) } })
          @request.headers['AccessKey'] = get_probe.jwt_access_key
        end

        after :each do
          @asset_by_name.destroy
        end

        it 'should match by display name and update sno for VM if vm_update_using_name feature is enabled' do
          post :add_config_items, params: @vmware_ci_data
          expect(JSON.parse(response.body)['success']).to be_eql true
          expect(@asset_by_name.reload.serial_number).to be_eql @vmware_ci_data['items'].last[:Device][:serial_number]
        end

        it 'should not update serial_number of associated asset if the machine is not a VM' do
          ci_dup_data = @vmware_ci_data.deep_dup
          ci_dup_data['items'][0][:Device]['model'] = 'Dell Inspiron'
          ci_dup_data['items'][0][:Device]['manufacturer'] = 'Dell Inc'
          ci_dup_data['items'][0][:Device]['serial_number'] = 'ASDFGHJJ'
          post :add_config_items, params: ci_dup_data
          expect(JSON.parse(response.body)['success']).to be_eql true
          expect(@asset_by_name.reload.serial_number).not_to be_eql ci_dup_data['items'].last[:Device]['serial_number']
        end

        it 'should match by serial number for a VM if vm_update_using_name flag is disabled' do
          asset_by_sno = create_config_item({ ci_type_id: @server_ci_type.id, level_field_attributes: { "serial_number_#{@hardware_ci_type.id}": '56 4d 72 1c 57 35 2b 07-7c 74 89 33 8c 8a a7 2f' } })
          post :add_config_items, params: @vmware_ci_data
          expect(JSON.parse(response.body)['success']).to be_eql true
          expect(asset_by_sno.reload.product_name).to be_eql @vmware_ci_data['items'].last[:Device][:model]
          asset_by_sno.destroy
        end

        it 'should match by serial number for other machines if vm_update_using_name flag is enabled and not a vm' do
          ci_dup_data = @vmware_ci_data.deep_dup
          ci_dup_data['items'][0][:Device]['model'] = 'Dell Inspiron'
          ci_dup_data['items'][0][:Device]['manufacturer'] = 'Dell Inc'
          ci_dup_data['items'][0][:Device]['serial_number'] = 'ASDFGHJJ'
          asset_by_sno = create_config_item({ ci_type_id: @server_ci_type.id, level_field_attributes: { "serial_number_#{@hardware_ci_type.id}": 'ASDFGHJJ' } })
          post :add_config_items, params: ci_dup_data
          expect(JSON.parse(response.body)['success']).to be_eql true
          expect(asset_by_sno.reload.product_name).to be_eql ci_dup_data['items'].last[:Device]['model']
          asset_by_sno.destroy
        end
      end

      context 'asset_discovery_reconcile_v2', :sidekiq_testing_inline do
        before_all do
          @hardware_ci_type = Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:hardware]]
        end

        before do
          @reconcile_asset = create_config_item({ ci_type_id: Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:laptop]].id })
          @scan_agent = create_scan_agent('windows', @reconcile_asset)
        end

        after do
          @reconcile_asset.destroy
          @scan_agent.destroy
        end

        it 'should update scan agent discovery assets by matching serial number' do
          @reconcile_asset.update({ name: @asset_params['items'][0]['Device']['name'], level_field_attributes: { "serial_number_#{@hardware_ci_type.id}" => @asset_params['items'][0]['Device']['serial_number'] } })
          post :add_config_items, params: @asset_params
          expect(response).to be_successful
          updated_asset = Cmdb::ConfigItem.find_by(name: @asset_params['items'][0]['Device']['name'])
          expect(@reconcile_asset.id).to be_eql(updated_asset.id)
          expect(updated_asset.last_updated_source_id).to be_eql get_probe.id
        end

        it 'should update scan agent discovered assets by matching name when serial number is empty' do
          @reconcile_asset.update({ name: @asset_params['items'][0]['Device']['name'], level_field_attributes: { "serial_number_#{@hardware_ci_type.id}" => '' } })
          post :add_config_items, params: @asset_params
          expect(response).to be_successful
          updated_asset = Cmdb::ConfigItem.find_by(name: @asset_params['items'][0]['Device']['name'])
          expect(@reconcile_asset.id).to be_eql(updated_asset.id)
          expect(updated_asset.last_updated_source_id).to be_eql get_probe.id
        end

        it 'should create new asset if asset matched by name has valid serial number' do
          @reconcile_asset.update({ name: @asset_params['items'][0]['Device']['name'], level_field_attributes: { "serial_number_#{@hardware_ci_type.id}" => 'VALIDSERNO001' } })
          post :add_config_items, params: @asset_params
          expect(response).to be_successful
          new_asset = Cmdb::ConfigItem.where(name: @asset_params['items'][0]['Device']['name'], author_id: get_probe.id).first
          expect(new_asset).not_to be_nil
          expect(@reconcile_asset.id).not_to be_eql(new_asset.id)
          new_asset.destroy
        end

        it 'should update scan agent discovered asset by matching asset type' do
          @reconcile_asset.update({ name: @asset_params['items'][0]['Device']['name'], level_field_attributes: { "serial_number_#{@hardware_ci_type.id}" => '' } })
          duplicate_asset = create_config_item({ name: @asset_params['items'][0]['Device']['name'], ci_type_id: Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:computer]]})
          duplicate_asset.update({level_field_attributes: { "serial_number_#{@hardware_ci_type.id}": '' }})
          post :add_config_items, params: @asset_params
          expect(response).to be_successful
          @reconcile_asset = @reconcile_asset.reload
          expect(@reconcile_asset.last_updated_source_id).to be_eql get_probe.id
          expect(duplicate_asset.last_updated_source_id).not_to be_eql get_probe.id
          duplicate_asset.destroy
        end

        it 'should create new asset when no asset match is found' do
          post :add_config_items, params: @asset_params
          expect(response).to be_successful
          new_asset = Cmdb::ConfigItem.find_by(name: @asset_params['items'][0]['Device']['name'])
          expect(new_asset.id).not_to be_eql(@reconcile_asset.id)
          expect(new_asset.author_id).to be_eql(get_probe.id)
          new_asset.destroy
        end
      end

      it 'should not update/create asset when more than one asset matched by serial number and name' do
        hardware_ci_type_id = Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:hardware]].id
        asset = create_config_item({ name: @asset_params['items'][0]['Device']['name'], ci_type_id: Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:laptop]].id, level_field_attributes: { "serial_number_#{hardware_ci_type_id}" => @asset_params['items'][0]['Device']['serial_number'] } })
        duplicate_asset = create_config_item({ name: @asset_params['items'][0]['Device']['name'], ci_type_id: Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:laptop]].id })
        Cmdb::CiLevel_0Field.where(config_item_id: duplicate_asset.id).first.update({ Cmdb::CiLevel_0Field.serial_number_field => @asset_params['items'][0]['Device']['serial_number'] })
        post :add_config_items, params: @asset_params
        expect(response).to be_successful
        expect(asset.reload.author_type).not_to be_eql(Cmdb::CmdbHelper::PROBE_AUTHOR)
        expect(duplicate_asset.reload.author_type).not_to be_eql(Cmdb::CmdbHelper::PROBE_AUTHOR)
        asset.destroy
        duplicate_asset.destroy
      end

      it 'should not update/create asset when more than one asset matched by name and empty serial number' do
        hardware_ci_type_id = Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:hardware]].id
        asset = create_config_item({ name: @asset_params['items'][0]['Device']['name'], ci_type_id: Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:laptop]].id, level_field_attributes: { "serial_number_#{hardware_ci_type_id}" => '' } })
        duplicate_asset = create_config_item({ name: @asset_params['items'][0]['Device']['name'], ci_type_id: Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:laptop]].id, level_field_attributes: { "serial_number_#{hardware_ci_type_id}" => '' } })
        post :add_config_items, params: @asset_params
        expect(response).to be_successful
        expect(asset.reload.author_type).not_to be_eql(Cmdb::CmdbHelper::PROBE_AUTHOR)
        expect(duplicate_asset.reload.author_type).not_to be_eql(Cmdb::CmdbHelper::PROBE_AUTHOR)
        asset.destroy
        duplicate_asset.destroy
      end

			it "should add asset (SNMP)" do
				snmp_params = snmp_device_data
				post :add_config_items, params: snmp_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json["success"].should be_eql true
				asset = Cmdb::ConfigItem.find_by(name: snmp_params["items"][0]["Device"]["name"])
				asset.ci_type.is_snmp?.should be_eql true
				asset.destroy
			end

			it "should update SNMP asset by matching IP address field" do
				asset = @account.config_items.new({ name: 'Test switch asset', ci_type_id: @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:switch] }).id })
				asset.level_field_attributes = { "ip_address_#{asset.ci_type_id}" => '192.168.0.1' }
				asset.save
        snmp_params = snmp_device_data({ name: 'Updated asset name' })
				post :add_config_items, params: snmp_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json['success'].should be_truthy
				updated_asset = Cmdb::ConfigItem.find_by(name: snmp_params['items'][0]['Device']['name'])
				updated_asset.ci_type.is_snmp?.should be_truthy
				updated_asset.id.should be_eql asset.id
				updated_asset.destroy
			end

			it "should update printer asset by matching IP address field" do
				asset = @account.config_items.new({ name: 'Printer asset name', ci_type_id: @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:printer] }).id })
				asset.level_field_attributes = { "ip_address_#{asset.ci_type_id}" => '192.168.17.8' }
				asset.save
        snmp_params = snmp_device_data({ ip_address: '192.168.17.8', type: 'Printer', name: 'Tets printer data' })
				post :add_config_items, params: snmp_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json['success'].should be_truthy
				updated_asset = Cmdb::ConfigItem.find_by(name: snmp_params['items'][0]['Device']['name'])
				updated_asset.ci_type.is_snmp?.should be_truthy
				updated_asset.id.should be_eql asset.id
				updated_asset.destroy
			end

			it "should update SNMP asset by matching IP address field with the name" do
				asset = @account.config_items.new({ name: '192.168.17.8', ci_type_id: @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:switch] }).id })
				asset.save
        snmp_params = snmp_device_data({ ip_address: '192.168.17.8', name: 'Updated asset name' })
				post :add_config_items, params: snmp_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json['success'].should be_truthy
				updated_asset = Cmdb::ConfigItem.find_by(name: snmp_params['items'][0]['Device']['name'])
				updated_asset.ci_type.is_snmp?.should be_truthy
				updated_asset.id.should be_eql asset.id
				updated_asset.destroy
			end

      it 'should neither create nor update SNMP asset if the mac address and name are not present' do
        snmp_params = snmp_device_data({ mac_address: ' ', name: ' ' })
        previous_total_assets = Account.current.config_items.count
        post :add_config_items, params: snmp_params
        expect(response).to be_successful
        expect(Account.current.config_items.reload.count).to be_eql previous_total_assets
      end

      it 'should not create SNMP asset if the name field contains IP address and mac address is empty' do
        snmp_params = snmp_device_data({ mac_address: ' ', name: '192.168.17.8' })
        post :add_config_items, params: snmp_params
        expect(response).to be_successful
        updated_asset = Cmdb::ConfigItem.find_by(name: snmp_params['items'][0]['Device']['name'])
        expect(updated_asset).to be_nil
      end

      it 'should not update SNMP asset by matching the name having IP address' do
        asset = @account.config_items.new({ name: '192.168.17.8', ci_type_id: @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:switch] }).id })
        asset.save
        snmp_params = snmp_device_data({ name: '192.168.17.8', mac_address: ' ' })
        post :add_config_items, params: snmp_params
        expect(response).to be_successful
        expect(asset.reload.author_type).not_to be_eql('Itil::Probe')
      end

      it 'should avoid SNMP asset update by matching the name having IP address and create new asset with valid mac address' do
        asset = @account.config_items.new({ name: '192.168.17.8', ci_type_id: @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:switch] }).id })
        asset.save
        snmp_params = snmp_device_data({ name: '192.168.17.8', ip_address: '192.168.0.1', mac_address: '1234.3456.5678' })
        post :add_config_items, params: snmp_params
        expect(response).to be_successful
        assets = @account.config_items.where(name: '192.168.17.8')
        expect(assets.size).to be_eql 2
        discovered_asset = assets.find { |asset| asset.author_type.eql?('Itil::Probe') }
        expect(discovered_asset.id).not_to be_eql(asset.id)
      end

      it 'should not update name of the SNMP asset if the payload has invalid name' do
        ci_type_id = @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:switch] }).id
        asset = @account.config_items.new({ name: 'Test switch asset', ci_type_id: ci_type_id, author: @agent })
        asset.level_field_attributes = { "ip_address_#{asset.ci_type_id}" => '192.168.0.1' }
        asset.save
        component = asset.cmdb_components.build(component_type: Cmdb::Component::COMP_CONFIG[:interface].try(:[], :id))
        component.data_set_attr = { 'mac_address' => 'F0:D5:BF:FB:97:E4' }
        component.save
        snmp_params = snmp_device_data({ name: '192.168.17.8', ip_address: '192.168.17.8', mac_address: 'F0:D5:BF:FB:97:E4' })
        post :add_config_items, params: snmp_params
        expect(response).to be_successful
        asset = asset.reload
        expect(asset.last_updated_source).to be_eql('Itil::Probe')
        expect(asset.name).not_to be_eql('192.168.17.8')
        expect(asset.alias_name).to be_eql("Test switch asset_#{@account.id}")
        expect(asset.level_fields_hash["ip_address_#{ci_type_id}"]).to be_eql('192.168.17.8')
      end

      it 'should update name of the SNMP asset if the payload has valid name' do
        ci_type_id = @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:switch] }).id
        asset = @account.config_items.new({ name: '192.168.17.8', ci_type_id: ci_type_id, author: @agent })
        asset.level_field_attributes = { "ip_address_#{asset.ci_type_id}" => '192.168.0.1' }
        asset.save
        component = asset.cmdb_components.build(component_type: Cmdb::Component::COMP_CONFIG[:interface].try(:[], :id))
        component.data_set_attr = { 'mac_address' => 'F0:D5:BF:FB:97:E4' }
        component.save
        snmp_params = snmp_device_data({ name: 'Updated name', ip_address: '192.168.17.8', mac_address: 'F0:D5:BF:FB:97:E4' })
        post :add_config_items, params: snmp_params
        expect(response).to be_successful
        asset = asset.reload
        expect(asset.last_updated_source).to be_eql('Itil::Probe')
        expect(asset.name).to be_eql(snmp_params['items'][0]['Device']['name'])
        expect(asset.level_fields_hash["ip_address_#{ci_type_id}"]).to be_eql('192.168.17.8')
      end

			it "should not update SNMP asset by matching IP address field if snmp_discovery_skip_match_ip feature is enabled" do
				asset = @account.config_items.new({ name: 'Test switch asset', ci_type_id: @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:switch] }).id })
				asset.level_field_attributes = { "ip_address_#{asset.ci_type_id}" => '192.168.0.1' }
				asset.save
        snmp_params = snmp_device_data({ ip_address: '192.168.0.1' })
				@account.features.snmp_discovery_skip_match_ip.create
				post :add_config_items, params: snmp_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json['success'].should be_truthy
				updated_asset = Cmdb::ConfigItem.find_by(name: snmp_params['items'][0]['Device']['name'])
				updated_asset.ci_type.is_snmp?.should be_truthy
				updated_asset.id.should_not be_eql asset.id
				asset.destroy
				updated_asset.destroy
				@account.features.reload.snmp_discovery_skip_match_ip.destroy
			end

      it "should update SNMP asset by matching valid mac address" do
        asset = @account.config_items.new({ name: 'Test switch asset', ci_type_id: @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:switch] }).id })
        asset.level_field_attributes = { "ip_address_#{asset.ci_type_id}" => '192.168.0.1' }
        asset.save
        component = asset.cmdb_components.build(component_type: Cmdb::Component::COMP_CONFIG[:interface].try(:[], :id))
        component.data_set_attr = { 'mac_address' => "F0:D5:BF:FB:97:E4" }
        component.save
        snmp_params = { 'items' => [{ 'Device' => { 'ip_address' => '192.168.0.1', 'model' => nil, 'manufacturer' => nil, 'name' => 'Updated asset name', 'type' => 'Switch', 'display_id' => '0' }, 'system' => { 'name' => 'IND-CHE-FD-NX_CORESW-1', 'description' => 'Cisco NX-OS(tm) nxos.7.0.3.I5.1.bin', 'oid' => '1.3.6.1.4.1.9.12.3.1.3.1712', 'location' => 'FRESHDESK - SP infocity' }, 'Components' => { 'interface' => [{ 'mac_address' => '1234.3X56.5678' }, { 'mac_address' => '00:00:00:00:00:00' }, { 'mac_address' => "F0:D5:BF:FB:97:E4" }] }, 'AuditInfo' => { 'last_scan_time' => '1502188979591', 'last_scan_status' => '0', 'last_successful_audit_time' => '1502188979591' } }], 'probe' => { } }
        post :add_config_items, params: snmp_params
        expect(response).to be_successful
        resp_json = JSON.parse(response.body)
        resp_json['success'].should be_truthy
        updated_asset = Cmdb::ConfigItem.find_by(name: snmp_params['items'][0]['Device']['name'])
        updated_asset.ci_type.is_snmp?.should be_truthy
        updated_asset.id.should be_eql asset.id
        updated_asset.destroy
      end

      it "should update SNMP asset by name for snmp - ci type even snmp_discovery_skip_match_ip feature is disabled" do
        asset = @account.config_items.create({ name: 'SNMP asset', ci_type_id: @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:snmp] }).id })
        snmp_params = snmp_device_data({ name: 'SNMP asset', type: 'SNMP', manufacturer: 'Apple' })
        post :add_config_items, params: snmp_params
        expect(response).to be_successful
        resp_json = JSON.parse(response.body)
        resp_json['success'].should be_truthy
        updated_asset = Cmdb::ConfigItem.find_by(name: snmp_params['items'][0]['Device']['name'])
        updated_asset.ci_type.is_snmp?.should be_truthy
        updated_asset.id.should be_eql asset.id
        updated_asset.destroy
      end

      it "should update SNMP asset by ci type" do
        asset = @account.config_items.create({ name: 'SNMP asset', author: @agent, ci_type_id: @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:snmp] }).id })
        dup_asset = create_config_item({ name: 'SNMP asset', ci_type_id: Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:other_devices]].id })
        snmp_params = snmp_device_data({ name: 'SNMP asset', type: 'SNMP', manufacturer: 'Apple' })
        post :add_config_items, params: snmp_params
        expect(response).to be_successful
        resp_json = JSON.parse(response.body)
        resp_json['success'].should be_truthy
        updated_asset = Cmdb::ConfigItem.where(name: snmp_params['items'][0]['Device']['name']).first
        updated_asset.ci_type.is_snmp?.should be_truthy
        updated_asset.id.should be_eql asset.id
        updated_asset.destroy
        dup_asset.destroy
      end

      context 'SNMP asset update conflict validations' do
        it 'should not update asset matched by IP address when serial numbers conflicted' do
          asset = @account.config_items.new({ name: 'Printer asset name', ci_type_id: @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:printer] }).id })
          asset.level_field_attributes = { "ip_address_#{asset.ci_type_id}" => '192.168.17.8', "serial_number_#{Cmdb::CiType.hardware.id}" => '4CE04604KQ' }
          asset.save
          snmp_params = snmp_device_data({ ip_address: '192.168.17.8', type: 'Printer', name: 'Tets printer data', serial_number: '4CE0460D0G' })
          post :add_config_items, params: snmp_params
          expect(response).to be_successful
          updated_asset = Cmdb::ConfigItem.find_by(name: snmp_params['items'][0]['Device']['name'])
          expect(updated_asset.id).not_to be_eql(asset.id)
          expect(asset.reload.name).not_to be_eql(snmp_params['items'][0]['Device']['name'])
        end

        it 'should not update asset matched by IP address when mac address conflicted' do
          printer_type_id = @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:printer] }).id
          asset = @account.config_items.new({ name: 'Printer asset name', ci_type_id: printer_type_id })
          asset.level_field_attributes = { "ip_address_#{asset.ci_type_id}" => '192.168.17.8', "mac_address_#{printer_type_id}" => 'F0:D5:BF:FB:97:E4' }
          asset.save
          snmp_params = snmp_device_data({ ip_address: '192.168.17.8', type: 'Printer', name: 'Tets printer data', mac_address: 'F0:D5:BF:FB:77:B2'})
          post :add_config_items, params: snmp_params
          expect(response).to be_successful
          resp_json = JSON.parse(response.body)
          resp_json['success'].should be_truthy
          updated_asset = Cmdb::ConfigItem.find_by(name: snmp_params['items'][0]['Device']['name'])
          expect(updated_asset.id).not_to be_eql(asset.id)
          expect(asset.reload.name).not_to be_eql(snmp_params['items'][0]['Device']['name'])
        end

        it 'should update asset matched by IP address and having a matching primary mac_address' do
          printer_type_id = @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:printer] }).id
          asset = @account.config_items.new({ name: 'Printer asset name', ci_type_id: printer_type_id })
          asset.level_field_attributes = { "ip_address_#{asset.ci_type_id}" => '192.168.17.8', "mac_address_#{printer_type_id}" => 'F0:D5:BF:FB:97:E4' }
          asset.save
          components = { 'interface' => [{ 'admin_status' => '1', 'name' => 'earthnet', 'mac_address' => 'F0:D5:BF:FB:77:B2', 'operator_status' => '1', 'speed' => '95.00 Mbps', 'type' => '6'}, {'admin_status' => '1', 'name' => 'Ethernet', 'mac_address' => 'F0:D5:BF:FB:97:E4', 'operator_status' => '1', 'speed' => '95.00 Mbps', 'type' => '4'}] }
          snmp_params = snmp_device_data({ ip_address: '192.168.17.8', type: 'Printer', name: 'Tets printer data', components: components })
          post :add_config_items, params: snmp_params
          expect(response).to be_successful
          resp_json = JSON.parse(response.body)
          resp_json['success'].should be_truthy
          updated_asset = Cmdb::ConfigItem.find_by(name: snmp_params['items'][0]['Device']['name'])
          updated_asset.ci_type.is_snmp?.should be_truthy
          expect(updated_asset.id).to be_eql(asset.id)
        end

        it 'should update asset matched by IP address and having an empty primary mac_address' do
          printer_type_id = @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:printer] }).id
          asset = @account.config_items.new({ name: 'Printer asset name', ci_type_id: printer_type_id })
          asset.level_field_attributes = { "ip_address_#{asset.ci_type_id}" => '192.168.17.8' }
          asset.save
          components = { 'interface' => [{ 'admin_status' => '1', 'name' => 'earthnet', 'mac_address' => 'F0:D5:BF:FB:77:B2', 'operator_status' => '1', 'speed' => '95.00 Mbps', 'type' => '6'}, {'admin_status' => '1', 'name' => 'Ethernet', 'mac_address' => 'F0:D5:BF:FB:97:E4', 'operator_status' => '1', 'speed' => '95.00 Mbps', 'type' => '4'}] }
          snmp_params = snmp_device_data({ ip_address: '192.168.17.8', type: 'Printer', name: 'Tets printer data', components: components })
          post :add_config_items, params: snmp_params
          expect(response).to be_successful
          resp_json = JSON.parse(response.body)
          resp_json['success'].should be_truthy
          updated_asset = Cmdb::ConfigItem.find_by(name: snmp_params['items'][0]['Device']['name'])
          updated_asset.ci_type.is_snmp?.should be_truthy
          expect(updated_asset.id).to be_eql(asset.id)
        end

        it 'should not update asset matched by name when serial numbers conflicted' do
          asset = @account.config_items.new({ name: 'SNMP asset', ci_type_id: @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:snmp] }).id })
          asset.level_field_attributes = { "serial_number_#{Cmdb::CiType.hardware.id}" => '4CE04604KQ' }
          asset.save
          snmp_params = snmp_device_data({ name: 'SNMP asset', type: 'SNMP', manufacturer: 'Apple', serial_number: '4CE0460D0G' })
          post :add_config_items, params: snmp_params
          expect(response).to be_successful
          resp_json = JSON.parse(response.body)
          resp_json['success'].should be_truthy
          snmp_assets_with_name = Cmdb::ConfigItem.where(name: snmp_params['items'][0]['Device']['name'])
          expect(snmp_assets_with_name.size).to be_eql(2)
          expect(asset.reload.levelfield_values["serial_number_#{Cmdb::CiType.hardware.id}"]).to eq('4CE04604KQ')
        end

        it 'should not update asset matched by name when serial numbers conflicted and mac address not conflicted' do
          printer_type_id = @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:printer] }).id
          asset = @account.config_items.new({ name: 'SNMP asset', ci_type_id: printer_type_id })
          asset.level_field_attributes = { "serial_number_#{Cmdb::CiType.hardware.id}" => '4CE04604KQ', "mac_address_#{printer_type_id}" => 'F0:D5:BF:FB:97:E4' }
          asset.save
          components = { 'interface' => [{ 'admin_status' => '1', 'name' => 'earthnet', 'mac_address' => 'F0:D5:BF:FB:97:E4', 'operator_status' => '1', 'speed' => '95.00 Mbps', 'type' => '6'}, {'admin_status' => '1', 'name' => 'Ethernet', 'mac_address' => 'F0:D5:BF:FB:97:E5', 'operator_status' => '1', 'speed' => '95.00 Mbps', 'type' => '4'}] }
          snmp_params = snmp_device_data({ name: 'SNMP asset', type: 'Printer', manufacturer: 'Apple', serial_number: '4CE0460D0G', components: components })
          post :add_config_items, params: snmp_params
          expect(response).to be_successful
          resp_json = JSON.parse(response.body)
          resp_json['success'].should be_truthy
          snmp_assets_with_name = Cmdb::ConfigItem.where(name: snmp_params['items'][0]['Device']['name'])
          expect(snmp_assets_with_name.size).to be_eql(2)
          expect(asset.reload.levelfield_values["serial_number_#{Cmdb::CiType.hardware.id}"]).to eq('4CE04604KQ')
        end

        it 'should not update asset matched by name when mac address conflicted' do
          printer_type_id = @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:printer] }).id
          asset = @account.config_items.new({ name: 'SNMP asset', ci_type_id: printer_type_id })
          asset.level_field_attributes = { "ip_address_#{printer_type_id}" => '192.168.17.8', "mac_address_#{printer_type_id}" => 'F0:D5:BF:FB:97:E4' }
          asset.save
          components = { 'interface' => [{ 'admin_status' => '1', 'name' => 'earthnet', 'mac_address' => 'F0:D5:BF:FB:77:B2', 'operator_status' => '1', 'speed' => '95.00 Mbps', 'type' => '6'}, {'admin_status' => '1', 'name' => 'Ethernet', 'mac_address' => 'F0:D5:BF:FB:97:E5', 'operator_status' => '1', 'speed' => '95.00 Mbps', 'type' => '4'}] }
          snmp_params = snmp_device_data({ name: 'SNMP asset', type: 'SNMP', components: components })
          post :add_config_items, params: snmp_params
          expect(response).to be_successful
          resp_json = JSON.parse(response.body)
          resp_json['success'].should be_truthy
          snmp_assets_with_name = Cmdb::ConfigItem.where(name: snmp_params['items'][0]['Device']['name'])
          expect(snmp_assets_with_name.size).to be_eql(2)
          expect(asset.reload.levelfield_values["mac_address_#{printer_type_id}"]).to eq('F0:D5:BF:FB:97:E4')
        end

        it 'should update asset matched by name and having a matching primary mac_address' do
          printer_type_id = @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:printer] }).id
          asset = @account.config_items.new({ name: 'SNMP asset', ci_type_id: printer_type_id })
          asset.level_field_attributes = { "ip_address_#{printer_type_id}" => '192.168.17.8', "mac_address_#{printer_type_id}" => 'F0:D5:BF:FB:97:E4' }
          asset.save
          components = { 'interface' => [{ 'admin_status' => '1', 'name' => 'earthnet', 'mac_address' => 'F0:D5:BF:FB:77:B2', 'operator_status' => '1', 'speed' => '95.00 Mbps', 'type' => '6'}, {'admin_status' => '1', 'name' => 'Ethernet', 'mac_address' => 'F0:D5:BF:FB:97:E4', 'operator_status' => '1', 'speed' => '95.00 Mbps', 'type' => '4'}] }
          snmp_params = snmp_device_data({ name: 'SNMP asset', type: 'SNMP', components: components })
          post :add_config_items, params: snmp_params
          expect(response).to be_successful
          resp_json = JSON.parse(response.body)
          resp_json['success'].should be_truthy
          updated_asset = Cmdb::ConfigItem.find_by(name: snmp_params['items'][0]['Device']['name'])
          expect(updated_asset.id).to be_eql(asset.id)
        end

        it 'should update asset matched by name and having an empty primary mac_address' do
          printer_type_id = @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:printer] }).id
          asset = @account.config_items.new({ name: 'SNMP asset', ci_type_id: printer_type_id })
          asset.level_field_attributes = { "ip_address_#{printer_type_id}" => '192.168.17.8' }
          asset.save
          components = { 'interface' => [{ 'admin_status' => '1', 'name' => 'earthnet', 'mac_address' => 'F0:D5:BF:FB:77:B2', 'operator_status' => '1', 'speed' => '95.00 Mbps', 'type' => '6'}, {'admin_status' => '1', 'name' => 'Ethernet', 'mac_address' => 'F0:D5:BF:FB:97:E4', 'operator_status' => '1', 'speed' => '95.00 Mbps', 'type' => '4'}] }
          snmp_params = snmp_device_data({ name: 'SNMP asset', type: 'SNMP', components: components })
          post :add_config_items, params: snmp_params
          expect(response).to be_successful
          resp_json = JSON.parse(response.body)
          resp_json['success'].should be_truthy
          updated_asset = Cmdb::ConfigItem.find_by(name: snmp_params['items'][0]['Device']['name'])
          expect(updated_asset.id).to be_eql(asset.id)
        end

        it 'should update asset matched by name if there is no serial number or mac address conflict' do
          printer_type_id = @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:printer] }).id
          asset = @account.config_items.new({ name: 'SNMP asset', ci_type_id: printer_type_id })
          asset.level_field_attributes = { "serial_number_#{Cmdb::CiType.hardware.id}" => '4CE04604KQ' }
          asset.save
          components = { 'interface' => [{ 'admin_status' => '1', 'name' => 'earthnet', 'mac_address' => 'F0:D5:BF:FB:77:B2', 'operator_status' => '1', 'speed' => '95.00 Mbps', 'type' => '6'}, {'admin_status' => '1', 'name' => 'Ethernet', 'mac_address' => 'F0:D5:BF:FB:97:E4', 'operator_status' => '1', 'speed' => '95.00 Mbps', 'type' => '4'}] }
          snmp_params = snmp_device_data({ name: 'SNMP asset', type: 'SNMP', components: components, serial_number: '4CE04604KQ' })
          post :add_config_items, params: snmp_params
          expect(response).to be_successful
          resp_json = JSON.parse(response.body)
          resp_json['success'].should be_truthy
          updated_asset = Cmdb::ConfigItem.find_by(name: snmp_params['items'][0]['Device']['name'])
          expect(updated_asset.id).to be_eql(asset.id)
        end

				it 'should create third asset even when there are already two assets with the same name in the system' do
					printer_type_id = @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:printer] }).id
          asset1 = @account.config_items.new({ name: 'SNMP asset', ci_type_id: printer_type_id })
					asset1.level_field_attributes = { "serial_number_#{Cmdb::CiType.hardware.id}" => '4CE04604KQ' }
          asset2 = @account.config_items.new({ name: 'SNMP asset', ci_type_id: printer_type_id })
					asset2.level_field_attributes = { "serial_number_#{Cmdb::CiType.hardware.id}" => '4CE04604KR' }
					asset1.save
					asset2.save
					components = { 'interface' => [{ 'admin_status' => '1', 'name' => 'earthnet', 'mac_address' => 'F0:D5:BF:FB:77:B2', 'operator_status' => '1', 'speed' => '95.00 Mbps', 'type' => '6'}, {'admin_status' => '1', 'name' => 'Ethernet', 'mac_address' => 'F0:D5:BF:FB:97:E4', 'operator_status' => '1', 'speed' => '95.00 Mbps', 'type' => '4'}] }
					snmp_params = snmp_device_data({ name: 'SNMP asset', type: 'Printer', components: components, serial_number: '4CE04604KS' })
					post :add_config_items, params: snmp_params
          expect(response).to be_successful
          resp_json = JSON.parse(response.body)
          resp_json['success'].should be_truthy
					assets = Cmdb::ConfigItem.where(name: snmp_params['items'][0]['Device']['name']).count
					expect(assets).to be_eql(3)
				end

				it 'should create third asset even when there are already two assets with the same IP in the system' do
					printer_type_id = @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:printer] }).id
          asset1 = @account.config_items.new({ name: 'SNMP asset 1', ci_type_id: printer_type_id })
					asset1.level_field_attributes = { "ip_address_#{asset1.ci_type_id}" => '192.168.17.8', "serial_number_#{Cmdb::CiType.hardware.id}" => '4CE04604KQ' }
          asset2 = @account.config_items.new({ name: 'SNMP asset 2', ci_type_id: printer_type_id })
					asset2.level_field_attributes = { "ip_address_#{asset2.ci_type_id}" => '192.168.17.8', "serial_number_#{Cmdb::CiType.hardware.id}" => '4CE04604KR' }
					asset1.save
					asset2.save
					components = { 'interface' => [{ 'admin_status' => '1', 'name' => 'earthnet', 'mac_address' => 'F0:D5:BF:FB:77:B2', 'operator_status' => '1', 'speed' => '95.00 Mbps', 'type' => '6'}, {'admin_status' => '1', 'name' => 'Ethernet', 'mac_address' => 'F0:D5:BF:FB:97:E4', 'operator_status' => '1', 'speed' => '95.00 Mbps', 'type' => '4'}] }
					snmp_params = snmp_device_data({ ip_address: '192.168.17.8', name: 'SNMP asset 3', type: 'Printer', components: components, serial_number: '4CE04604KS' })
					post :add_config_items, params: snmp_params
          expect(response).to be_successful
          resp_json = JSON.parse(response.body)
          resp_json['success'].should be_truthy
					assets = Cmdb::ConfigItem.joins(:cmdb_ci_level_1_field).where('cmdb_ci_level_1_fields.string_ci_02 = ?', snmp_params['items'][0]['Device']['ip_address']).count
					expect(assets).to be_eql(3)
				end

				it 'should create second asset even when there are already a asseta with the same IP in the system' do
					printer_type_id = @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:printer] }).id
          asset1 = @account.config_items.new({ name: 'SNMP asset 1', ci_type_id: printer_type_id })
					asset1.level_field_attributes = { "ip_address_#{asset1.ci_type_id}" => '192.168.17.8', "serial_number_#{Cmdb::CiType.hardware.id}" => '4CE04604KQ' }
					asset1.save
					components = { 'interface' => [{ 'admin_status' => '1', 'name' => 'earthnet', 'mac_address' => 'F0:D5:BF:FB:77:B2', 'operator_status' => '1', 'speed' => '95.00 Mbps', 'type' => '6'}, {'admin_status' => '1', 'name' => 'Ethernet', 'mac_address' => 'F0:D5:BF:FB:97:E4', 'operator_status' => '1', 'speed' => '95.00 Mbps', 'type' => '4'}] }
					snmp_params = snmp_device_data({ ip_address: '192.168.17.8', name: 'SNMP asset 2', type: 'Printer', components: components, serial_number: '4CE04604KS' })
					post :add_config_items, params: snmp_params
          expect(response).to be_successful
          resp_json = JSON.parse(response.body)
          resp_json['success'].should be_truthy
					assets = Cmdb::ConfigItem.joins(:cmdb_ci_level_1_field).where('cmdb_ci_level_1_fields.string_ci_02 = ?', snmp_params['items'][0]['Device']['ip_address']).count
					expect(assets).to be_eql(2)
				end
      end

			it "should add SNMP asset when type fields are being sent" do
        snmp_params = snmp_device_data
        snmp_params['items'][0]['AdditionalInfo'] = { 'type_fields' => { 'Ports' => 123 } }
				post :add_config_items, params: snmp_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json["success"].should be_eql true
				asset = Cmdb::ConfigItem.find_by(name: snmp_params['items'][0]['Device']['name'])
				asset.levelfield_values["ports_#{asset.ci_type_id}"].should be_eql 123
			end

			it "should create a product before adding an asset" do
				model_name = "Test_Model_#{rand(100)}"
				@asset_params["items"][0]["Device"]["model"] = model_name
				@asset_params["items"][0]["Device"]["manufacturer"] = "Apple"
				post :add_config_items, params: @asset_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json["success"].should be_eql true
				prod = Itil::Product.find_by(name: model_name)
				ci = Cmdb::ConfigItem.find_by(name: @asset_params["items"][0]["Device"]["name"])
				prod.should_not be_nil
				prod.ci_type_id.should be_eql ci.ci_type_id
			end

			it "should not change the asset type while updating existing asset" do
				# adding a new laptop asset
				post :add_config_items, params: @asset_params
				expect(response).to be_successful
				ci = Cmdb::ConfigItem.find_by(name: @asset_params["items"][0]["Device"]["name"])
				ci.ci_type.ref_id.should be_eql Cmdb::CmdbConstants::CI_TYPES[:laptop]

				#changing the device type as Desktop
				@asset_params["items"][0]["Device"]["type"] = "Desktop"
				post :add_config_items, params: @asset_params
				expect(response).to be_successful
				ci.reload
				ci.ci_type.ref_id.should be_eql Cmdb::CmdbConstants::CI_TYPES[:laptop]
			end

			it "should update used_by when discovery auto assignment feature is enabled" do
				@account.features.discovery_auto_assignment.create
				ad_user = create_ad_user({login_name: Faker::Name.name, itil_domain: Itil::Domain.create(name: "#{Faker::Name.name}.info")})
				user = ad_user.user
				@asset_params["items"][0]["user"].merge!({"sAMAccountName" => ad_user.login_name, "fqdnDomain" => ad_user.itil_domain.name})
				post :add_config_items, params: @asset_params
				
				expect(response).to be_successful
				ci = Cmdb::ConfigItem.find_by(name: @asset_params["items"][0]["Device"]["name"])
				ci.user.first_name.should be_eql user.first_name
				ci.levelfield_values["last_login_by_#{@account.ci_types.computer.id}"].should be_eql ad_user.login_name
			end

			it "should update used_by & last_login_by which seperate values" do
				@account.features.discovery_auto_assignment.create
				ad_user_1 = create_ad_user({login_name: Faker::Name.name, itil_domain: Itil::Domain.create(name: "#{Faker::Name.name}.info")})
				ad_user_2 = create_ad_user({login_name: Faker::Name.name, itil_domain: Itil::Domain.create(name: "#{Faker::Name.name}.info")})
				user = ad_user_2.user
				@asset_params["items"][0]["user"].merge!({"sAMAccountName" => ad_user_1.login_name, "fqdnDomain" => ad_user_1.itil_domain.name})
				@asset_params["items"][0].merge!("owner" => {"sAMAccountName" => ad_user_2.login_name, "fqdnDomain" => ad_user_2.itil_domain.name})
				post :add_config_items, params: @asset_params
				
				expect(response).to be_successful
				ci = Cmdb::ConfigItem.find_by(name: @asset_params["items"][0]["Device"]["name"])
				ci.user.first_name.should be_eql user.first_name
				ci.asset_state.should be_eql Cmdb::CmdbHelper::IN_USE
				ci.levelfield_values["last_login_by_#{@account.ci_types.computer.id}"].should be_eql ad_user_1.login_name
				@account.features.discovery_auto_assignment.destroy
			end

			it "should update used_by of the asset by user's email" do
				@account.features.discovery_auto_assignment.create
				ad_user = create_ad_user({login_name: Faker::Name.name, itil_domain: Itil::Domain.create(name: "#{Faker::Name.name}.info")}, true)
				user = @account.users.new(name: ad_user.login_name, email: "testusedbyowner#{(Time.now.to_f * 1000).to_i}@testmail.info")
				user.save
				ad_user.user = user 
				ad_user.save
				@asset_params["items"][0].merge!("owner" => {"sAMAccountName" => user.email, "fqdnDomain" => nil})
				post :add_config_items, params: @asset_params
				
				expect(response).to be_successful
				ci = Cmdb::ConfigItem.find_by(name: @asset_params["items"][0]["Device"]["name"])
				ci.user.first_name.should be_eql user.first_name
				@account.features.discovery_auto_assignment.destroy
			end

			it "should not update used_by when discovery auto assignment feature is disabled" do
				@account.features.reload.discovery_auto_assignment.destroy
				
				ad_user = create_ad_user({login_name: Faker::Name.name, itil_domain: Itil::Domain.create(name: "#{Faker::Name.name}.info")})
				user = ad_user.user
				@asset_params["items"][0]["user"].merge!({"sAMAccountName" => ad_user.login_name, "fqdnDomain" => ad_user.itil_domain.name})
				post :add_config_items, params: @asset_params
				
				expect(response).to be_successful
				ci = Cmdb::ConfigItem.find_by(name: @asset_params["items"][0]["Device"]["name"])
				ci.user_id.should be_nil
			end

			it "should not update used_by when ad_user is admin" do 
				@account.features.discovery_auto_assignment.create
				ad_user = create_ad_user({login_name: Faker::Name.name, itil_domain: Itil::Domain.create(name: "#{Faker::Name.name}.info")})
				ad_user.admin = true
				ad_user.save
				user = ad_user.user
				@asset_params["items"][0]["user"].merge!({"sAMAccountName" => ad_user.login_name, "fqdnDomain" => ad_user.itil_domain.name})
				post :add_config_items, params: @asset_params

				expect(response).to be_successful
				ci = Cmdb::ConfigItem.find_by(name: @asset_params["items"][0]["Device"]["name"])
				ci.user.should be_nil
				@account.features.discovery_auto_assignment.destroy
			end

			it "should update department when user is mapped to single department" do 
				@account.reload.features.discovery_auto_assignment.create
				ad_user = create_ad_user({login_name: Faker::Name.name, itil_domain: Itil::Domain.create(name: "#{Faker::Name.name}.info")})
				department = create_department
				user = ad_user.user
				user.department_users.build({:department_id => department.id})
				user.save
				@asset_params["items"][0]["user"].merge!({"sAMAccountName" => ad_user.login_name, "fqdnDomain" => ad_user.itil_domain.name})
				post :add_config_items, params: @asset_params

				expect(response).to be_successful
				ci = Cmdb::ConfigItem.find_by(name: @asset_params["items"][0]["Device"]["name"])
				ci.department_id.should be_eql department.id
				@account.features.reload.discovery_auto_assignment.destroy
			end

			it "should nullify asset department when user's department does not include asset's department" do
				@account.features.reload.discovery_auto_assignment.create
				department = create_department
				ci = create_config_item({:ci_type_id => @account.ci_types.laptop,:name => @asset_params["items"][0]["Device"]["name"], :department_id => department.id})
				ad_user = create_ad_user({login_name: Faker::Name.name, itil_domain: Itil::Domain.create(name: "#{Faker::Name.name}.info")})
				user = ad_user.user
				5.times {user.department_users.build({:department_id => create_department.id})}
				user.save
				@asset_params["items"][0]["user"].merge!({"sAMAccountName" => ad_user.login_name, "fqdnDomain" => ad_user.itil_domain.name})
				post :add_config_items, params: @asset_params

				expect(response).to be_successful
				ci.reload
				ci.department.should be_nil
				@account.features.reload.discovery_auto_assignment.destroy
			end

			describe "#for SCCM with Custom Fields Mapping" do
				before do
					@custom_fields_list = []
					field_type_vs_props = {
						"custom_text" => ["text", "string_ci_47"],
						"custom_bigint" => ["bigint", "bigint_ci_05"],
						"custom_number" => ["number", "decimal_ci_05"],
						"custom_paragraph" => ["paragraph", "text_ci_05"],
						"custom_checkbox" => ["checkbox", "boolean_ci_05"],
						"custom_dropdown" => ["dropdown", "string_ci_46"],
						"custom_date" => ["date", "datetime_ci_05"]
					}
					laptop_type = @account.ci_types.laptop
					laptop_type.path_ids.sort.each_with_index do |path_asset_type_id, level_number|
						table_name = "cmdb_ci_level_#{level_number}_fields"
						position = 1
						field_type_vs_props.each do |field_type, props|
							position += 1
							# Unique labels avoid .to_h collapsing duplicate keys when Faker collides across many fields.
							unique_label = "#{field_type}_lvl#{level_number}_ci#{path_asset_type_id}_p#{position}"
							@custom_fields_list << create_ci_type_field(ci_type_id: path_asset_type_id, field_type: field_type, col_type: props[0], position: position, table_name: table_name, column_name: props[1], label: unique_label)
						end
					end
				end

				before do
					@account.reload
					additional_info_hash = { 
						"AdditionalInfo" => {
							"custom_fields" => @custom_fields_list.map {|field| [field.label, get_fake_value_for(field)]}.to_h
						}
					}
					@asset_params["items"][0].merge!(additional_info_hash)

					post :add_config_items, params: @asset_params, as: :json
					expect(response).to be_successful
					resp_json = JSON.parse(response.body)
					resp_json["success"].should be_eql true
					@asset = Cmdb::ConfigItem.find_by(name: @asset_params["items"][0]["Device"]["name"])
					@asset.should_not be_nil
					@asset.ci_type_id.should be_eql @account.ci_types.laptop.id
				end

				it "should assign/update All custom fields supported (except nested_field)" do
					asset_type_properties = @asset.levelfield_values
					custom_fields = @asset_params["items"][0]["AdditionalInfo"]["custom_fields"]
					@custom_fields_list.each do |cf|
						assert_levelfield_matches_discovery_custom_field(cf, asset_type_properties, custom_fields)
					end
				end

				it "should nullify All custom fields supported (except checkbox)" do
					asset_type_properties = @asset.levelfield_values
					custom_fields = @asset_params["items"][0]["AdditionalInfo"]["custom_fields"]
					@custom_fields_list.each do |cf|
						assert_levelfield_matches_discovery_custom_field(cf, asset_type_properties, custom_fields)
					end

					@asset_params["items"][0]["AdditionalInfo"]["custom_fields"] = @custom_fields_list.map {|cf| [cf.label, ""]}.to_h
					post :add_config_items, params: @asset_params, as: :json
					expect(response).to be_successful
					resp_json = JSON.parse(response.body)
					resp_json["success"].should be_eql true
					
					@asset.reload
					asset_type_properties = @asset.levelfield_values
					@custom_fields_list.each do |cf|
						actual_value = asset_type_properties[cf.name].to_s
						if cf.col_type == "checkbox"
							actual_value.should_not be_eql @asset_params["items"][0]["AdditionalInfo"]["custom_fields"][cf.label].to_s
						else
							actual_value.should be_eql @asset_params["items"][0]["AdditionalInfo"]["custom_fields"][cf.label].to_s
						end
					end
				end

				it "should skip the assignment if validation fails" do
					asset_type_properties = @asset.levelfield_values
					custom_fields = @asset_params["items"][0]["AdditionalInfo"]["custom_fields"]
					@custom_fields_list.each do |cf|
						assert_levelfield_matches_discovery_custom_field(cf, asset_type_properties, custom_fields)
					end

					random_date_field = @custom_fields_list.find {|cf| cf.field_type == "custom_date" }
					old_date_value = @asset_params["items"][0]["AdditionalInfo"]["custom_fields"][random_date_field.label]
					invalid_format_date_value = "24-10-2019 13:54:00"

					@asset_params["items"][0]["AdditionalInfo"]["custom_fields"] = { random_date_field.label => invalid_format_date_value }
					post :add_config_items, params: @asset_params, as: :json
					expect(response).to be_successful
					resp_json = JSON.parse(response.body)
					resp_json["success"].should be_eql true

					@asset.reload
					@asset.send(random_date_field.name).to_fs(:db).should be_eql old_date_value
				end
			end

			describe "#enabling the SAM features" do 
				it "should add software information from Discovery" do
					new_software_name = Faker::Name.name
					app = @account.cmdb_applications.find_by(name: new_software_name)
					inst_count = (app.present?)? app.installation_count : 0
					ci_name = Faker::Name.name
					post :add_config_items, params: {"items":[{"Device":{"name":ci_name, "type":"Laptop", "serial_number":"PGR7241", "uuid":"47FC1D01-522A-11CB-A0D1-C1066C96E0F6", "model":"ThinkPad L430", "manufacturer":"LENOVO", "ip_address":"127.0.0.1"}, "ComputerInfo":{"bios":"LENOVO - 2500", "total_physical_memory":"3.58595657348633", "total_virtual_memory":"7.17013549804688"}, "OperatingSystem":{"os":"Microsoft Windows 7 Professional ", "os_version":"6.1.7601", "os_service_pack":"1.0"}, "Components":{"processor":[{"model":"Intel(R) Core(TM) i5-3230M CPU @ 2.60GHz", "manufacturer":"GenuineIntel", "cpu_speed":"2.601", "no_of_cores":"2"}], "memory":[{"socket":"ChannelA-DIMM0", "capacity":"4", "speed":"1600 MHz", "memory_type":"RDRAM"}], "logical_drive":[{"drive_name":"C", "drive_type":"Local", "file_type":"NTFS", "capacity":"79", "free_space":"16"}, {"drive_name":"D", "drive_type":"Local", "file_type":"NTFS", "capacity":"216", "free_space":"189"}, {"drive_name":"F", "drive_type":"-", "file_type":"", "capacity":"", "free_space":""}], "network_adapter":[{"nic":"1x1 11b/g/n Wireless LAN PCI Express Half Mini Card Adapter", "ip_addr":"192.168.5.14", "mac_address":"2C:D0:5A:44:9D:31", "dhcp_enabled":"True"}, {"nic":"Realtek PCIe GBE Family Controller", "ip_addr":"192.168.1.201", "mac_address":"3C:97:0E:9A:EC:59", "dhcp_enabled":"True"}, {"nic":"VirtualBox Host-Only Ethernet Adapter", "ip_addr":"169.254.82.248", "mac_address":"08:00:27:00:78:16", "dhcp_enabled":"True"}]}, "Softwares":{"applications":[{"softwareName":new_software_name, "softwareVersion":"-", "softwarePublisher":"-", "softwareLocation":"-", "softwareInstallDate":"-", "operatingSystem":"false"}]}, "AuditInfo":{"last_scan_time":"1438599897960", "last_scan_status":"0", "last_successful_audit_time":"1438599897960"}}]}
					app = @account.cmdb_applications.find_by(name: new_software_name)
					Sidekiq::Testing.inline! { Software::CmdbApplicationsSync.new.perform({account_id: @account.id}) }
					app.reload.installation_count.should be_eql inst_count + 1
					app.installed_machines.first.name.should be_eql ci_name
					expect(response).to be_successful
				end

				describe '#should update the installation_count from discovered machines' do 
					before do
						@software_name = Faker::Name.name
						@ci_name = Faker::Name.name
						@ci = create_config_item({:ci_type_id => @account.ci_types.laptop,:name => @ci_name})
						add_software_and_installation(@software_name,@ci.id)
					end 

					it "should incr the instltn cnt by 1 if the same s/w is discovered again" do
						prev_instll_count = @account.cmdb_applications.find_by(name: @software_name).installation_count
						post :add_config_items, params: {"items":[{"Device":{"name":"_ci_name", "type":"Laptop", "serial_number":"new_PGR7241000", "uuid":"new_47FC1D01-522A-11CB-A0D1-C1066C96E0F60000", "model":"ThinkPad L430", "manufacturer":"LENOVO", "ip_address":"127.0.0.2"}, "ComputerInfo":{"bios":"LENOVO - 2500", "total_physical_memory":"3.58595657348633", "total_virtual_memory":"7.17013549804688"}, "OperatingSystem":{"os":"Microsoft Windows 7 Professional ", "os_version":"6.1.7601", "os_service_pack":"1.0"}, "Components":{"processor":[{"model":"Intel(R) Core(TM) i5-3230M CPU @ 2.60GHz", "manufacturer":"GenuineIntel", "cpu_speed":"2.601", "no_of_cores":"2"}], "memory":[{"socket":"ChannelA-DIMM0", "capacity":"4", "speed":"1600 MHz", "memory_type":"RDRAM"}], "logical_drive":[{"drive_name":"C", "drive_type":"Local", "file_type":"NTFS", "capacity":"79", "free_space":"16"}, {"drive_name":"D", "drive_type":"Local", "file_type":"NTFS", "capacity":"216", "free_space":"189"}, {"drive_name":"F", "drive_type":"-", "file_type":"", "capacity":"", "free_space":""}], "network_adapter":[{"nic":"1x1 11b/g/n Wireless LAN PCI Express Half Mini Card Adapter", "ip_addr":"192.168.5.14", "mac_address":"2C:D0:5A:44:9D:31", "dhcp_enabled":"True"}, {"nic":"Realtek PCIe GBE Family Controller", "ip_addr":"192.168.1.201", "mac_address":"3C:97:0E:9A:EC:59", "dhcp_enabled":"True"}, {"nic":"VirtualBox Host-Only Ethernet Adapter", "ip_addr":"169.254.82.248", "mac_address":"08:00:27:00:78:16", "dhcp_enabled":"True"}]}, "Softwares":{"applications":[{"softwareName":@software_name , "softwareVersion":"-", "softwarePublisher":"-", "softwareLocation":"-", "softwareInstallDate":"-", "operatingSystem":"false"}]}, "AuditInfo":{"last_scan_time":"1438599897958", "last_scan_status":"0", "last_successful_audit_time":"1438599897958"}}]}
						app = @account.cmdb_applications.find_by(name: @software_name)
						Sidekiq::Testing.inline! { Software::CmdbApplicationsSync.new.perform({account_id: @account.id}) }
						app.reload.installation_count.should be_eql prev_instll_count + 1
						expect(response).to be_successful
					end 
				
					it "uninstallating a s/w should decrease the instltn cnt by 1" do 
						prev_instll_count = @account.cmdb_applications.find_by(name: @software_name).installation_count
						post :add_config_items, params: {"items":[{"Device":{"name":@ci_name, "type":"Hardware", "serial_number":"-", "uuid":"-", "model":"ThinkPad L430", "manufacturer":"LENOVO", "ip_address":"127.0.0.1"}, "ComputerInfo":{"bios":"LENOVO - 2500", "total_physical_memory":"3.58595657348633", "total_virtual_memory":"7.17013549804688"}, "OperatingSystem":{"os":"Microsoft Windows 7 Professional ", "os_version":"6.1.7601", "os_service_pack":"1.0"}, "Components":{"processor":[{"model":"Intel(R) Core(TM) i5-3230M CPU @ 2.60GHz", "manufacturer":"GenuineIntel", "cpu_speed":"2.601", "no_of_cores":"2"}], "memory":[{"socket":"ChannelA-DIMM0", "capacity":"4", "speed":"1600 MHz", "memory_type":"RDRAM"}], "logical_drive":[{"drive_name":"C", "drive_type":"Local", "file_type":"NTFS", "capacity":"79", "free_space":"16"}, {"drive_name":"D", "drive_type":"Local", "file_type":"NTFS", "capacity":"216", "free_space":"189"}, {"drive_name":"F", "drive_type":"-", "file_type":"", "capacity":"", "free_space":""}], "network_adapter":[{"nic":"1x1 11b/g/n Wireless LAN PCI Express Half Mini Card Adapter", "ip_addr":"192.168.5.14", "mac_address":"2C:D0:5A:44:9D:31", "dhcp_enabled":"True"}, {"nic":"Realtek PCIe GBE Family Controller", "ip_addr":"192.168.1.201", "mac_address":"3C:97:0E:9A:EC:59", "dhcp_enabled":"True"}, {"nic":"VirtualBox Host-Only Ethernet Adapter", "ip_addr":"169.254.82.248", "mac_address":"08:00:27:00:78:16", "dhcp_enabled":"True"}]}, "Softwares":{"applications":[{"softwareName":"New_software_", "softwareVersion":"-", "softwarePublisher":"-", "softwareLocation":"-", "softwareInstallDate":"-", "operatingSystem":"false"}]}, "AuditInfo":{"last_scan_time":"1438599897958", "last_scan_status":"0", "last_successful_audit_time":"1438599897958"}}]}
						app = @account.cmdb_applications.find_by(name: @software_name)
						Sidekiq::Testing.inline! { Software::CmdbApplicationsSync.new.perform({account_id: @account.id}) }
						app.reload.installation_count.should be_eql prev_instll_count - 1
						expect(response).to be_successful
					end 

					it "should update instltn properties" do 
						new_sw_version = "1.1"
						ci_name = Faker::Name.name
						post :add_config_items, params: {"items":[{"Device":{"name":ci_name, "type":"Laptop", "serial_number":"-", "uuid":"-", "model":"ThinkPad L430", "manufacturer":"LENOVO", "ip_address":"127.0.0.2"}, "ComputerInfo":{"bios":"LENOVO - 2500", "total_physical_memory":"3.58595657348633", "total_virtual_memory":"7.17013549804688"}, "OperatingSystem":{"os":"Microsoft Windows 7 Professional ", "os_version":"6.1.7601", "os_service_pack":"1.0"}, "Components":{"processor":[{"model":"Intel(R) Core(TM) i5-3230M CPU @ 2.60GHz", "manufacturer":"GenuineIntel", "cpu_speed":"2.601", "no_of_cores":"2"}], "memory":[{"socket":"ChannelA-DIMM0", "capacity":"4", "speed":"1600 MHz", "memory_type":"RDRAM"}], "logical_drive":[{"drive_name":"C", "drive_type":"Local", "file_type":"NTFS", "capacity":"79", "free_space":"16"}, {"drive_name":"D", "drive_type":"Local", "file_type":"NTFS", "capacity":"216", "free_space":"189"}, {"drive_name":"F", "drive_type":"-", "file_type":"", "capacity":"", "free_space":""}], "network_adapter":[{"nic":"1x1 11b/g/n Wireless LAN PCI Express Half Mini Card Adapter", "ip_addr":"192.168.5.14", "mac_address":"2C:D0:5A:44:9D:31", "dhcp_enabled":"True"}, {"nic":"Realtek PCIe GBE Family Controller", "ip_addr":"192.168.1.201", "mac_address":"3C:97:0E:9A:EC:59", "dhcp_enabled":"True"}, {"nic":"VirtualBox Host-Only Ethernet Adapter", "ip_addr":"169.254.82.248", "mac_address":"08:00:27:00:78:16", "dhcp_enabled":"True"}]}, "Softwares":{"applications":[{"softwareName":@software_name , "softwareVersion":new_sw_version, "softwarePublisher":"-", "softwareLocation":"-", "softwareInstallDate":"-", "operatingSystem":"false"}]}, "AuditInfo":{"last_scan_time":"1438599897958", "last_scan_status":"0", "last_successful_audit_time":"1438599897958"}}]}
						app = @account.cmdb_applications.find_by(name: @software_name)
						ci = @account.config_items.find_by(name: ci_name)
						app.application_installations.find_by(config_item_id: ci.id).application_version.should be_eql new_sw_version
						expect(response).to be_successful
					end 
				end 

				it "should not add the softwares scanned from Linux OS" do 
					lnx_software_name = Faker::Name.name
					post :add_config_items, params: {"items":[{"Device":{"name":"FDLLE024-FD7", "type":"Laptop", "serial_number":"PGR7241", "uuid":"47FC1D01-522A-11CB-A0D1-C1066C96E0F6", "model":"ThinkPad L430", "manufacturer":"LENOVO", "ip_address":"127.0.0.1"}, "ComputerInfo":{"bios":"LENOVO - 2500", "total_physical_memory":"3.58595657348633", "total_virtual_memory":"7.17013549804688"}, "OperatingSystem":{"os":"linux", "os_version":"6.1.7601", "os_service_pack":"1.0"}, "Components":{"processor":[{"model":"Intel(R) Core(TM) i5-3230M CPU @ 2.60GHz", "manufacturer":"GenuineIntel", "cpu_speed":"2.601", "no_of_cores":"2"}], "memory":[{"socket":"ChannelA-DIMM0", "capacity":"4", "speed":"1600 MHz", "memory_type":"RDRAM"}], "logical_drive":[{"drive_name":"C", "drive_type":"Local", "file_type":"NTFS", "capacity":"79", "free_space":"16"}, {"drive_name":"D", "drive_type":"Local", "file_type":"NTFS", "capacity":"216", "free_space":"189"}, {"drive_name":"F", "drive_type":"-", "file_type":"", "capacity":"", "free_space":""}], "network_adapter":[{"nic":"1x1 11b/g/n Wireless LAN PCI Express Half Mini Card Adapter", "ip_addr":"192.168.5.14", "mac_address":"2C:D0:5A:44:9D:31", "dhcp_enabled":"True"}, {"nic":"Realtek PCIe GBE Family Controller", "ip_addr":"192.168.1.201", "mac_address":"3C:97:0E:9A:EC:59", "dhcp_enabled":"True"}, {"nic":"VirtualBox Host-Only Ethernet Adapter", "ip_addr":"169.254.82.248", "mac_address":"08:00:27:00:78:16", "dhcp_enabled":"True"}]}, "Softwares":{"applications":[{"softwareName":lnx_software_name, "softwareVersion":"-", "softwarePublisher":"-", "softwareLocation":"-", "softwareInstallDate":"-", "operatingSystem":"false"}]}, "AuditInfo":{"last_scan_time":"1438599897958", "last_scan_status":"0", "last_successful_audit_time":"1438599897958"}}]}
					app = @account.cmdb_applications.find_by(name: lnx_software_name)
					app.should be_nil
					expect(response).to be_successful
				end 

				it "should categorize and auto-tag the newly discovered software" do
					sw_name = "uTorrent"
					app = @account.cmdb_applications.find_by(name: sw_name)
					app.destroy if app
					post :add_config_items, params: {"items":[{"Device":{"name":"Adobe_ci", "type":"Laptop", "serial_number":"PGR7241", "uuid":"47FC1D01-522A-11CB-A0D1-C1066C96E0F6", "model":"ThinkPad L430", "manufacturer":"LENOVO", "ip_address":"127.0.0.1"}, "ComputerInfo":{"bios":"LENOVO - 2500", "total_physical_memory":"3.58595657348633", "total_virtual_memory":"7.17013549804688"}, "OperatingSystem":{"os":"Microsoft Windows 7 Professional", "os_version":"6.1.7601", "os_service_pack":"1.0"}, "Components":{"processor":[{"model":"Intel(R) Core(TM) i5-3230M CPU @ 2.60GHz", "manufacturer":"GenuineIntel", "cpu_speed":"2.601", "no_of_cores":"2"}], "memory":[{"socket":"ChannelA-DIMM0", "capacity":"4", "speed":"1600 MHz", "memory_type":"RDRAM"}], "logical_drive":[{"drive_name":"C", "drive_type":"Local", "file_type":"NTFS", "capacity":"79", "free_space":"16"}, {"drive_name":"D", "drive_type":"Local", "file_type":"NTFS", "capacity":"216", "free_space":"189"}, {"drive_name":"F", "drive_type":"-", "file_type":"", "capacity":"", "free_space":""}], "network_adapter":[{"nic":"1x1 11b/g/n Wireless LAN PCI Express Half Mini Card Adapter", "ip_addr":"192.168.5.14", "mac_address":"2C:D0:5A:44:9D:31", "dhcp_enabled":"True"}, {"nic":"Realtek PCIe GBE Family Controller", "ip_addr":"192.168.1.201", "mac_address":"3C:97:0E:9A:EC:59", "dhcp_enabled":"True"}, {"nic":"VirtualBox Host-Only Ethernet Adapter", "ip_addr":"169.254.82.248", "mac_address":"08:00:27:00:78:16", "dhcp_enabled":"True"}]}, "Softwares":{"applications":[{"softwareName":sw_name, "softwareVersion":"-", "softwarePublisher":"-", "softwareLocation":"-", "softwareInstallDate":"-", "operatingSystem":"false"}]}, "AuditInfo":{"last_scan_time":"1438599897958", "last_scan_status":"0", "last_successful_audit_time":"1438599897958"}}]}
					app = @account.cmdb_applications.find_by(name: sw_name)
					app.status_id.should be_eql Cmdb::Application::STATUS_CODES.key(:restricted)
					expect(response).to be_successful
				end 

  it 'should set empty software version if sanitized version is greater than max limit' do
    app_version = 'j' * (Cmdb::Discovery::Constants::TEXT_FIELD_MAX_LENGTH + 1) # greater than 255 chars
    sw_name = "uTorrent_#{Time.zone.now.to_i}"

    post :add_config_items, params: {"items":[{"Device":{"name":"test_app_version_#{Time.zone.now.to_i}", "type":"Laptop", "serial_number":"PGR7241", "uuid":"47FC1D01-522A-11CB-A0D1-C1066C96E0F6", "model":"ThinkPad L430", "manufacturer":"LENOVO", "ip_address":"127.0.0.1"}, "ComputerInfo":{"bios":"LENOVO - 2500", "total_physical_memory":"3.58595657348633", "total_virtual_memory":"7.17013549804688"}, "OperatingSystem":{"os":"Microsoft Windows 7 Professional", "os_version":"6.1.7601", "os_service_pack":"1.0"}, "Components":{"processor":[{"model":"Intel(R) Core(TM) i5-3230M CPU @ 2.60GHz", "manufacturer":"GenuineIntel", "cpu_speed":"2.601", "no_of_cores":"2"}], "memory":[{"socket":"ChannelA-DIMM0", "capacity":"4", "speed":"1600 MHz", "memory_type":"RDRAM"}], "logical_drive":[{"drive_name":"C", "drive_type":"Local", "file_type":"NTFS", "capacity":"79", "free_space":"16"}, {"drive_name":"D", "drive_type":"Local", "file_type":"NTFS", "capacity":"216", "free_space":"189"}, {"drive_name":"F", "drive_type":"-", "file_type":"", "capacity":"", "free_space":""}], "network_adapter":[{"nic":"1x1 11b/g/n Wireless LAN PCI Express Half Mini Card Adapter", "ip_addr":"192.168.5.14", "mac_address":"2C:D0:5A:44:9D:31", "dhcp_enabled":"True"}, {"nic":"Realtek PCIe GBE Family Controller", "ip_addr":"192.168.1.201", "mac_address":"3C:97:0E:9A:EC:59", "dhcp_enabled":"True"}, {"nic":"VirtualBox Host-Only Ethernet Adapter", "ip_addr":"169.254.82.248", "mac_address":"08:00:27:00:78:16", "dhcp_enabled":"True"}]}, "Softwares":{"applications":[{"softwareName":sw_name, "softwareVersion":app_version, "softwarePublisher":"-", "softwareLocation":"-", "softwareInstallDate":"-", "operatingSystem":"false"}]}, "AuditInfo":{"last_scan_time":"1438599897958", "last_scan_status":"0", "last_successful_audit_time":"1438599897958"}}]}

    app = @account.cmdb_applications.find_by(name: sw_name)
    app_inst = app.application_installations.first
    expect(app_inst.application_version).to be_nil
  end

  it 'should set software version if sanitized version is less than max limit' do
    app_version = "19.4.2<html>\u0000\u0000\u0001"
    sw_name = "uTorrent_#{Time.zone.now.to_i}"

    post :add_config_items, params: {"items":[{"Device":{"name":"test_app_version_#{Time.zone.now.to_i}", "type":"Laptop", "serial_number":"PGR7241", "uuid":"47FC1D01-522A-11CB-A0D1-C1066C96E0F6", "model":"ThinkPad L430", "manufacturer":"LENOVO", "ip_address":"127.0.0.1"}, "ComputerInfo":{"bios":"LENOVO - 2500", "total_physical_memory":"3.58595657348633", "total_virtual_memory":"7.17013549804688"}, "OperatingSystem":{"os":"Microsoft Windows 7 Professional", "os_version":"6.1.7601", "os_service_pack":"1.0"}, "Components":{"processor":[{"model":"Intel(R) Core(TM) i5-3230M CPU @ 2.60GHz", "manufacturer":"GenuineIntel", "cpu_speed":"2.601", "no_of_cores":"2"}], "memory":[{"socket":"ChannelA-DIMM0", "capacity":"4", "speed":"1600 MHz", "memory_type":"RDRAM"}], "logical_drive":[{"drive_name":"C", "drive_type":"Local", "file_type":"NTFS", "capacity":"79", "free_space":"16"}, {"drive_name":"D", "drive_type":"Local", "file_type":"NTFS", "capacity":"216", "free_space":"189"}, {"drive_name":"F", "drive_type":"-", "file_type":"", "capacity":"", "free_space":""}], "network_adapter":[{"nic":"1x1 11b/g/n Wireless LAN PCI Express Half Mini Card Adapter", "ip_addr":"192.168.5.14", "mac_address":"2C:D0:5A:44:9D:31", "dhcp_enabled":"True"}, {"nic":"Realtek PCIe GBE Family Controller", "ip_addr":"192.168.1.201", "mac_address":"3C:97:0E:9A:EC:59", "dhcp_enabled":"True"}, {"nic":"VirtualBox Host-Only Ethernet Adapter", "ip_addr":"169.254.82.248", "mac_address":"08:00:27:00:78:16", "dhcp_enabled":"True"}]}, "Softwares":{"applications":[{"softwareName":sw_name, "softwareVersion":app_version, "softwarePublisher":"-", "softwareLocation":"-", "softwareInstallDate":"-", "operatingSystem":"false"}]}, "AuditInfo":{"last_scan_time":"1438599897958", "last_scan_status":"0", "last_successful_audit_time":"1438599897958"}}]}

    app = @account.cmdb_applications.find_by(name: sw_name)
    app_inst = app.application_installations.first
    expected_app_version = RailsFullSanitizer.sanitize(Helpdesk::HtmlSanitizer.clean(app_version).try(:gsub, '&amp;', '&'))
    expect(app_inst.application_version).to be_eql(expected_app_version)
  end

			end 
			context '#add_config_items for serial number validation' do
			  before do
				@existing_asset_one = create_config_item({ name: 'Test Asset Name', ci_type_id: @account.ci_types.computer.id, level_field_attributes: { "serial_number_#{@account.ci_types.hardware.id}": 'TESTSERIAL1' }})
				@existing_asset_two = create_config_item({ name: 'Test Asset Name', ci_type_id: @account.ci_types.computer.id, level_field_attributes: { "serial_number_#{@account.ci_types.hardware.id}": 'TESTSERIAL2' }})
			  end

			  it 'should create a new asset if asset name is same but serial number is different for existing assets' do
			  	new_asset_serial_number = 'TESTSERIAL3'
			  	@asset_params['items'][0]['Device']['name'] = @existing_asset_one.name
			  	@asset_params['items'][0]['Device']['serial_number'] = new_asset_serial_number
			  	post :add_config_items, params: @asset_params
			  	new_asset = Cmdb::CiLevel_0Field.find_by(account_id:  @account.id, string_ci_02: new_asset_serial_number)
			  	expect(new_asset).not_to be_nil
			  	expect(new_asset.config_item_id).not_to eq(@existing_asset_one.id)
			  	expect(new_asset.config_item_id).not_to eq(@existing_asset_two.id)
			  	new_asset.destroy
			  end

			  it 'should not create a new asset if serial number is empty' do
			  	@asset_params['items'][0]['Device']['name'] = @existing_asset_one.name
			  	@asset_params['items'][0]['Device']['serial_number'] = ''
			  	post :add_config_items, params: @asset_params
			  	expect(@account.config_items.where(name: 'Test Asset Name').count).to eq(2)
			  end

			  it 'should not create a new asset if serial number is invalid' do
			  	@asset_params['items'][0]['Device']['name'] = @existing_asset_one.name
			  	@asset_params['items'][0]['Device']['serial_number'] = 'SERIAL#'
			  	post :add_config_items, params: @asset_params
			  	expect(@account.config_items.where(name: 'Test Asset Name').count).to eq(2)
			  end
			end
		end
		describe "#ad_user_fields_mapping" do
			before do
				@account.reload
				@tmp_probe = FactoryBot.create(:itil_probe, :serial_number => Time.now.to_i.to_s , :account_id => @account.id)
				request.headers["AccessKey"] = @tmp_probe.jwt_access_key
			end

			it "should fetch probe's user field mapping" do
				get :ad_user_fields_mapping
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json["success"].should be_eql true
				resp_json["data"].should be_eql @tmp_probe.ad_user_field_mapping.ad_user_attributes
        trend = Itil::ProbeDataTrend.find_by(probe_id: @tmp_probe.id)
        expect(trend.version).to be_eql(@tmp_probe.version)
			end

			it "should fetch default user field mapping" do
				@tmp_probe.ad_user_field_mapping_id = nil
				@tmp_probe.save!
				get :ad_user_fields_mapping
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json["success"].should be_eql true
				resp_json["data"].should be_eql Cmdb::AdUserFieldMapping.default_mappings.first.ad_user_attributes
			end

			it "should throw error if the probe's user field mapping record not found" do
				@tmp_probe.ad_user_field_mapping_id = 150
				@tmp_probe.save!
				get :ad_user_fields_mapping
        trend = Itil::ProbeDataTrend.find_by(probe_id: @tmp_probe.id)
        error_msg = {action: :ad_user_fields_mapping, error_code: 203, errors: "Couldn't find Cmdb::AdUserFieldMapping with 'id'=150 [WHERE `ad_user_field_mappings`.`account_id` = ?]" }
        expect(trend.last_error).to be_eql(error_msg.inspect)
				response.should be_discovery_response_with_success_and_errors :success => false, :error_code => 203, :errors => "Couldn't find Cmdb::AdUserFieldMapping with 'id'=150 [WHERE `ad_user_field_mappings`.`account_id` = ?]"
			end
		end

		describe "#synchoronize" do
			before do
				@account.reload
				request.headers["AccessKey"] = get_probe.jwt_access_key
			end

			it "should send User Import Notification after user sync is done" do
				current_size = Sidekiq::Queues.jobs_by_queue['heavyjob_high'].count unless get_probe.user.nil?
				post :synchoronize, params: { :type => "user", :sync => "done" }
				expect(response).to be_successful
				JSON.parse(response.body)["success"].should be_eql true
				expect(Sidekiq::Queues.jobs_by_queue['heavyjob_high'].count).to eql(current_size + 1) unless get_probe.user.nil?
        trend = Itil::ProbeDataTrend.find_by(probe_id: get_probe.id)
        expect(trend.version).to be_eql(get_probe.version)
			end

			it "should not send User Import Notification after user sync is done in sccm probe" do
				probe = get_probe
				probe.configuration_type = Itil::Probe::TYPE[:sccm]
				probe.save
				current_size = Sidekiq::Queues.jobs_by_queue['heavyjob_high'].count unless probe.user.nil?
				post :synchoronize, params: { :type => "user", :sync => "done" }
				expect(response).to be_successful
				JSON.parse(response.body)["success"].should be_eql true
				expect(Sidekiq::Queues.jobs_by_queue['heavyjob_high'].count).to eql(current_size) unless probe.user.nil?
				probe.configuration_type = Itil::Probe::TYPE[:discovery]
				probe.save
			end

			it "should fail if insufficient/invalid params passed" do
				post :synchoronize, params: { :type => "user" }
				response.should be_discovery_response_with_success_and_errors :success => false, :errors => "unknown action"
        trend = Itil::ProbeDataTrend.find_by(probe_id: get_probe.id)
        error_msg = {action: :synchoronize, error_code: 203, errors: 'unknown action' }
        expect(trend.last_error).to be_eql(error_msg.inspect)
				JSON.parse(response.body)["error_code"].should be_eql Cmdb::Client::DiscoveryErrors::ERROR_CODES_BY_KEY[:other_exceptions]
			end
		end

		describe "#check_for_update" do
			before do
				@account.reload
				request.headers["AccessKey"] = get_probe.jwt_access_key
			end

			it "should return latest version if update is available" do
				latest_version = manifest_version
				request.headers["HTTP_PROBEVERSION"] = "2.0.0"
				get :check_for_update
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json["update_available"].should be_eql true
				resp_json["latest_version"].should be_eql latest_version
        trend = Itil::ProbeDataTrend.find_by(probe_id: get_probe.id)
        expect(trend.version).to be_eql(get_probe.version)
			end

      it 'should return error when invalid credentials are passed' do
        # Flip a byte in the payload/signature (not the last char), matching other invalid-key
        # examples; altering only the final JWT character can leave S3 reached with a key that
        # still verifies, and then manifest read fails with bucket errors in CI.
        allow(CloudAdapter::Storage).to receive(:read).and_wrap_original do |original, path, bucket_name, *rest|
          next original.call(path, bucket_name, *rest) unless path.to_s.end_with?('-manifest.json')

          '{"ProductName":"Test","ProductVersion":"9.9.9"}'
        end
        request.headers['RegistrationKey'] = current_account.registration_key(:probe)
        ak = probe.jwt_access_key.dup
        ak[50] = ((ak[50] == 'a') ? 'b' : 'a')
        request.headers['AccessKey'] = ak
        get :check_for_update, format: 'json'
        expect(response).to be_successful
        probe.reload
        data_trend = Itil::ProbeDataTrend.find_by(probe_id: probe.id, version: probe.version)
        error_msg = { action: :check_for_update, error_code: 203, errors: 'Signature verification raised'}
        expect(data_trend.last_error).to be_eql(error_msg.inspect)
      end

			it "should return update_available => false if the current probe is already in latest version" do
				request.headers["HTTP_PROBEVERSION"] = manifest_version
				get :check_for_update
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				resp_json["update_available"].should be_eql false
			end
		end

		describe "#download_latest" do
			it "should download the latest agent available" do
				request.headers["AccessKey"] = get_probe.jwt_access_key
				get :download_latest
				expect(response).to be_successful
			end
		end

  describe '#fetch_oids' do
		before do
			@account.reload
    end

    it 'should fetch the OIDs from S3 if OIDs are present' do
			request.headers['AccessKey'] = get_probe.jwt_access_key
			allow(CloudAdapter::Storage).to receive(:exists?).and_return(true)
      get :fetch_oids, params: { version: '2' }
      expect(response).to be_successful
      JSON.parse(response.body)['success'].should be_eql true
    end

    it 'should display reason if no OIDs were present in bucket' do
			request.headers['AccessKey'] = get_probe.jwt_access_key
			allow(CloudAdapter::Storage).to receive(:exists?).and_return(false)
      request.headers['HTTP_PROBEVERSION'] = '4.6.0'
      get :fetch_oids
			expect(response).to be_successful
			response_body = JSON.parse(response.body)
			response_body['success'].should be_eql false
			response_body['reason'].should be_eql 'OIDs were not found'
    end

		it 'should return json version cannot be blank when version is empty and probe version > 4.7' do
			request.headers['AccessKey'] = get_probe.jwt_access_key
			request.headers['HTTP_PROBEVERSION'] = '4.8.0'
			get :fetch_oids
			response_body = JSON.parse(response.body)
			response_body['success'].should be_eql false
			response_body['reason'].should be_eql 'version cannot be blank'
		end

		it 'should return json version must be within 2 - 10 when version is out of limit and probe version > 4.7' do
			request.headers['AccessKey'] = get_probe.jwt_access_key
			request.headers['HTTP_PROBEVERSION'] = '4.8.0'
			get :fetch_oids, params: { version: '11' }
			response_body = JSON.parse(response.body)
			response_body['success'].should be_eql false
			response_body['reason'].should be_eql 'version must be within 2 - 10'
		end

		it 'should return new set of oids when correct version number is sent' do
			request.headers['AccessKey'] = get_probe.jwt_access_key
			request.headers['HTTP_PROBEVERSION'] = '4.8.0'

			allow(CloudAdapter::Storage).to receive(:exists?).and_return(true)
			get :fetch_oids, params: { version: '2' }

			response_body = JSON.parse(response.body)
			response_body['success'].should be_eql true
			response_body["csv_data"].split(',')[3].starts_with?('type_fields').should be_eql true
		end
  end

  describe '#discovery_configurations' do
		before do
			@account.reload
			login_admin
			request.headers['AccessKey'] = get_probe.jwt_access_key
    end

    %w[snmp_discovery_skip_match_ip discovery_daily_audit native_discovery_cloud_recon_v2 itam_advanced].each do |configuration_name|
      it "should fetch and return true if #{configuration_name} configuration is enabled" do
        enable_discovery_configuration_feature(configuration_name)
        get :discovery_configurations
        expect(response).to be_successful
        JSON.parse(response.body)[configuration_name].should be_truthy
      ensure
        disable_discovery_configuration_feature(configuration_name)
      end

      it "should fetch and return false if #{configuration_name} configuration is not enabled" do
        disable_discovery_configuration_feature(configuration_name)
        get :discovery_configurations
        expect(response).to be_successful
        JSON.parse(response.body)[configuration_name].should be_falsey
      end
    end

		it 'should send reports configuration if version >= 4.14.0' do
			request.headers['PROBEVERSION'] = '4.14.0'
			add_reports_config(get_probe)
			get :discovery_configurations
      expect(response).to be_successful
			parsed_response = JSON.parse(response.body)
      expect(parsed_response.keys.count).to be_eql 6
			expect(parsed_response.keys).to include('send_error_report', 'send_scan_report')
		end

		it 'should not send reports configuration if version < 4.14.0' do
			request.headers['PROBEVERSION'] = '4.13.0'
			add_reports_config(get_probe)
			get :discovery_configurations
      expect(response).to be_successful
			parsed_response = JSON.parse(response.body)
      expect(parsed_response.keys.count).to be_eql 4
			expect(parsed_response.keys).not_to include('send_error_report', 'send_scan_report')
		end

		it 'should send empty hash if reports is not configured and version is 4.14.0' do
			request.headers['PROBEVERSION'] = '4.14.0'
			get :discovery_configurations
      expect(response).to be_successful
			parsed_response = JSON.parse(response.body)
      expect(parsed_response.keys.count).to be_eql 6
			expect(parsed_response.keys).to include('send_error_report', 'send_scan_report')
		end

		it 'should send reports configuration as disabled if reports configuration is turned off' do
			request.headers['PROBEVERSION'] = '4.14.0'
			add_reports_config(get_probe, { send_error_report: { is_enabled: false }, send_scan_report: { is_enabled: false, report_day: nil, report_at: nil, report_frequency: nil } })
			get :discovery_configurations
      expect(response).to be_successful
			parsed_response = JSON.parse(response.body)
      expect(parsed_response.keys.count).to be_eql 6
			expect(parsed_response.keys).to include('send_error_report', 'send_scan_report')
			expect(parsed_response["send_error_report"]["is_enabled"]).to be_eql false
			expect(parsed_response["send_scan_report"]["is_enabled"]).to be_eql false
		end

		it 'should remove probe reports configuration when itam advanced is enabled' do
			request.headers['PROBEVERSION'] = '5.4.0'
			@account.enable_itam_advanced!
			add_reports_config(get_probe, { send_error_report: { is_enabled: false }, send_scan_report: { is_enabled: true, report_day: 2, report_at: '13:00', report_frequency: 'daily' } })
			get :discovery_configurations
			@response.should be_successful
			response = JSON.parse(@response.body)
			expect(response.keys.count).to be_eql 6
			expect(response.keys).to include('send_error_report', 'send_scan_report')
			expect(response["send_scan_report"]).to be_blank
		end

		it 'should not remove probe reports configuration if scan report is not configured' do
			request.headers['PROBEVERSION'] = '5.4.0'
			@account.enable_itam_advanced!
			add_reports_config(get_probe, { send_error_report: { is_enabled: false }, send_scan_report: {} })
			get :discovery_configurations
			@response.should be_successful
			response = JSON.parse(@response.body)
			expect(response.keys.count).to be_eql 6
			expect(response["send_scan_report"]).to be_blank
		end
  end

	describe '#report_urls' do
		before do
			@account.reload
			request.headers["AccessKey"] = get_probe.jwt_access_key
			@url = "https://assets-discovery.s3.amazonaws.com/probe_email_reports/#{@account.id}/#{get_probe.id}/#{@file}?X-Amz-Algorithm=AWS4-HMAC-SHA256&X-Amz-Credential=ASIAWN5WTOFML6KBLDWW%2F20220920%2Fus-east-1%2Fs3%2Faws4_request&X-Amz-Date=20220920T124620Z&X-Amz-Expires=300&X-Amz-Security-Token=%22IQoJb3JpZ2luX2VjELT%2F%2F%2F%2F%2F%2F%2F%2F%2F%2FwEaCXVzLWVhc3QtMSJIMEYCIQD%2FWMVZ3kW0U2RFuW%2BYM479xVpiv7HmePelZdooxBK9jwIhAO%2BguuqmwGV0GADSfe6fsMAhE1p%2BmckMSzj%2FaoB3y0lAKpMDCF0QABoMNDQyMjI3NzE2NDQwIgwvWbw7OYEtzI%2FCEagq8AKUZONdvE1X38fgTnOsNn8pdGYQEN7mavbM781bmxP2XP0U31AUEqiVtQUI2%2FRjI%2Fo7n30Cd1Qe2yLiGjNTYwBS5f05yGYJ9Mbc4wszSpwz03i8dgbXk692I7Eza9PZIjFUal2CHWqm%2B0tVwC%2FarZeKbUgHoNKq41vSZz7o27qvcCYqmsiONusdTqlVJfXk3lWnl4nkOce%2BuDN5HVcIN2CvDzR45VQnu21kNHa2Vf9%2FeNVOZbkD5npV1LRPqZCOyFc8n3%2BYgj0XwHbakrkhmmprpzXF%2F0GIQKfWvS5wTqcchQCAvxefR%2BwV1WACgxn%2BKklSnPk7l3dnM%2FAZbR3m6GsHBkk6BlpxDcLEimVs6IG1W%2BJRueJiZz%2BVmRGqZB2hW3IQheFOBjmT12ThS4luJ8lJvvl1imNMvKTuXxux87WOoIXfJXIUj79CNFztXKEL4Kwb1XMd7huu4qymJW4t4W4ZUXcEq09%2BfiKR2AoX6rEp9TDezKaZBjqZASqHgqFGt3iCe1D6K168lMVvc0RyLB%2B%2BZXteuA2FEMdyTRGgoOPwP0iAIuq2tTbxXdeqB8yyuYFZPCI5AUBaxK1wlW6k7gGHCy7nxlyTen2jzV%2BnXpbH969TAtqPIB%2BwJlsw1uwxnaEcDJfP6FIda5H%2B0hoSdFLpnVNy%2FxLnF7FB2t0g8pDZMVm9vyYk%2FIXfoj0CMc3gKNxuHw%3D%3D%22&X-Amz-SignedHeaders=host&X-Amz-Signature=13925b14b236cd1a50a7fac51da7c3179a3275f7846cb74aa664f8c3647df837"
		end

		it 'should fetch presigned urls for all 4 files for standard probe' do
			get_probe.update(configuration_type: 1)
			allow(CloudAdapter::Storage).to receive(:url_for).and_return(@url)
			get :report_urls
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			expect(response_json["success"]).to be_eql true
			expect(response_json["urls"].keys).to be_eql %w(summary.json device_errors.csv domain_summary.csv iprange_summary.csv)
			response_json["urls"].values.each do |url|
				expect(url).to include("X-Amz-Algorithm", "X-Amz-Credential", "X-Amz-Date", "X-Amz-Expires", "X-Amz-SignedHeaders", "X-Amz-Signature")
				expect(url).to include("#{@account.id}", "#{get_probe.id}")
			end
      trend = Itil::ProbeDataTrend.find_by(probe_id: get_probe.id)
      expect(trend.version).to be_eql(get_probe.version)
		end

		it 'should fetch presigned urls for the 2 files for SCCM probe' do
			get_probe.update(configuration_type: 2)
			allow(CloudAdapter::Storage).to receive(:url_for).and_return(@url)
			get :report_urls
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			expect(response_json["success"]).to be_eql true
			expect(response_json["urls"].keys).to be_eql %w(summary.json device_errors.csv)
			response_json["urls"].values.each do |url|
				expect(url).to include("X-Amz-Algorithm", "X-Amz-Credential", "X-Amz-Date", "X-Amz-Expires", "X-Amz-SignedHeaders", "X-Amz-Signature")
				expect(url).to include("#{@account.id}", "#{get_probe.id}")
			end
    end

    it 'should fetch presigned url for log files' do
			get_probe.update(configuration_type: 1)
			allow(CloudAdapter::Storage).to receive(:url_for).and_return(@url)
			get :report_urls, params: { files: %w(agent_tasks device_errors).to_json }
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			expect(response_json["success"]).to be_eql true
			expect(response_json["urls"].keys).to be_eql %w(agent_tasks_log.json device_errors_log.json)
			response_json["urls"].values.each do |url|
				expect(url).to include("X-Amz-Algorithm", "X-Amz-Credential", "X-Amz-Date", "X-Amz-Expires", "X-Amz-SignedHeaders", "X-Amz-Signature")
				expect(url).to include("#{@account.id}", "#{get_probe.id}")
			end
    end

		it 'should fetch presigned url for log file for agent_tasks_log.json alone' do
			get_probe.update(configuration_type: 1)
			allow(CloudAdapter::Storage).to receive(:url_for).and_return(@url)
			get :report_urls, params: { files: %w(agent_tasks).to_json }
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			expect(response_json["success"]).to be_eql true
			expect(response_json["urls"].keys).to be_eql %w(agent_tasks_log.json)
			response_json["urls"].values.each do |url|
				expect(url).to include("X-Amz-Algorithm", "X-Amz-Credential", "X-Amz-Date", "X-Amz-Expires", "X-Amz-SignedHeaders", "X-Amz-Signature")
				expect(url).to include("#{@account.id}", "#{get_probe.id}")
			end
		end

		it 'should return failure response on error' do
      get_probe.update(configuration_type: 2)
			request.headers['AccessKey'] = get_probe.jwt_access_key
			allow(CloudAdapter::Storage).to receive(:url_for).and_raise(StandardError)
			get :report_urls
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			expect(response_json.count).to be_eql 2
			expect(response_json["success"]).to be_eql false
      trend = Itil::ProbeDataTrend.find_by(probe_id: get_probe.id)
      error_msg = {action: :report_urls, error_code: 203, errors: 'StandardError' }
      expect(trend.last_error).to be_eql(error_msg.inspect)
		end
  end

	describe '#log-errors' do
		before(:each) do
			@account.reload
			request.headers["AccessKey"] = get_probe.jwt_access_key
    end

    it 'should enqueue ProbeErrorLogger successfully for device errors' do
			request.headers['AccessKey'] = get_probe.jwt_access_key
			expect(SidekiqWorker).to receive(:enqueue).with(Cmdb::ProbeErrorLogger, { probe_id: get_probe.id, device_error_logs: 'true', agent_task_logs: 'false' }).at_least(:once)
			get :log_errors, params: { device_errors_uploaded: true, agent_tasks_uploaded: false }
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			expect(response_json["success"]).to be_eql true
			expect(response_json["message"]).to be_eql 'ProbeErrorLogger has been enqueued successfully'
    end

		it 'should enqueue ProbeErrorLogger successfully for agent tasks' do
			request.headers['AccessKey'] = get_probe.jwt_access_key
			expect(SidekiqWorker).to receive(:enqueue).with(Cmdb::ProbeErrorLogger, { probe_id: get_probe.id, device_error_logs: 'false', agent_task_logs: 'true' }).at_least(:once)
			get :log_errors, params: { device_errors_uploaded: false, agent_tasks_uploaded: true }
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			expect(response_json["success"]).to be_eql true
			expect(response_json["message"]).to be_eql 'ProbeErrorLogger has been enqueued successfully'
		end

    it 'should give error response when there are errors while enqueueing worker' do
			request.headers['AccessKey'] = get_probe.jwt_access_key
			allow(SidekiqWorker).to receive(:enqueue).and_raise(StandardError)
      get :log_errors, params: { device_errors_uploaded: true, agent_tasks_uploaded: true }
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			expect(response_json["success"]).to be_eql false
			trend = Itil::ProbeDataTrend.find_by(probe_id: get_probe.id)
			error_msg = {action: :log_errors, error_code: 203, errors: 'StandardError' }
      		expect(trend.last_error).to be_eql(error_msg.inspect)
    end
	end

	describe '#asset-audit', :sidekiq_testing_inline do
		before do
			@account.reload
			request.headers["AccessKey"] = get_probe.jwt_access_key
			@asset_params = {
				'items':[
					{
						'Device':{
							serial_number: Time.zone.now.strftime("%s%L"),
							type: 'Laptop',
							model: "Model_#{Faker::Name.name}",
							manufacturer: "Manufacturer_#{Faker::Company.name}",
							name: "DESKTOP-#{Faker::Name.name}" + Time.current.strftime("%s"),
							mac_address: []
						},
						'AuditInfo':{
							'last_successful_audit_time': Time.now.to_i * 1000
						}
					}]
					}.with_indifferent_access
		end

		context 'itam advanced' do
			before(:each) do
				@account.reload
				@account.features.reload.discovery_daily_audit.create
				@account.enable_itam_advanced!
			end

			after(:each) do
				@account.clear_itam_advanced!
			end

			it 'should not update last audit date if itam_advanced flag is not present' do
				post :asset_audit, params: @asset_params
				expect(response).to be_successful
				resp_json = JSON.parse(response.body)
				expect(resp_json['success']).to be_eql false
				expect(resp_json['message']).to be_eql 'ITAM basic features are not accessible when ITAM advanced mode is enabled'
			end
		end

		it 'should not update last audit date if discovery_daily_audit feature is not present' do
			@account.features.reload.discovery_daily_audit.destroy
			post :asset_audit, params: @asset_params
			expect(response).to be_successful
			resp_json = JSON.parse(response.body)
			resp_json['success'].should be_eql false
			resp_json['message'].should be_eql 'Discovery Last Audit Update feature is not present in the account'
			@account.features.reload.discovery_daily_audit.create
		end

		it 'should update last audit time for computer assets' do
			@account.features.reload.discovery_daily_audit.create
			ci = create_config_item({ ci_type_id: @account.ci_types.laptop, name: @asset_params['items'][0]['Device']['name'], level_field_attributes: { "serial_number_#{@account.ci_types.hardware.id}": @asset_params['items'][0]['Device']['serial_number'] } })
			post :asset_audit, params: @asset_params
			expect(response).to be_successful
			resp_json = JSON.parse(response.body)
			resp_json['success'].should be_eql true
			resp_json['message'].should be_eql 'Asset identification info has been enqueued successfully'
			audit_time = Time.zone.at(@asset_params['items'][0]['AuditInfo']['last_successful_audit_time'] / 1000).beginning_of_minute.to_i
			audit_time.should be_eql ci.reload.levelfield_values["last_audit_date_#{@account.ci_types.hardware.id}"].to_i
		ensure
			ci.destroy
		end

		it 'should audit asset if a default field is made mandatory' do
			@account.features.reload.discovery_daily_audit.create
			ci = create_config_item({ ci_type_id: @account.ci_types.laptop, author_type: 'Itil::Probe', name: @asset_params['items'][0]['Device']['name'], level_field_attributes: { "serial_number_#{@account.ci_types.hardware.id}": @asset_params['items'][0]['Device']['serial_number'] } })
			desc_field = create_ci_type_field(name: "description", field_type: "default_description", column_name: "description", required: true, col_type: "text", ci_type_id: 0)
			post :asset_audit, params: @asset_params
			expect(response).to be_successful
			resp_json = JSON.parse(response.body)
			expect(resp_json['success']).to be_eql true
			expect(resp_json['message']).to be_eql 'Asset identification info has been enqueued successfully'
			audit_time = Time.zone.at(@asset_params['items'][0]['AuditInfo']['last_successful_audit_time'] / 1000).beginning_of_minute.to_i
			expect(audit_time).to be_eql ci.reload.levelfield_values["last_audit_date_#{@account.ci_types.hardware.id}"].to_i
		ensure
			ci.destroy
			desc_field.destroy
		end

		it 'should update last audit time for snmp assets using ip address' do
			@account.features.reload.discovery_daily_audit.create
			@account.features.reload.snmp_discovery_skip_match_ip.destroy
			@snmp_type_id = @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:snmp] }).id
			@printer_type_id = @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:printer] }).id
			@asset_params['items'][0]['Device'].merge!({type: 'Printer', ip_address: '192.198.17.8', oid: '1.3.6.1.4.1.367.1.1'})
			ci = create_config_item({ ci_type_id: @printer_type_id, name: @asset_params['items'][0]['Device']['name'], level_field_attributes: { "ip_address_#{@printer_type_id}": @asset_params['items'][0]['Device']['ip_address'], "oid_#{@snmp_type_id}": @asset_params['items'][0]['Device']['oid'] } })
			post :asset_audit, params: @asset_params
			expect(response).to be_successful
			resp_json = JSON.parse(response.body)
			resp_json['success'].should be_eql true
			resp_json['message'].should be_eql 'Asset identification info has been enqueued successfully'
			audit_time = Time.zone.at(@asset_params['items'][0]['AuditInfo']['last_successful_audit_time'] / 1000).beginning_of_minute.to_i
			audit_time.should be_eql ci.reload.levelfield_values["last_audit_date_#{@account.ci_types.hardware.id}"].to_i
		ensure
			ci.destroy
		end

		it 'should update last audit time for snmp assets using mac address' do
			@account.features.reload.discovery_daily_audit.create
			@snmp_type_id = @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:snmp] }).id
			@printer_type_id = @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:printer] }).id
			@asset_params['items'][0]['Device'].merge!({type: 'Printer', mac_address: ['18 E7 28 15 E8 62'], oid: '1.3.6.1.4.1.367.1.1'})
			ci = create_config_item({ ci_type_id: @printer_type_id, name: @asset_params['items'][0]['Device']['name'], level_field_attributes: { "mac_address_#{@printer_type_id}": @asset_params['items'][0]['Device']['mac_address'].first, "oid_#{@snmp_type_id}": @asset_params['items'][0]['Device']['oid'] } })
			data_set = { 'admin_status': '1', 'name': 'FastEthernet0', 'mac_address': '18 E7 28 15 E8 62', 'operator_status': '1', 'speed': '95.00 Mbps', 'type': '6' }
			create_cmdb_component({config_item_id: ci.id, component_type: 7, from_discovery: true, data_set: data_set })
			post :asset_audit, params: @asset_params
			expect(response).to be_successful
			resp_json = JSON.parse(response.body)
			resp_json['success'].should be_eql true
			resp_json['message'].should be_eql 'Asset identification info has been enqueued successfully'
			audit_time = Time.zone.at(@asset_params['items'][0]['AuditInfo']['last_successful_audit_time'] / 1000).beginning_of_minute.to_i
			audit_time.should be_eql ci.reload.levelfield_values["last_audit_date_#{@account.ci_types.hardware.id}"].to_i
		ensure
			ci.destroy
		end

		it 'should update last audit time for snmp assets using name when snmp_skip_match feature is enabled' do
			@account.features.reload.discovery_daily_audit.create
			@account.features.reload.snmp_discovery_skip_match_ip.create
			@snmp_type_id = @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:snmp] }).id
			@printer_type_id = @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:printer] }).id
			@asset_params['items'][0]['Device'].merge!({type: 'Printer', ip_address: '192.198.17.8', oid: '1.3.6.1.4.1.367.1.1'})
			ci = create_config_item({ ci_type_id: @printer_type_id, name: @asset_params['items'][0]['Device']['name'], level_field_attributes: { "ip_address_#{@printer_type_id}": @asset_params['items'][0]['Device']['ip_address'], "oid_#{@snmp_type_id}": @asset_params['items'][0]['Device']['oid'] } })
			post :asset_audit, params: @asset_params
			expect(response).to be_successful
			resp_json = JSON.parse(response.body)
			resp_json['success'].should be_eql true
			resp_json['message'].should be_eql 'Asset identification info has been enqueued successfully'
			audit_time = Time.zone.at(@asset_params['items'][0]['AuditInfo']['last_successful_audit_time'] / 1000).beginning_of_minute.to_i
			audit_time.should be_eql ci.reload.levelfield_values["last_audit_date_#{@account.ci_types.hardware.id}"].to_i
		ensure
			ci.destroy
			@account.features.reload.snmp_discovery_skip_match_ip.destroy
		end

		it 'should update last audit time for server type devices' do
			@account.features.reload.discovery_daily_audit.create
			@windows_server_type = @account.ci_types.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:windows_server] }).id
			ci = create_config_item({ ci_type_id: @windows_server_type, name: @asset_params['items'][0]['Device']['name'], level_field_attributes: { "serial_number_#{@account.ci_types.hardware.id}": @asset_params['items'][0]['Device']['serial_number'] } })
			@asset_params['items'][0]['Device']['type'] = 'Windows Server'
			post :asset_audit, params: @asset_params
			expect(response).to be_successful
			resp_json = JSON.parse(response.body)
			resp_json['success'].should be_eql true
			resp_json['message'].should be_eql 'Asset identification info has been enqueued successfully'
			audit_time = Time.zone.at(@asset_params['items'][0]['AuditInfo']['last_successful_audit_time'] / 1000).beginning_of_minute.to_i
			audit_time.should be_eql ci.reload.levelfield_values["last_audit_date_#{@account.ci_types.hardware.id}"].to_i
		ensure
			ci.destroy
		end

		it 'should set probe status as active' do
			@account.features.reload.discovery_daily_audit.create
			ci = create_config_item({ ci_type_id: @account.ci_types.laptop, name: @asset_params['items'][0]['Device']['name'], level_field_attributes: { "serial_number_#{@account.ci_types.hardware.id}": @asset_params['items'][0]['Device']['serial_number'] } })
			get_probe.update(status: Itil::Probe::STATUS[:crashed]) if get_probe.status == Itil::Probe::STATUS[:active]
			post :asset_audit, params: @asset_params
			expect(response).to be_successful
			resp_json = JSON.parse(response.body)
			resp_json['success'].should be_eql true
			audit_time = Time.zone.at(@asset_params['items'][0]['AuditInfo']['last_successful_audit_time'] / 1000).beginning_of_minute.to_i
			expect(audit_time).to be_eql(ci.reload.levelfield_values["last_audit_date_#{@account.ci_types.hardware.id}"].to_i)
			expect(get_probe.status).to be_eql(Itil::Probe::STATUS[:active])
		ensure
			ci.destroy
		end
	end

    describe '#refresh_token' do
      before :each do
        cipher_probe = get_probe(true)
        cipher_probe.version = Cmdb::Discovery::Constants::PROBE_DISC_DOMAIN_VERSION.to_s
        cipher_probe.save!
        @request.headers['AccessKey'] = cipher_probe.jwt_access_key
      end

      it 'should return payload with all the necessary keys' do
        get :refresh_token
        parsed_response = JSON.parse(response.body)
        expect(parsed_response.keys.count).to be_eql 5
        expect(parsed_response.keys).to be_eql %w(success account_full_domain portal_url registration_key access_key)
        trend = Itil::ProbeDataTrend.find_by(probe_id: get_probe.id)
        expect(trend.version).to be_eql(get_probe.version)
      end

      it 'should return success as false and update error in data trends when error occured' do
        allow_any_instance_of(Account).to receive(:registration_key).and_raise(StandardError)
				get :refresh_token
        parsed_response = JSON.parse(response.body)
        expect(parsed_response.keys.count).to be_eql 2
        expect(parsed_response.keys).to be_eql %w(success message)
        expect(parsed_response['success']).to be_falsey
        trend = Itil::ProbeDataTrend.find_by(probe_id: probe.id)
        error_msg = {action: :refresh_token, errors: 'StandardError' }
        expect(trend.last_error).to be_eql(error_msg.inspect)
      end

      it 'should decode successfully with newer registration and access keys' do
        get :refresh_token
        parsed_response = JSON.parse(response.body)
        expect(JWT.decode(parsed_response['registration_key'], Account.current.service_authentications.find_by(service_type: 'probe').secret)).not_to be_nil
        expect(JWT.decode(parsed_response['access_key'], get_probe.jwt_access_key_secret)).not_to be_nil
      end

			it 'should have decode new payload in registration key if feature is present' do
				get :refresh_token
        parsed_response = JSON.parse(response.body)
				registration_key_payload = JSON.parse(jwt_decode64(parsed_response['registration_key'].split('.')[1]))
				expect(registration_key_payload['account_id']).to be(@account.id)
				expect(registration_key_payload['account_full_domain']).to be_eql("https://#{@account.full_domain}")
				expect(registration_key_payload['portal_url'].include?('discovery')).to be_truthy
			end

      it 'should respond with pod specific dicovery_uri' do
        current_pod = CommonConstants::POD_NAME_REGION_MAP[PodConfig['CURRENT_POD']]
        get :refresh_token
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['portal_url']).to include(current_pod)
      end
    end
end
end
