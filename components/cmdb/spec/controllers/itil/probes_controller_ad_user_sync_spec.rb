# frozen_string_literal: true
require_relative '../../spec_helper'

describe Itil::ProbesController, type: :controller do
  include Cmdb::Probe::Util
  include Itil::ServiceAuth
  include Cmdb::AdUserHelper
  include Cmdb::CmdbTestHelper
  include ContactFieldsHelper
  include Cmdb::DiscoveryHelper

  let(:probe) { get_probe(true) }
  setup :activate_authlogic

  before do
    @account.reload
  end

  describe 'feature access gating for ad user sync' do
    before_all do
      @account.reload
      @account.service_authentications.find_or_create_by(service_type: 'probe') do |sa|
        sa.secret = SecureRandom.uuid
      end
    end

    before do
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      request.user_agent = Cmdb::DiscoveryHelper::PROBE_USER_AGENT
      request.headers[Cmdb::DiscoveryHelper::REQUEST_HEADERS[:http_auth]] = ActionController::HttpAuthentication::Basic.encode_credentials(probe.single_access_token, 'X')
    end

    context 'when ERM flag is disabled' do
      before do
        allow_any_instance_of(Account).to receive(:ad_user_sync_for_advanced_itam?).and_return(false)
      end

      it 'allows remove_probe when cmdb is enabled' do
        allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(true)
        request.headers['RegistrationKey'] = current_account.registration_key(:probe)
        request.headers['AccessKey'] = probe.jwt_access_key

        post :remove_probe, format: 'json'

        expect(response).to be_successful
        expect(JSON.parse(response.body)['success']).to be_truthy
      end

      it 'denies remove_probe when cmdb is disabled even if HAM is enabled' do
        allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(false)

        post :remove_probe, format: 'json'

        expect(response).to be_successful
        expect(JSON.parse(response.body)['requires_feature']).to be_falsey
      end
    end

    context 'when ERM flag is enabled' do
      before do
        allow_any_instance_of(Account).to receive(:ad_user_sync_for_advanced_itam?).and_return(true)
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
      end

      it 'allows remove_probe when HAM is enabled' do
        allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)
        request.headers['RegistrationKey'] = current_account.registration_key(:probe)
        request.headers['AccessKey'] = probe.jwt_access_key

        post :remove_probe, format: 'json'

        expect(response).to be_successful
        expect(JSON.parse(response.body)['success']).to be_truthy
      end

      it 'denies remove_probe when HAM is disabled even if cmdb is enabled' do
        allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(false)

        post :remove_probe, format: 'json'

        expect(response).to be_successful
        expect(JSON.parse(response.body)['requires_feature']).to be_falsey
      end

      context 'integration tests scenarios', :sidekiq_testing_inline do
        # Expensive setup (contact field + mapping) runs once for all tests in this context
        before_all do
          @account.reload
          @sync_custom_text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'Sync custom text field' }))
          @mapped_source_key = 'mapped_custom_text'
          fields_map = get_probe(true).ad_user_field_mapping.fields_map.dup.merge(
            'first_name' => 'test_givenName',
            'email'      => 'test_email',
            @sync_custom_text_field.name => @mapped_source_key
          )
          @sync_updated_mapping = Cmdb::AdUserFieldMapping.create!(
            name: "UpdatedFieldMap#{rand(1000)}",
            fields_map: fields_map,
            account_id: @account.id
          )
          get_probe(true).update!(ad_user_field_mapping_id: @sync_updated_mapping.id)
        end

        it 'should use updated field mapping on user sync', testId: '61824553' do
          allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)

          mapped_value = "custom_value_#{SecureRandom.hex(4)}"
          mail_id      = Faker::Internet.email
          user_name    = Faker::Name.name

          # Build the payload the worker would normally retrieve from S3
          worker_payload = {
            'users' => [{
              'canonicalName'     => "fdtest.labs/Users/#{user_name}",
              'department'        => '',
              'distinguishedName' => "CN=#{user_name},CN=Users,DC=fdtest,DC=labs",
              'domain'            => 'FDTEST',
              'mobile'            => '',
              'objectGuid'        => "f372bc23-7f56-4944-b884-e#{Time.zone.now.strftime('%s%L')}c",
              'postalAddress'     => '',
              'sAMAccountName'    => user_name,
              'sn'                => '',
              'telephoneNumber'   => '',
              'title'             => '',
              'test_givenName'    => user_name,
              'test_email'        => mail_id,
              @mapped_source_key  => mapped_value
            }],
            'probe' => {}
          }

          # Stub S3 round-trip: avoid the write in the controller and the read in the worker
          allow(CloudAdapter::Storage).to receive(:store).and_return(nil)
          allow_any_instance_of(Cmdb::ProbeWorker).to receive(:payload_from_s3).and_return(worker_payload)

          request.headers['AccessKey'] = probe.jwt_access_key
          post :add_user, params: { 'probe' => {} }

          expect(response).to be_successful
          expect(JSON.parse(response.body)['success']).to be_eql(true)
          usr = User.find_by(email: mail_id)
          expect(usr).not_to be_nil
          expect(usr.custom_field[@sync_custom_text_field.name]).to eq(mapped_value)
        end
      end
    end
  end
end
