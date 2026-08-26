# frozen_string_literal: true
require_relative '../../spec_helper'

describe Cmdb::ProbeWorker do
  include Cmdb::DiscoveryHelper
  include Cmdb::AdUserFieldMappingsHelper

  before_all do
    @probe = get_probe(true)
  end

  it 'should return without processing asset payload when itam advanced is enabled' do
    @account.enable_itam_advanced!
    expect_any_instance_of(Account).to receive(:itam_advanced?).and_return(true)
    expect_any_instance_of(Cmdb::Client::DiscoveryHandler).not_to receive(:process_data)
    Cmdb::ProbeWorker.new.perform({ sync: 'asset', probe_id: @probe.id })
  end

  it 'should return without processing audit payload when itam advanced is enabled' do
    @account.enable_itam_advanced!
    expect_any_instance_of(Account).to receive(:itam_advanced?).and_return(true)
    expect_any_instance_of(Cmdb::Client::DiscoveryHandler).not_to receive(:process_data)
    Cmdb::ProbeWorker.new.perform({ sync: 'asset-audit', probe_id: @probe.id })
  end

  it 'should process user payload when itam advanced is enabled' do
    @account.enable_itam_advanced!
    allow_any_instance_of(Cmdb::ProbeWorker).to receive(:payload_from_s3).and_return({ 'users' => [ {} ]})
    expect_any_instance_of(Account).not_to receive(:itam_advanced?)
    expect_any_instance_of(Cmdb::Client::CreateUser).to receive(:create_ad_user)
    Cmdb::ProbeWorker.new.perform({ sync: 'user', probe_id: @probe.id })
  end

  context 'user sync via probe' do
    before_all do
      @usr_data = {
        'users' => [
          {
            'canonicalName': 'uoa.abcd.ac.in/Migrated Users/s10oi9',
            'department': 'Engineering',
            'displayName': 'LastName, FirstName',
            'distinguishedName': 'CN=s02oi4,OU=Migrated Users,DC=uoa,DC=abdn,DC=ac,DC=uk',
            'domain': 'uoa.abdn.ac.uk',
            'Edinburgh': '',
            'employeeID': '123456',
            'employeeType': 'S',
            'givenName': 'FirstName',
            'IAMVIP': 'False',
            'mail': 'firstname@freshservice.com',
            'mobile': '',
            'objectGuid': '51154264-9097-458f-9019-b362297938f8',
            'personalTitle': 'Mr',
            'postalAddress': '',
            'sAMAccountName': 's02oi4',
            'sn': 'LastName',
            'telephoneNumber': '',
            'title': 'TS59 Law (Teaching)',
            'location': 'Vietnam'
          }
        ],
        'probe' => {}
      }

      ad_user_field_mapping = create_new_user_field_mapping
      ad_user_field_mapping.fields_map = {
        'first_name': 'givenName',
        'last_name': 'sn',
        'job_title': 'title',
        'email': 'mail',
        'phone': 'telephoneNumber',
        'mobile': 'mobile',
        'department': 'department',
        'address': 'postalAddress',
        'reporting_manager': 'manager',
        'location_id': 'location'
      }
      ad_user_field_mapping.name = "TestFieldMap#{rand(100)}"
      ad_user_field_mapping.save!
      @probe.ad_user_field_mapping_id = ad_user_field_mapping.id
      @probe.save!
    end

    it 'check for user sync creating user and department in DB' do
      expect(@account.departments.find_by(name: 'Engineering')).to be_nil
      allow_any_instance_of(Cmdb::ProbeWorker).to receive(:payload_from_s3).and_return(@usr_data)
      Cmdb::ProbeWorker.new.perform({ sync: 'user', probe_id: @probe.id })
      created_dept = @account.departments.find_by(name:'Engineering')
      created_location = @account.cmdb_locations.find_by(name: 'Vietnam')
      created_user = @account.users.find_by(email: 'firstname@freshservice.com')
      expect(created_dept).not_to be_nil
      expect(created_user).not_to be_nil
      created_dept.delete
      created_location.delete
      created_user.delete
    end

    it 'check for user sync updating user and department in DB' do
      expect(@account.departments.find_by(name: 'Engineering')).to be_nil
      requester = add_new_user(@account)
      @usr_data['users'][0][:mail] = requester.email.to_s
      @usr_data['users'][0][:location] = ''
      allow_any_instance_of(Cmdb::ProbeWorker).to receive(:payload_from_s3).and_return(@usr_data.dup)
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(User).to(receive(:update_freshid_user).and_return(true))
      Sidekiq::Testing.inline! do
        Cmdb::ProbeWorker.new.perform({ sync: 'user', probe_id: @probe.id })
      end
      updated_user = @account.users.find_by(email: requester.email.to_s)
      created_dept = @account.departments.find_by(name:'Engineering')
      expect(created_dept).not_to be_nil
      expect(updated_user).not_to be_nil
      updated_user.delete
    end

    it 'does not create department for disabled user in DB' do
      @account.reload.add_feature(:ad_user_disable_sync)
      @usr_data['users'][0][:disabled] = true
      allow_any_instance_of(Cmdb::ProbeWorker).to receive(:payload_from_s3).and_return(@usr_data)
      Cmdb::ProbeWorker.new.perform({ sync: 'user', probe_id: @probe.id })
      created_dept = @account.departments.find_by(name:'Engineering')
      created_location = @account.cmdb_locations.find_by(name: 'Vietnam')
      created_user = @account.users.find_by(email: 'firstname@freshservice.com')
      expect(created_dept).to be_nil
      expect(created_location).to be_nil
      expect(created_user).to be_nil
      @usr_data['users'][0].delete(:disabled)
      @account.reload.remove_feature(:ad_user_disable_sync)
    end

    it 'does not create department for deleted user in DB' do
      @account.reload.add_feature(:ad_user_delete_sync)
      @usr_data['users'][0][:deleted] = true
      allow_any_instance_of(Cmdb::ProbeWorker).to receive(:payload_from_s3).and_return(@usr_data)
      Cmdb::ProbeWorker.new.perform({ sync: 'user', probe_id: @probe.id })
      created_dept = @account.departments.find_by(name:'Engineering')
      created_location = @account.cmdb_locations.find_by(name: 'Vietnam')
      created_user = @account.users.find_by(email: 'firstname@freshservice.com')
      expect(created_dept).to be_nil
      expect(created_location).to be_nil
      expect(created_user).to be_nil
      @usr_data['users'][0].delete(:deleted)
      @account.reload.remove_feature(:ad_user_delete_sync)
    end

    it 'does not associate department for an already deactivated user in the system' do
      # Bypass AR/formserv validations (import: true still runs format_of_custom_fields).
      unless @account.departments.exists?(name: 'Engineering')
        now = Time.current
        ws_id = Workspace.primary_workspace&.display_id
        Itil::Department.insert_all([{
          account_id: @account.id,
          name: 'Engineering',
          description: 'Probe worker spec',
          workspace_id: ws_id,
          created_at: now,
          updated_at: now
        }])
      end
      department = @account.departments.find_by!(name: 'Engineering')
      deactivated_user = add_new_user(@account, deleted: true)
      @usr_data['users'][0][:mail] = deactivated_user.email.to_s
      allow_any_instance_of(Cmdb::ProbeWorker).to receive(:payload_from_s3).and_return(@usr_data.dup)
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(User).to(receive(:update_freshid_user).and_return(true))

      Sidekiq::Testing.inline! do
        Cmdb::ProbeWorker.new.perform({ sync: 'user', probe_id: @probe.id })
      end

      deactivated_user.reload
      expect(deactivated_user.deleted?).to be true
      expect(deactivated_user.department_users.where(department_id: department.id)).to be_empty
    end
  end

end
