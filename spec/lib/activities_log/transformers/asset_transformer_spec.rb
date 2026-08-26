# frozen_string_literal: true

require 'spec_helper'

describe ActivitiesLog::Transformers::AssetTransformer do
  require 'lib/activities_log/transformers/asset_activities_helper.rb'
  include ActivitiesLog::Transformers::AssetActivitiesHelper
  include WorkspacesHelper
  include Cmdb::CmdbTestHelper
  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  context 'relationships' do
    it 'should transform relationship create primary for asset' do
      response = construct_relationship_activity_response(relationship_primary_create_content, 'create')
      transformed?(response, "added the downstream relationship <b>Submitted By</b> with <a target='_blank' href='/users/2'>Andrea</a>(Requester)")
    end

    it 'should transform relationship create secondary for asset' do
      response = construct_relationship_activity_response(relationship_secondary_create_content, 'create')
      transformed?(response, "added the upstream relationship <b>Connected to</b> with <a target='_blank' href='/users/7'>Andrae</a>(Requester)")
    end

    it 'should transform old relationship create for asset' do
      response = construct_relationship_activity_response(old_relationship_create_content, 'create')
      transformed?(response, 'added a new relationship <b>Submitted By</b> to Asset')
    end

    it 'should transform relationship destroy primary for asset' do
      response = construct_relationship_activity_response(relationship_primary_destroy_content, 'destroy')
      transformed?(response, "removed the downstream relationship <b>Supported By</b> with <a target='_blank' href='/agents/5'>Jack</a>(Agent)")
    end

    it 'should transform relationship destroy secondary for asset' do
      response = construct_relationship_activity_response(relationship_secondary_destroy_content, 'destroy')
      transformed?(response, "removed the upstream relationship <b>Connected to</b> with <a target='_blank' href='/users/7'>Andrae</a>(Requester)")
    end

    it 'should transform old relationship destroy for asset' do
      response = construct_relationship_activity_response(old_relationship_destroy_content, 'destroy')
      transformed?(response, 'deleted a relationship <b>Supported By</b> from Asset')
    end

    it 'should transform relationship create secondary for asset software' do
      response = construct_relationship_activity_response(relationship_create_content_application_secondary, 'create')
      transformed?(response, "added the upstream relationship <b>Used By</b> with <a target='_blank'  href='/a/applications/4'>Freshservice</a>(Software)")
    end

    it 'should transform relationship destroy for asset with linked software' do
      response = construct_relationship_activity_response(relationship_application_destroy_content, 'destroy')
      transformed?(response, "removed the downstream relationship <b>Used By</b> with <a target='_blank'  href='/a/applications/5'>Freshservice</a>(Software)")
    end
  end

  context 'cmdb_application_installations' do
    it 'should transform installation create content without version' do
      response = construct_application_installation_activity_response(application_installation_create_content_without_version, 'create')
      transformed?(response, "added software - <a target='_blank'  href='/a/applications/12'>Freshservice</a>")
    end

    it 'should transform installation create content' do
      response = construct_application_installation_activity_response(application_installation_create_content, 'create')
      transformed?(response, "added software - <a target='_blank'  href='/a/applications/12'>Freshservice</a> (<b>2.0.0</b>)")
    end

    it 'should transform installation for software update' do
      response = construct_application_installation_activity_response(application_installation_update_content, 'update')
      transformed?(response, "updated software - <a target='_blank'  href='/a/applications/11'>Freshservice</a> (<b>3.0.0</b>)")
    end

    it 'should transform installation for software update without version' do
      response = construct_application_installation_activity_response(application_installation_update_content_without_version, 'update')
      transformed?(response, "updated software - <a target='_blank'  href='/a/applications/11'>Freshservice</a>")
    end

    it 'should transform installation destroy content without version' do
      response = construct_application_installation_activity_response(application_installation_destroy_content_without_version, 'destroy')
      transformed?(response, "removed software - <a target='_blank'  href='/a/applications/11'>Freshservice</a>")
    end

    it 'should transform installation destroy content' do
      response = construct_application_installation_activity_response(application_installation_destroy_content, 'destroy')
      transformed?(response, "removed software - <a target='_blank'  href='/a/applications/11'>Freshservice</a> (<b>3.0.0</b>)")
    end

  end

  context 'software assets' do

    it 'should transform software assets when associated with a machine' do
      response = construct_config_item_activity_response(software_asset_associated_content, 'update')
      transformed?(response, "associated the Asset <a target='_blank' href='/cmdb/items/82'>Logitech Mouse</a>")
    end

    it 'should transform software assets when dissociated from a machine' do
      response = construct_config_item_activity_response(software_asset_dissociated_content, 'update')
      transformed?(response, "dissociated the Asset <a target='_blank' href='/cmdb/items/82'>Logitech Mouse</a>")
    end

    it 'should transform software assets when association deleted from a machine' do
      response = construct_config_item_activity_response(software_asset_association_deleted_content, 'update')
      transformed?(response, "deleted the associated Asset <a target='_blank' href='/cmdb/items/82'>Logitech Mouse</a>")
    end
  end

  context 'default fields activity' do
    it 'should transform location activity without id without links' do
      response = construct_config_item_activity_response(location_activity_content, 'update')
      transformed?(response, 'set Location as <b>India</b>')
    end

    it 'should transform department activity with link' do
      response = construct_config_item_activity_response(department_activity_content, 'update')
      transformed?(response, "set Department as <a target='_blank' href='/itil/departments/1'>Customer Support</a>")
    end

    it 'should transform msp department activity with link' do
      allow_any_instance_of(described_class).to receive(:msp_enabled?).and_return(:true)
      response = construct_config_item_activity_response(department_activity_content, 'update')
      transformed?(response, "set Company as <a target='_blank' href='/itil/departments/1'>Customer Support</a>")
    end

    it 'should transform department activity as none' do
      response = construct_config_item_activity_response(asset_default_fields_activity('department_name', nil), 'update')
      transformed?(response, "set Department as <b>none</b>")
    end

    it 'should transform impact activity' do
      response = construct_config_item_activity_response(asset_default_fields_activity('impact', 3), 'update')
      transformed?(response, "set Impact as <b>High</b>")
    end

    it 'should transform usage type activity' do
      response = construct_config_item_activity_response(asset_default_fields_activity('usage_type', 1), 'update')
      transformed?(response, "set Usage Type as <b>Permanent</b>")
    end

    it 'should transform asset tag activity' do
      response = construct_config_item_activity_response(asset_default_fields_activity('asset_tag', 'Tag 2'), 'update')
      transformed?(response, "set Asset Tag as <b>Tag 2</b>")
    end

    it 'should transform asset tag none activity' do
      response = construct_config_item_activity_response(asset_default_fields_activity('asset_tag', nil), 'update')
      transformed?(response, "set Asset Tag as <b>none</b>")
    end

    it 'should transform asset type activity' do
      response = construct_config_item_activity_response(asset_default_fields_activity('ci_type_id', Cmdb::CiType.hardware.id), 'update')
      transformed?(response, "set Asset Type as <b>Hardware</b>")
    end

    it 'should transform asset type activity when asset type is deleted' do
      response = construct_config_item_activity_response(asset_default_fields_activity('ci_type_id', 987654234), 'update')
      transformed?(response, "set Asset Type as <b>987654234</b>")
    end

    it 'should transform assigned on activity' do
      response = construct_config_item_activity_response(asset_default_fields_activity('assigned_on', '2023-11-24T00:00:00+05:30'), 'update')
      transformed?(response, "set Assigned On as <b>Fri, 24 Nov, 2023 12:00 AM</b>")
    end

    it 'should transform assigned on none activity' do
      response = construct_config_item_activity_response(asset_default_fields_activity('assigned_on', nil), 'update')
      transformed?(response, "set Assigned On as <b>none</b>")
    end

    it 'should transform end of life activity' do
      response = construct_config_item_activity_response(asset_default_fields_activity('end_of_life', '2023-11-24'), 'update')
      transformed?(response, "set End Of Life as <b>24 Nov, 2023</b>")
    end

    it 'should transform end of life none activity' do
      response = construct_config_item_activity_response(asset_default_fields_activity('end_of_life', nil), 'update')
      transformed?(response, "set End Of Life as <b>none</b>")
    end

    it 'should transform name change activity' do
      response = construct_config_item_activity_response(asset_default_fields_activity('name', 'Test'), 'update')
      transformed?(response, "modified Name as <a target='_blank' href='/cmdb/items/475'>Test</a>")
    end

    Asset::FieldsWrapper.new.hyperlink_activity_keys.each do |assignment_field|

      it "should transform #{assignment_field} field updated to nil(none) activity" do
        response = construct_config_item_activity_response(asset_assignment_fields_update_activity(assignment_field, 'none', nil), 'update')
        entity_id = assignment_field.gsub('_name', '_id')
        label = Asset::FieldsWrapper.new.hyperlink_name_label_mapping[entity_id]
        transformed?(response, "set #{label} as <b>none</b>")
      end

    end

    it 'should transform assignment field change activity with link when the location name is `none`' do
      response = construct_config_item_activity_response(asset_assignment_fields_update_activity('location_name', 'none', 2), 'update')
      transformed?(response, " set Location as <a target = '_blank' href = '/cmdb/locations/2/edit'>none</a>")
    end
  end

  context 'asset association activities' do
    it 'should transform change association activity' do
      response = construct_config_item_activity_response(tpcr_association_asset_activity('changes', 1, "VPN Upgrade", "added"), 'update')
      transformed?(response, "associated the change <a target='_blank' href='/itil/changes/1'>VPN Upgrade(#CHN-1)</a>")
    end

    it 'should transform change disassociation activity' do
      response = construct_config_item_activity_response(tpcr_association_asset_activity('changes', 1, "VPN Upgrade", "removed"), 'update')
      transformed?(response, "dissociated the change <a target='_blank' href='/itil/changes/1'>VPN Upgrade(#CHN-1)</a>")
    end
  end

  context 'transform type fields activity' do
    it 'should transform type fields' do
      product_id = Itil::Product.create(name: 'test', ci_type_id: Cmdb::CiType.hardware.id).id
      vendor_id = Itil::Vendor.create(name: 'test').id
      domain_id = Itil::Domain.create(name: 'test').id
      aws_acc = Integrations::CloudService.create(name: 'test')
      aws_acc_id = aws_acc.id
      values = {
        product_id: product_id,
        vendor_id: vendor_id,
        cost: '1099',
        domain: domain_id,
        asset_state: 4,
        last_audit_date: '2023-11-24T00:00:00+05:30',
        cloud_last_audit_date: '2023-11-24T00:00:00+05:30',
        serial_number: 'test',
        os: 'Linux',
        memory: '3.4',
        cpu_speed: '3.2',
        computer_ip_address: "192.168.145.144",
        system_oid: '1.3.6.1.2.1.1.0',
        sla: '2',
        warranty: '24',
        aws_region: 3,
        aws_account: aws_acc_id,
        health: 1
      }
      response = construct_config_item_activity_response(asset_type_fields_activity(values), 'update')
      ignorable_fields = {product_name: %w[none test], health_name: ['none', 'Needs Attention']}.stringify_keys
      response.dig('data', 0, 'content', 'changes', 'type_fields').merge!(ignorable_fields)
      transformed?(response, "set Product as <a target = '_blank' href = '/itil/products/#{values[:product_id]}'>test</a>, Vendor as <a target = '_blank' href = '/itil/vendors/#{values[:vendor_id]}'>test</a>, Cost as <b>1099</b>, Domain as <b>test</b>, Asset State as <b>In Stock</b>, Last Audit Date as <b>Fri, 24 Nov, 2023 12:00 AM</b>, Last Audit Date as <b>Fri, 24 Nov, 2023 12:00 AM</b>, Serial Number as <b>test</b>, OS  as <b>Linux</b>, Memory(GB) as <b>3.4</b>, CPU Speed(GHz) as <b>3.2</b>, IP Address as <b>192.168.145.144</b>, System OID as <b>1.3.6.1.2.1.1.0</b>, SLA(Availability in %) as <b>2</b>, Warranty as <b>24</b> month(s), Aws Region as <b>US West (Oregon)</b>, Account as <b>test</b> and Health as <b>Needs Attention</b>")
    end

    it 'should transform empty type fields' do
      values = {
        product_id: 1986,
        vendor_id: 16447,
        cost: nil,
        domain: '43',
        asset_state: '234',
        last_audit_date: '',
        cloud_last_audit_date: '',
        serial_number: '',
        os: '',
        memory: '',
        cpu_speed: '',
        computer_ip_address: '',
        system_oid: '',
        sla: '',
        warranty: '',
        aws_region: '',
        aws_account: 1,
        health: ''
      }
      response = construct_config_item_activity_response(asset_type_fields_activity(values), 'update')
      transformed?(response, " set Product as <b>1986</b>, Vendor as <b>16447</b>, Cost as <b>none</b>, Domain as <b>43</b>, Asset State as <b>234</b>, Last Audit Date as <b>none</b>, Last Audit Date as <b>none</b>, Serial Number as <b></b>, OS  as <b>none</b>, Memory(GB) as <b>none</b>, CPU Speed(Ghz) as <b>none</b>, IP Address as <b>none</b>, System OID as <b>none</b>, SLA(Availability in %) as <b>none</b>, Warranty as <b>none</b>, Region as <b>none</b>, Account as <b>none</b> and Health as <b>Operational</b>")
    end

    it 'should transform type field with field name having foreign chars' do
      ci_type_field = create_ci_type_field(label: '漢字')
      allow(Cmdb::CiTypeField).to receive(:find_by).and_return(ci_type_field)
      response = construct_config_item_activity_response(asset_custom_type_fields_activity({"漢字_": ["*", ['test', 'test1']]}), 'update')
      transformed?(response, "set 漢字 as <b>test1</b>")
    end

    it 'should transform type field with custom type field' do
      ci_type_field = create_ci_type_field(label: 'Asset Field')
      allow(Cmdb::CiTypeField).to receive(:find_by).and_return(ci_type_field)
      response = construct_config_item_activity_response(asset_custom_type_fields_activity({"Asset Field": ["*", %w[test test1]]}), 'update')
      transformed?(response, "set Asset Field as <b>test1</b>")
    end

    it 'should transform type field with default name' do
      ci_type_field = create_ci_type_field(label: 'Product')
      allow(Cmdb::CiTypeField).to receive(:find_by).and_return(ci_type_field)
      response = construct_config_item_activity_response(asset_custom_type_fields_activity({"Product": ["*", %w[test test1]]}), 'update')
      transformed?(response, "set Product as <b>test1</b>")
    end

    it 'should transform custom date type field when field record is deleted' do
      allow(Cmdb::CiTypeField).to receive(:find_by).and_return(nil)
      response = construct_config_item_activity_response(asset_custom_type_fields_activity({"test_": ["*", ['*', '2023-11-24T00:00:00+05:30']]}), 'update')
      transformed?(response, " set  as <b>2023-11-24T00:00:00+05:30</b>")
    end

    it 'should transform custom date type field' do
      ci_type_field = create_ci_type_field(label: 'test', col_type: 'date')
      allow(Cmdb::CiTypeField).to receive(:find_by).and_return(ci_type_field)
      response = construct_config_item_activity_response(asset_custom_type_fields_activity({"test_": ["*", ['*', '2023-11-24T00:00:00+05:30']]}), 'update')
      transformed?(response, "set Test as <b>Fri, 24 Nov, 2023 12:00 AM</b>")
    end
  end

  context 'different actors activity' do
    it 'should have actor as discovery agent' do
      response = construct_config_item_activity_response_with_actor(asset_default_fields_activity('assigned_on', '2023-11-24T00:00:00+05:30'), 'update', { id: 0, name: 'Discovery Agent', type: 100})
      transformed_content = described_class.new(response).transform[0]
      expect(transformed_content[:actor][:id]).to be_eql(0)
      expect(transformed_content[:actor][:name]).to be_eql('Discovery Agent')
      expect(transformed_content[:system_executed]).to be_eql(true)
    end

    it 'should have actor as Jamf' do
      response = construct_config_item_activity_response_with_actor(asset_default_fields_activity('assigned_on', '2023-11-24T00:00:00+05:30'), 'update', { id: 0, name: 'Jamf Connector', type: 100})
      transformed_content = described_class.new(response).transform[0]
      expect(transformed_content[:actor][:id]).to be_eql(0)
      expect(transformed_content[:actor][:name]).to be_eql('Jamf Connector')
      expect(transformed_content[:system_executed]).to be_eql(true)
    end

    it 'should have actor as System' do
      response = construct_config_item_activity_response_with_actor(asset_default_fields_activity('assigned_on', '2023-11-24T00:00:00+05:30'), 'update', { id: 0, name: 'System', type: 0})
      transformed_content = described_class.new(response).transform[0]
      expect(transformed_content[:actor][:id]).to be_eql(0)
      expect(transformed_content[:actor][:name]).to be_eql('System')
      expect(transformed_content[:system_executed]).to be_eql(true)
    end

    it 'should have actor as user-agent actor' do
      response = construct_config_item_activity_response_with_actor(asset_default_fields_activity('assigned_on', '2023-11-24T00:00:00+05:30'), 'update', { id: 24, name: 'Rajesh', type: 0})
      transformed_content = described_class.new(response).transform[0]
      expect(transformed_content[:actor][:id]).to be_eql(24)
      expect(transformed_content[:actor][:name]).to be_eql('Rajesh')
    end
  end

  context 'workflow activities' do
    it 'should transform default fields in workflow activities' do
      response = construct_config_item_activity_response_with_actor(asset_fields_workflow_activity, 'update', { id: 0, name: 'Asset Workflow', type: 19})
      system_transformed?(response)
    end

    it 'should transform type field with field name having foreign chars' do
      ci_type_field = create_ci_type_field(label: '漢字', col_type: 'date')
      allow(Cmdb::CiTypeField).to receive(:find_by).and_return(ci_type_field)
      response = construct_config_item_activity_response_with_actor(asset_fields_workflow_type_fields_activity, 'update', { id: 0, name: 'Asset Workflow', type: 19})
      system_transformed?(response)
    end

    it 'should transform type field with field is deleted' do
      ci_type_field = create_ci_type_field(label: 'test')
      allow(Cmdb::CiTypeField).to receive(:find_by).and_return(nil)
      response = construct_config_item_activity_response_with_actor(asset_fields_workflow_type_fields_activity, 'update', { id: 0, name: 'Asset Workflow', type: 19})
      system_transformed?(response)
    end

    it 'should transform msp enabled department activity' do
      allow_any_instance_of(described_class).to receive(:msp_enabled?).and_return(:true)
      response = construct_config_item_activity_response_with_actor(asset_fields_workflow_activity(true), 'update', { id: 0, name: 'Asset Workflow', type: 19})
      system_transformed?(response)
    end

    it 'should transform disable discovery activity' do
      response = construct_config_item_activity_response_with_actor(asset_wf_special_actions_activity, 'update', { id: 0, name: 'Asset Workflow', type: 19})
      system_transformed?(response)
    end

    it 'should transform Expression details for asset' do
      response = construct_asset_expression_response
      transformed?(response, "executed <a target='_blank' href='/admin/asset_automators/851'>Expression</a> workflow from <b>asset is created</b> event")
    end

    [true, false].each do |status|
      it "should transform orchestration activities with status #{status} for asset" do
        response = construct_asset_orchestration_response(status)
        transformed?(response, "executed <a target='_blank' href='/admin/asset_automators/40089'>Orchestration apps</a> workflow from <b>Managed by is changed from any to any </b> event")
      end

      it "should transform webrequest details with status #{status} for asset" do
        response = construct_asset_webrequest_response(status)
        transformed?(response, "executed <a target='_blank' href='/admin/asset_automators/851'>Test</a> workflow from <b>asset is created</b> event")
      end

      it "should transform timer activities with status #{status} for asset" do
        response = construct_asset_timer_response(status)
        transformed?(response, "executed <a target='_blank' href='/admin/asset_automators/40086'>Multistage - New</a> workflow from <b>Asset is updated </b> event")
      end
    end

    it 'should transform email activities to account users' do
      response = asset_wf_email_changes('send_email_to')
      transformed?(response, "executed <a target='_blank' href='/admin/asset_automators/49'>activities</a> workflow from <b>asset is updated </b> event", ["Sent mail to <a target='_blank' href='/users/26'>User1</a>", '', '<b>Workflow Ends</b>'])
    end

    it 'should transform email activities to account users group by action' do
      response = asset_wf_email_changes('send_email_to')
      transformed?(response, "executed <a target='_blank' href='/admin/asset_automators/49'>activities</a> workflow from <b>asset is updated </b> event", ["Sent mail to <a target='_blank' href='/users/26'>User1</a>", '', '<b>Workflow Ends</b>'])
    ensure
    end

    it 'should transform email activities for external emails' do
      response = asset_wf_email_changes('send_email_to')
      response['data'][0]['content']['system_changes'][0]['changes']['send_email_to'] = [{external_emails: ['agentone@yopmail.com', 'agenttwo@yopmail.com']}]
      transformed?(response, "executed <a target='_blank' href='/admin/asset_automators/49'>activities</a> workflow from <b>asset is updated </b> event", ["Sent mail to <b>agentone@yopmail.com</b> and <b>agenttwo@yopmail.com</b>", '<b>Workflow Ends</b>'])
    end

    it 'should transform email activities for external emails group by action' do
      response = asset_wf_email_changes('send_email_to')
      response['data'][0]['content']['system_changes'][0]['changes']['send_email_to'] = [{external_emails: ['agentone@yopmail.com', 'agenttwo@yopmail.com']}, {external_emails: ['agentone@yopmail.com', 'agenttwo@yopmail.com']}, agent_groups: [{id: '1', name: 'test', workspace_id: '1' }]]
      transformed?(response, "executed <a target='_blank' href='/admin/asset_automators/49'>activities</a> workflow from <b>asset is updated </b> event", ["Sent mail to <b>agentone@yopmail.com</b> and <b>agenttwo@yopmail.com</b>", "", "Sent mail to <b>agentone@yopmail.com</b> and <b>agenttwo@yopmail.com</b>", '', "Sent mail to Agent Group(s) <a target='_blank' href='/ws/1/admin/agent_groups/1'>test</a>", "<b>Workflow Ends</b>"])
    ensure
    end

    it 'should transform email activities for used by' do
      response = asset_wf_email_changes('send_email_to_requester')
      transformed?(response, "executed <a target='_blank' href='/admin/asset_automators/49'>activities</a> workflow from <b>asset is updated </b> event", ["Sent Email to Used by <a target='_blank' href='/users/26'>User1</a>", '<b>Workflow Ends</b>'])
    end

    it 'should transform email activities for managed by' do
      response = asset_wf_email_changes('send_email_to_agent')
      transformed?(response, "executed <a target='_blank' href='/admin/asset_automators/49'>activities</a> workflow from <b>asset is updated </b> event", ["Sent Email to Managed by <a target='_blank' href='/users/26'>User1</a>", '<b>Workflow Ends</b>'])
    end

    it 'should transform email activities managed by group' do
      response = asset_wf_email_changes('send_email_to_group')
      transformed?(response, "executed <a target='_blank' href='/admin/asset_automators/49'>activities</a> workflow from <b>asset is updated </b> event", ["Sent Email to Managed by Group <a target='_blank' href='/groups/26'>User1</a>", '<b>Workflow Ends</b>'])
    end
  end

  context 'Webhook activities' do
    it 'should return system changes with successful webhook trigger' do
      response = construct_config_item_activity_response_with_actor(asset_wf_webhook_activities(true), 'update', { id: 0, name: 'Asset Workflow', type: 19})
      system_transformed?(response)
    end

    it 'should return system changes with webhook completion' do
      response = construct_config_item_activity_response_with_actor(asset_wf_webhook_activities(false), 'update', { id: 0, name: 'Asset Workflow', type: 19})
      system_transformed?(response)
    end

    it 'should return system changes with webhook completion' do
      response = construct_config_item_activity_response_with_actor(asset_wf_webhook_activities(false, 'success'), 'update', { id: 0, name: 'Asset Workflow', type: 19})
      system_transformed?(response)
    end
  end

  context 'create asset activity' do
    it 'should transform asset create activity without other activities' do
      response = construct_config_item_activity_response(asset_create_activity_content, 'create')
      transformed?(response, "created the asset <a target='_blank' href='/cmdb/items/10'>Logitech Mouse</a> with Asset Tag as <b>test</b>")
    end

    it 'should transform asset create activity with other activities if present' do
      response = construct_config_item_activity_response(asset_create_activity_with_additional_data_content, 'create')
      transformed?(response, "created the asset <a target='_blank' href='/cmdb/items/10'>Logitech Mouse</a> with Asset Tag as <b>#Asset 12</b>")
    end

    it 'should return start_token when first page is empty but activities is present further' do
      response = config_item_activity_response_with_start_token(asset_empty_activity_content, 'update')
      transformer_obj = activity_transformer.new(response)
      actual_start_token = transformer_obj.transform.last[:start_token]
      expected_start_token = transformer_obj.extract_start_token(response['links'][0]['href'])
      expect(expected_start_token).to eq(actual_start_token)
    end
  end

  context 'end_of_life field activity ' do

    it 'should transform asset create activity with end_of_life field' do
      response = construct_config_item_activity_response(asset_create_activity_content_with_eol, 'create')
      transformed?(response, "created the asset <a target='_blank' href='/cmdb/items/10'>Logitech Mouse</a> with End Of Life as <b>15 Jun, 2022</b>")
    end

    it 'should transform asset update activity with end_of_life field' do
      response = construct_config_item_activity_response(asset_update_activity_content_with_eol, 'update')
      transformed?(response, " set End Of Life as <b>22 Jun, 2023</b>")
    end

  end

  context "ESM" do

    it 'should transform asset create activity with workspace field' do
      primary_workspace = Workspace.primary_workspace
      response = construct_config_item_activity_response(asset_create_activity_content_with_workspace(workspace_id: primary_workspace.display_id), 'create')
      transformed?(response, "created the asset <a target='_blank' href='/cmdb/items/10'>Logitech Mouse</a> with Workspace as <b>#{primary_workspace.name}</b>")
    end

    it 'should transform asset create activity with nil workspace' do
      response = construct_config_item_activity_response(asset_create_activity_content_with_workspace(workspace_id: 0), 'create')
      transformed?(response, "created the asset <a target='_blank' href='/cmdb/items/10'>Logitech Mouse</a> with Workspace as <b></b>")
    end

    it 'should transform asset update activity with workspace field' do
      primary_workspace = Workspace.primary_workspace
      response = construct_config_item_activity_response(asset_update_activity_content_with_workspace(workspace_id: primary_workspace.display_id), 'update')
      transformed?(response, " Workspace as <b>#{primary_workspace.name}</b>")
    end
  end

  context 'activity for ticket properties update' do
    it 'should have workspace change before impact change' do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      dummy_workspace = Account.current.workspaces.new(name: 'dummy_name')
      allow(Workspace.const_get(:ActiveRecord_Associations_CollectionProxy)).to receive(:find_by).and_return(dummy_workspace)
      operation = "create"
      activity = {"actor" => {"id" => 6, "name" => "multiesm", "type" => 0}, "timestamp" => 1676542773265, "object" => {"type" => "config_item", "id" => 1}, "account_id" => "80000000", "content" => {"actor_name" => "multiesm", "changes" => {"name" => ["*", "Test Inventory"], "author_type" => ["*", "User"], "description" => ["*", "test test"], "display_id" => [nil, 1], "asset_tag" => ["*", "ASSET-1"], "impact" => [nil, 1], "workspace_id" => [nil, 2], "roots_ref_id" => [nil, 105000000000000]}, "system_changes" => []}, "action" => "config_item_create"}
      content = activity.with_indifferent_access
      test_instance = ActivitiesLog::Transformers::AssetTransformer.new
      result = test_instance.config_item(operation, content)
      expect(result[:content]).to be_present
      ws_idx = result[:content].index('Workspace')
      status_idx = result[:content].index('Impact')
      expect(ws_idx < status_idx).to be_present
      operation = :update
      activity["content"]["changes"]["asset_tag"] = []
      result = test_instance.config_item(operation, content)
      expect(result[:content]).to be_present
      ws_idx = result[:content].index('Workspace')
      status_idx = result[:content].index('Impact')
      expect(ws_idx < status_idx).to be_present
      operation = 'random'
      result = test_instance.config_item(operation, content)
      ws_idx = result[:content].index('Workspace')
      status_idx = result[:content].index('Impact')
      expect(ws_idx < status_idx).to be_present
    end
  end

  context 'should create health activity' do
    it 'should transform health activity with System user' do
      response = construct_config_item_activity_response(health_update_activity(@account.ci_types.services.id), 'update')
      transformed?(response, 'set Health as <b>Operational</b>')
    end
  end

  context 'should transform discovery disabled activity' do
    it 'should transform asset discovery disabled activity' do
      response = construct_config_item_activity_response(asset_discovery_disabled_activity, 'update')
      transformed?(response, 'disabled updates via Discovery Probe and Agent for this asset')
    end

    it 'should transform asset discovery enabled activity' do
      response = construct_config_item_activity_response(asset_discovery_enabled_activity, 'update')
      transformed?(response, 'enabled updates via Discovery Probe and Agent for this asset')
    end
  end

end
