# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspaceStrategies::Helpers::SurveyHelper do
  let(:helper) { described_class }
  let(:ticket_fields_placeholders) { 'ticket_fields_placeholder' }

  describe '#allowed_keys' do
    it 'returns the correct array of allowed keys' do
      expect(helper.send(:allowed_keys)).to eq(%i[placeholder_data seed_workspace_id default_survey_name survey_info_message default_trigger_name portal favicon_url])
    end
  end

  describe '#itsm related methods' do
    let(:itsm_placeholders) { { tickets: 'ticket_placeholder', service_item: 'service_item_placeholder', helpdesk: 'helpdesk_placeholder', client_fields: 'client_fields_placeholder', requester: 'requester' } }
    it 'returns the correct seed workspace ID' do
      expect(helper.send(:itsm_seed_workspace_id)).to eq(::Workspace.primary_workspace_display_id)
    end

    it 'returns the correct default survey name' do
      expect(helper.send(:itsm_default_survey_name)).to eq("Default Employee Satisfaction Survey #{::Workspace.current.name}")
    end

    it 'returns the correct survey info message' do
      expect(helper.send(:itsm_survey_info_message)).to eq('Thank you for your time. This survey should take under a minute to complete.')
    end

    it 'returns the correct default trigger name' do
      expect(helper.send(:itsm_default_trigger_name)).to eq("Default Employee Satisfaction Trigger #{::Workspace.current.name}")
    end

    it 'returns the correct placeholder data' do
      result = helper.send(:itsm_placeholder_data, itsm_placeholders, ticket_fields_placeholders)
      expect(result).to include(tickets: itsm_placeholders[:tickets], ticket_fields: ticket_fields_placeholders, service_item: itsm_placeholders[:service_item], helpdesk: itsm_placeholders[:helpdesk], requester: itsm_placeholders[:requester])
    end

    it 'returns the current portal if the current portal is set' do
      allow_any_instance_of(Portal).to receive(:validate_cert_request_needed?).and_return(false)
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      portal = Portal.create(name: Faker::Name.name, account_id: Account.current.id, portal_url: "#{Faker::Internet.domain_name}.com")
      allow(Portal).to receive(:current).and_return(portal)
      result = helper.send(:itsm_portal)
      expect(result).to eq(portal)
    end

    it 'returns the Account main portal if the current portal is not set' do
      allow(Portal).to receive(:current).and_return(nil)
      result = helper.send(:itsm_portal)
      expect(result).to eq(Account.current.main_portal)
    end

    it 'returns the fav icon url of the main portal' do
      main_portal = Account.current.main_portal
      allow(main_portal).to receive(:favicon_url_from_cache).and_return('http://something.com/images/logo.svg')
      expect(helper.send(:itsm_favicon_url)).to eq('http://something.com/images/logo.svg')
    end

  end

  describe '#msp related methods', account_mode: :msp do
    let(:msp_placeholders) { { tickets: 'ticket_placeholder', service_item: 'service_item_placeholder', helpdesk: 'helpdesk_placeholder', client_fields: 'client_fields_placeholder', contact: 'contact' } }
    it 'returns the correct placeholder data for MSP' do
      result = helper.send(:msp_placeholder_data, msp_placeholders, ticket_fields_placeholders)
      expect(result).to include(tickets: msp_placeholders[:tickets], ticket_fields: ticket_fields_placeholders, client_fields: msp_placeholders[:client_fields], service_item: msp_placeholders[:service_item], helpdesk: msp_placeholders[:helpdesk], contact: msp_placeholders[:contact])
    end

    it 'returns the correct seed workspace ID for MSP' do
      expect(helper.send(:msp_seed_workspace_id)).to eq(::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end

    it 'returns the correct default survey name' do
      expect(helper.send(:msp_default_survey_name)).to eq('Satisfaction Survey')
    end

    it 'returns the correct survey info message' do
      expect(helper.send(:msp_survey_info_message)).to eq('A quick survey sent to clients after ticket closure to measure satisfaction and gather feedback')
    end

    it 'returns the correct default trigger name' do
      expect(helper.send(:msp_default_trigger_name)).to eq('Ticket is Resolved')
    end

    it 'returns the portal associated with workspace' do
      new_portal = Portal.new
      allow(Workspace.current).to receive(:portal).and_return(new_portal)
      expect(helper.send(:msp_portal)).to eq(new_portal)
    end

    it 'returns the account main portal if no portal associated with current workspace' do
      main_portal = Account.current.main_portal
      allow(Workspace.current).to receive(:portal).and_return(nil)
      expect(helper.send(:msp_portal)).to eq(main_portal)
    end

    it 'returns the workspace portal favicon if portal mapped to workspace' do
      new_portal = Portal.new
      allow(Workspace.current).to receive(:portal).and_return(new_portal)
      allow(new_portal).to receive(:favicon_url_from_cache).and_return('http://workspaceportal.com/images/favicon.svg')
      expect(helper.send(:msp_favicon_url)).to eq('http://workspaceportal.com/images/favicon.svg')
    end

    it 'returns the account main portal favicon if no portal mapped to workspace' do
      main_portal = Account.current.main_portal_from_cache
      allow_any_instance_of(Workspace).to receive(:portal).and_return(nil)
      allow(main_portal).to receive(:favicon_url_from_cache).and_return('http://mainportal.com/images/favicon.svg')
      expect(helper.send(:msp_favicon_url)).to eq('http://mainportal.com/images/favicon.svg')
    end

  end
end
