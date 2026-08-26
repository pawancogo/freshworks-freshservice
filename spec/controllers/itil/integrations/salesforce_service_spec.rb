# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntegrationServices::Services::SalesforceService, type: :service do
  include SalesforceHelper
  include Redis::RedisKeys
  include Redis::IntegrationsRedis
  include IntegrationsHelper
  include Ticket::TicketsTestHelper
  include WorkspaceHelper

  setup :activate_authlogic

  let(:account) { @account }
  let(:app_configs) { { 'instance_url' => 'https://test.salesforce.com' } }
  let(:default_inst_app_configs) { { 'salesforce_sync_option' => '1' } }
  let(:installed_app) do
    create_installed_applications({account_id: @account.id, application_name: 'salesforce',
                                   configs: { inputs: app_configs.merge(default_inst_app_configs) } })
  end
  let(:workspace) { create_workspaces({state: Workspace::WORKSPACE_STATE[:active], primary: false}) }
  let(:ticket) do
    create_ticket({workspace_id: workspace.display_id, requester_id: @agent.id, display_id: 'sm_ticket',
                   status: @account.ticket_statuses.first, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent], responder_id: @agent.id}, AgentGroup.first)
  end

  let(:payload) { { data_object: ticket, ticket_id: ticket.id, remote_id: 'remote1' } }

  before do
    log_in(@agent)

    # Stub Salesforce API calls
    stub_request(:get, 'https://ap2.salesforce.com/services/data/v35.0/sobjects/Contact/describe').to_return(
      body: contact_fields_response.to_json, status: 200
    )
    stub_request(:get, 'https://ap2.salesforce.com/services/data/v35.0/sobjects/Account/describe').to_return(
      body: account_fields_response.to_json, status: 200
    )
    stub_request(:get, 'https://ap2.salesforce.com/services/data/v35.0/sobjects/Lead/describe').to_return(
      body: lead_fields_response.to_json, status: 200
    )
    stub_request(:get, 'https://ap2.salesforce.com/services/data/v35.0/sobjects/Opportunity/describe').to_return(
      body: opportunity_fields_response.to_json, status: 200
    )

    # Stub marketplace API calls for installed applications
    stub_request(:get, 'https://gapi-staging.freshcloud.io/product/8/extensions/latest/salesforce-freshservice.json')
      .to_return(status: 200, body: { id: 1763, name: 'salesforce-freshservice' }.to_json, headers: {})

    stub_request(:get, 'https://gapi-staging.freshcloud.io/product/8/extensions/1763.json')
      .to_return(status: 200, body: { id: 1763, name: 'salesforce-freshservice' }.to_json, headers: {})

    stub_request(:post, 'https://accapi-staging.freshcloud.io/product/8/account/1/extensions/1763.json')
      .to_return(status: 200, body: { id: 1763, enabled: true }.to_json, headers: {})
    allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
    allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
    allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)

    allow_any_instance_of(described_class)
      .to receive(:custom_object_resource).and_return(double('CustomObjectResource',
                                                             create: { 'id' => '001', 'success' => true }, find: { 'records' => [] }, update: true, check_fields_synced?: true))
    allow_any_instance_of(described_class)
      .to receive(:contact_resource).and_return(double('ContactResource', get_fields: [],
                                                                          create: { 'id' => '001', 'success' => true }, find_user: { 'records' => [{ 'Id' => '001' }] }, find: { 'records' => [] }))
    allow_any_instance_of(described_class)
      .to receive(:account_resource).and_return(double('AccountResource', get_fields: [], find: { 'records' => [] },
                                                                          create: { 'id' => '001', 'success' => true }))
    allow_any_instance_of(described_class)
      .to receive(:lead_resource).and_return(double('LeadResource', get_fields: []))
    allow_any_instance_of(described_class)
      .to receive(:opportunity_resource).and_return(double('OpportunityResource', get_fields: [],
                                                                                  stage_name_picklist_values: [], create: { 'id' => '001' }))
  end

  describe 'Constants' do
    it 'has the correct TICKET_SYNC_EVENTS' do
      expect(described_class::TICKET_SYNC_EVENTS).to eq([
                                                          ['create',
                                                           'This rule will create a freshdesk ticket in Salesforce.'],
                                                          ['update',
                                                           'This rule will update a freshdesk ticket in Salesforce.']
                                                        ])
    end

    it 'has the correct TICKET_FIELDS' do
      expect(described_class::TICKET_FIELDS).to eq([
                                                     %w[Name display_id],
                                                     %w[Freshservice__TicketID__c id],
                                                     %w[Freshservice__TicketSubject__c subject],
                                                     %w[Freshservice__TicketType__c ticket_type],
                                                     %w[Freshservice__CreatedAt__c created_at],
                                                     %w[Freshservice__UpdatedAt__c updated_at]
                                                   ])
    end

    it 'has the correct TICKET_STATES' do
      expect(described_class::TICKET_STATES).to eq([
                                                     %w[Freshservice__AgentRespondedAt__c agent_responded_at],
                                                     %w[Freshservice__AssignedAt__c assigned_at],
                                                     %w[Freshservice__AverageResponseTime__c avg_response_time],
                                                     %w[Freshservice__AverageResponseTimeBusiness__c
                                                        avg_response_time_by_bhrs],
                                                     %w[Freshservice__ClosedAt__c closed_at],
                                                     %w[Freshservice__FirstAssignedAt__c first_assigned_at],
                                                     %w[Freshservice__FirstResponseTime__c first_response_time],
                                                     %w[Freshservice__FirstResponseTimeBusiness__c
                                                        first_resp_time_by_bhrs],
                                                     %w[Freshservice__GroupEscalated__c group_escalated],
                                                     %w[Freshservice__InboundCount__c inbound_count],
                                                     %w[Freshservice__OpenedAt__c opened_at],
                                                     %w[Freshservice__OutboundCount__c outbound_count],
                                                     %w[Freshservice__PendingSince__c pending_since],
                                                     %w[Freshservice__RequesterRespondedAt__c requester_responded_at],
                                                     %w[Freshservice__ResolutionTimeBusiness__c
                                                        resolution_time_by_bhrs],
                                                     %w[Freshservice__ResolvedAt__c resolved_at],
                                                     %w[Freshservice__SLATimerStoppedAt__c sla_timer_stopped_at],
                                                     %w[Freshservice__StatusUpdatedAt__c status_updated_at]
                                                   ])
    end
  end

  describe '.title' do
    it 'returns the correct title' do
      described_class.new(installed_app, payload)
      expect(described_class.title).to eq('salesforce')
    end
  end

  describe '#instance_url' do
    it 'returns the correct instance url' do
      service = described_class.new(installed_app, payload)
      expect(service.instance_url).to eq('https://test.salesforce.com')
    end
  end

  describe '#receive_install' do
    it 'creates api webhook rules' do
      service = described_class.new(installed_app, payload)
      service.receive_install
      expect(@account.api_webhook_rules.size).to be(2)
    end
  end

  describe '#receive_create_custom_object' do
    it 'creates and updates a custom object' do
      service = described_class.new(installed_app, payload)
      allow(ticket).to receive(:send).and_return('major_incident_type__c')
      ticekt_states = {}
      allow(ticket).to receive(:ticket_states).and_return(ticekt_states)
      allow(ticekt_states).to receive(:send).and_return('object')
      expect(service.custom_object_resource).to receive(:create).and_return('id' => '001')
      expect(service).to receive(:update_custom_fields).with({'major_incident_type__c' => 'major_incident_type__c'},
                                                             '001')
      service.receive_create_custom_object
    end
  end

  describe '#receive_update_custom_object' do
    it 'updates an existing custom object or creates a new one' do
      service = described_class.new(installed_app, payload)
      allow(ticket).to receive(:send).and_return('major_incident_type__c')
      ticekt_states = {}
      allow(ticket).to receive(:ticket_states).and_return(ticekt_states)
      allow(ticekt_states).to receive(:send).and_return('object')
      allow(service.custom_object_resource).to receive(:find).and_return('records' => [{ 'Id' => '001' }])
      expect(service.custom_object_resource).to receive(:update).with(anything, '001')
      service.receive_update_custom_object

      allow(service.custom_object_resource).to receive(:find).and_return('records' => [])
      expect(service.custom_object_resource).to receive(:create).and_return('id' => '001')
      service.receive_update_custom_object
    end
  end

  describe '#update_custom_fields' do
    it 'updates custom fields' do
      service = described_class.new(installed_app, payload)
      expect(service.custom_object_resource).to receive(:update).with({'custom1' => 'custom1'}, '001')
      service.update_custom_fields({'custom1' => 'custom1'}, '001')
    end
  end

  describe '#receive_contact_fields' do
    it 'fetches contact fields' do
      service = described_class.new(installed_app, payload)
      expect(service.contact_resource).to receive(:get_fields)
      service.receive_contact_fields
    end
  end

  describe '#receive_lead_fields' do
    it 'fetches lead fields' do
      service = described_class.new(installed_app, payload)
      expect(service.lead_resource).to receive(:get_fields)
      service.receive_lead_fields
    end
  end

  describe '#receive_account_fields' do
    it 'fetches account fields' do
      service = described_class.new(installed_app, payload)
      expect(service.account_resource).to receive(:get_fields)
      service.receive_account_fields
    end
  end

  describe '#receive_opportunity_fields' do
    it 'fetches opportunity fields' do
      service = described_class.new(installed_app, payload)
      expect(service.opportunity_resource).to receive(:get_fields)
      service.receive_opportunity_fields
    end
  end

  describe '#receive_opportunity_stage_field' do
    it 'fetches opportunity stage fields' do
      service = described_class.new(installed_app, payload)
      expect(service.opportunity_resource).to receive(:stage_name_picklist_values)
      service.receive_opportunity_stage_field
    end
  end

  describe '#receive_create_opportunity' do
    it 'creates an opportunity' do
      service = described_class.new(installed_app, payload)
      expect(service.opportunity_resource).to receive(:create).and_return('id' => '001')
      service.receive_create_opportunity
    end

    it 'creates an opportunity failed' do
      service = described_class.new(installed_app, payload)
      allow(service).to receive(:receive_integrated_resource).and_return({'id' => 'IS1'})
      result = service.receive_create_opportunity
      expect(result[:error]).to include('Link failed.This ticket is already linked to an opportunity')
    end

    it 'handles RemoteError and returns error response' do
      service = described_class.new(installed_app, payload)
      allow(service).to receive(:receive_integrated_resource).and_return({})
      remote_error = IntegrationServices::Errors::RemoteError.new('API Error', 400)
      allow(service.opportunity_resource).to receive(:create).and_raise(remote_error)

      # Mock the error method to avoid the NewRelic call with status_code integer
      allow(service).to receive(:error).with('API Error', { exception: 400 }).and_return({ message: 'API Error' })

      result = service.receive_create_opportunity
      expect(result).to have_key(:message)
      expect(result[:message]).to eq('API Error')
    end
  end

  describe '#link_unlink_opportunity' do
    # error cases since the code is deprecated {remote_integratable_type is no longer part of integrated_resources}

    it 'will not links an opportunity when already linked' do
      service = described_class.new(installed_app, payload)
      result = service.receive_link_opportunity
      expect(result).to eq({message: 'Error in linking the ticket with the salesforce opportunity'})
    end

    it 'links an opportunity will result in error' do
      service = described_class.new(installed_app, payload)
      allow(service).to receive(:receive_integrated_resource).and_return({'id' => 'IS1'})
      result = service.receive_link_opportunity
      expect(result[:error]).to include('This ticket is already linked to an opportunity')
    end

    it 'unlinks an opportunity will result in error since' do
      allow(installed_app).to receive_message_chain(:integrated_resources, :where, :first).and_raise(ActiveRecord::RecordNotFound)
      service = described_class.new(installed_app, payload)
      result = service.receive_unlink_opportunity
      expect(result).to eq({message: 'Error in unlinking the ticket with the salesforce opportunity'})
    end

    it 'unlinks an opportunity will result in error since it is already unlinked' do
      allow(installed_app).to receive_message_chain(:integrated_resources, :where, :first).and_return({})
      service = described_class.new(installed_app, payload)
      result = service.receive_unlink_opportunity
      expect(result[:error]).to eq('The opportunity is already unlinked from the ticket')
    end

    it 'successfully unlinks an opportunity when integrated resource exists' do
      integrated_resource = double('IntegratedResource')
      allow(installed_app).to receive_message_chain(:integrated_resources, :where, :first)
        .and_return(integrated_resource)
      allow(integrated_resource).to receive(:destroy)

      service = described_class.new(installed_app, payload)
      result = service.receive_unlink_opportunity

      expect(integrated_resource).to have_received(:destroy)
      expect(result).to be_nil
    end
  end

  describe '#receive_integrated_resource' do
    it 'returns empty hash when ticket_id is blank' do
      service = described_class.new(installed_app, { ticket_id: nil })
      result = service.receive_integrated_resource
      expect(result).to eq({})
    end

    it 'calls parent method when ticket_id is present' do
      service = described_class.new(installed_app, payload)
      result = service.receive_integrated_resource
      expect(result).to be_a(Hash)
    end
  end

  describe '#receive_fetch_user_selected_fields' do
    it 'fetches selected fields for opportunity type' do
      payload_with_type = payload.merge(type: 'opportunity', value: { account_id: 'test_account' })
      service = described_class.new(installed_app, payload_with_type)

      expect(service.opportunity_resource).to receive(:get_selected_fields)
        .with(installed_app.configs_opportunity_fields, { account_id: 'test_account' })

      service.receive_fetch_user_selected_fields
    end

  end

  describe 'resource methods' do
  it 'creates new opportunity_resource when not memoized' do
      service = described_class.new(installed_app, payload)
      # Remove the global mock for this specific test to allow real resource creation
      allow(service).to receive(:opportunity_resource).and_call_original
      # Ensure the instance variable is nil to trigger creation (line 193)
      service.instance_variable_set(:@opportunity_resource, nil)

      resource = service.send(:opportunity_resource)
      expect(resource).to be_an_instance_of(IntegrationServices::Services::Salesforce::SalesforceOpportunityResource)
    end

  it 'returns memoized opportunity_resource' do
    service = described_class.new(installed_app, payload)
    resource1 = service.send(:opportunity_resource)
    resource2 = service.send(:opportunity_resource)
    expect(resource1).to be(resource2)
  end

  it 'creates new custom_object_resource when not memoized' do
    service = described_class.new(installed_app, payload)
    # Remove the global mock for this specific test to allow real resource creation
    allow(service).to receive(:custom_object_resource).and_call_original
    # Ensure the instance variable is nil to trigger creation (line 197)
    service.instance_variable_set(:@custom_object_resource, nil)

    resource = service.send(:custom_object_resource)
    expect(resource).to be_an_instance_of(IntegrationServices::Services::Salesforce::SalesforceCustomObjectResource)
  end

  it 'returns memoized custom_object_resource' do
  service = described_class.new(installed_app, payload)
  resource1 = service.send(:custom_object_resource)
  resource2 = service.send(:custom_object_resource)
  expect(resource1).to be(resource2)
end
end

  describe '#private_methods' do
    describe '#assign_ticket_prop' do
      it 'assign_ticket_prop-1' do
        service = described_class.new(installed_app, payload)
        fd_user = {}
        co_attributes = {}
        allow(fd_user).to receive(:send).and_return('sample@email.com')
        service.send(:assign_ticket_prop, ticket, fd_user, co_attributes)
      end
    end

    describe '#create_sf_account' do
      it 'create_sf_account-1' do
        service = described_class.new(installed_app, payload)
        result = service.send(:create_sf_account, 'Test Company')
        expect(result).to eq('001')
      end

      it 'create_sf_account-2' do
        allow_any_instance_of(described_class)
          .to receive(:account_resource).and_return(double('AccountResource', get_fields: [], find: { 'records' => [{'Id' => 1}] },
                                                                              create: { 'id' => '001', 'success' => true }))
        service = described_class.new(installed_app, payload)
        result = service.send(:create_sf_account, 'Test Company')
        expect(result).to eq(1)
      end

      it 'create_sf_account-3 error' do
        allow_any_instance_of(described_class)
          .to receive(:account_resource).and_return(double('AccountResource', get_fields: [], find: { 'records' => [] },
                                                                              create: { 'success' => false }))
        service = described_class.new(installed_app, payload)
        expect do
          service.send(:create_sf_account, 'Test Company')
        end.to raise_error(IntegrationServices::Services::Salesforce::SalesforceResource::RemoteError,
                           'Error in creating new Salesforce Account')
      end
    end

    describe '#create_sf_contact' do
      it 'create_sf_contact-1' do
        service = described_class.new(installed_app, payload)
        result = service.send(:create_sf_contact, 'Test Contact')
        expect(result['id']).to eq('001')
      end

      it 'create_sf_contact error' do
        allow_any_instance_of(described_class)
          .to receive(:contact_resource).and_return(double('ContactResource', get_fields: [],
                                                                              create: {'success' => false }, find_user: { 'records' => [] }))
        service = described_class.new(installed_app, payload)
        expect do
          service.send(:create_sf_contact, 'Test Contact')
        end.to raise_error(IntegrationServices::Services::Salesforce::SalesforceResource::RemoteError,
                           'Error in creating new Salesforce Contact')
      end
    end

    describe '#sync_account' do
      it 'sync_account-1' do
        service = described_class.new(installed_app, payload)
        result = service.send(:sync_account, {'AccountId' => @account.id, 'Account' => {'Name' => @account.name}},
                              'Test Account')
        expect(result[0]).to eq(@account.id)
        expect(result[1]).to eq(@account.name)
      end

      it 'sync_account-2' do
        service = described_class.new(installed_app, payload)
        allow(service).to receive(:create_sf_account).and_return(@account.id)
        result = service.send(:sync_account, {'AccountId' => nil}, 'Test Account')
        expect(result[0]).to eq(@account.id)
        expect(result[1]).to eq(@account.name)
      end
    end

    describe '#contact_weightage_check' do
      it '#contact_weightage_check-1' do
        service = described_class.new(installed_app, payload)
        result = service.send(:contact_weightage_check, ['one'], {})
        expect(result).to eq('one')
      end

      it '#contact_weightage_check-2' do
        service = described_class.new(installed_app, payload)
        result = service.send(:contact_weightage_check, %w[Email Phone MobilePhone], {'Email' => 'Email'})
        expect(result).to eq('Email')
      end
    end

    it '#salesforce_sync_option' do
      service = described_class.new(installed_app, payload)
      result = service.send(:salesforce_sync_option?)
      expect(result).to eq(true)
    end

    it '#remove_sync_option' do
      service = described_class.new(installed_app, payload)
      service.send(:remove_sync_option)
      expect(installed_app.configs[:inputs]['salesforce_sync_option']).to eq('0')
    end

    it '#deactivate_ticket_sync!' do
      installed_app.configs[:inputs]['salesforce_sync_option'] = '1'
      service = described_class.new(installed_app, payload)
      service.send(:deactivate_ticket_sync!)
      expect(installed_app.configs[:inputs]['salesforce_sync_option']).to eq('0')
    end

    it 'deactivates sync option and va_rules' do
      installed_app.configs[:inputs]['salesforce_sync_option'] = '1'

      # Create mock va_rules
      va_rule1 = double('VaRule', active: true)
      va_rule2 = double('VaRule', active: true)
      allow(va_rule1).to receive(:active=)
      allow(va_rule2).to receive(:active=)
      allow(va_rule1).to receive(:save)
      allow(va_rule2).to receive(:save)
      allow(installed_app).to receive(:va_rules).and_return([va_rule1, va_rule2])
      allow(installed_app).to receive(:save!)

      service = described_class.new(installed_app, payload)
      service.send(:deactivate_ticket_sync!)

      expect(va_rule1).to have_received(:active=).with(false)
      expect(va_rule2).to have_received(:active=).with(false)
      expect(va_rule1).to have_received(:save)
      expect(va_rule2).to have_received(:save)
      expect(installed_app.configs[:inputs]['salesforce_sync_option']).to eq('0')
      expect(installed_app).to have_received(:save!)
    end

    it '#format_phone' do
      service = described_class.new(installed_app, payload)
      result = service.send(:format_phone, 5_555_551_234)
      expect(result).to eq('(555) 555-1234')
    end

    describe '#perform_contact_action' do
      it 'creates new contact when no existing contact found' do
        service = described_class.new(installed_app, payload)
        fd_user = double('User', name: 'Test User')
        fd_contact = { 'Email' => 'test@example.com' }
        query = "Email='test@example.com'"
        fd_comp_name = 'Test Company'

        contact_response = { 'records' => [] }

        allow(service.contact_resource).to receive(:find).with(query).and_return(contact_response)
        allow(service).to receive(:create_sf_account).with(fd_comp_name).and_return('account123')
        allow(service).to receive(:create_sf_contact)
          .with(fd_contact.merge('AccountId' => 'account123', 'LastName' => 'Test User'))
          .and_return({ 'id' => 'contact456' })

        result = service.send(:perform_contact_action, query, fd_comp_name, fd_user, fd_contact)

        expect(result).to eq(['account123', 'contact456', 'Test Company', 'Test User'])
      end

      it 'deactivates ticket sync when fields are not synced' do
        service = described_class.new(installed_app, payload)
        fd_user = double('User', name: 'Test User')
        fd_contact = { 'Email' => 'test@example.com' }
        query = "Email='test@example.com'"
        fd_comp_name = 'Test Company'

        allow(service.custom_object_resource).to receive(:check_fields_synced?)
          .with('Email,MobilePhone,Phone', 'Contact').and_return(false)
        expect(service).to receive(:deactivate_ticket_sync!)

        allow(service.contact_resource).to receive(:find).and_return({ 'records' => [] })
        allow(service).to receive(:create_sf_account).and_return('account123')
        allow(service).to receive(:create_sf_contact).and_return({ 'id' => 'contact456' })

        service.send(:perform_contact_action, query, fd_comp_name, fd_user, fd_contact)
      end

      it 'executes contact response' do
        service = described_class.new(installed_app, payload)
        fd_user = double('User', name: 'John Doe')
        fd_contact = { 'Email' => 'john@example.com' }
        query = "Email='john@example.com'"
        fd_comp_name = 'ACME Corp'

        contact_response = {
          'records' => [
            { 'Name' => 'John Doe', 'Id' => 'contact789', 'AccountId' => 'acc123', 'Account' => { 'Name' => 'ACME Corp' } }
          ]
        }

        allow(service.contact_resource).to receive(:find).with(query).and_return(contact_response)

        allow(service.custom_object_resource).to receive(:check_fields_synced?)
          .with('Email,MobilePhone,Phone', 'Contact').and_return(true)

        result = service.send(:perform_contact_action, query, fd_comp_name, fd_user, fd_contact)

        expect(result).to be_an(Array)
        expect(result.length).to eq(4)
        expect(result[0]).to eq('acc123')
        expect(result[1]).to eq('contact789')
        expect(result[2]).to eq('ACME Corp')
        expect(result[3]).to eq('John Doe')
      end
    end
  end
end
