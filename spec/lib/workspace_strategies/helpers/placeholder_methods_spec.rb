# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspaceStrategies::Helpers::PlaceholderMethods, type: :unit do
  let(:helper) { described_class }
  let(:portal) { instance_double('Portal', host: 'testportal.com', name: 'Test portal') }
  let(:workspace) { instance_double('Workspace', portal: portal) }
  let(:ticket) { instance_double('Helpdesk::Ticket', workspace: workspace) }

  describe '.itsm_ws_service_desk_name' do
    it 'should return empty hash' do
      expect(helper.send(:itsm_ws_service_desk_name, ticket)).to eql({})
    end
  end

  describe '.msp_ws_service_desk_name', account_mode: :msp do
    it 'should return client_service_desk_name hash' do
      expect(helper.send(:msp_ws_service_desk_name, ticket)).to eql({
        "client_service_desk_name" => portal.name
      })
    end

    it 'returns Account.current.portal_name when workspace is nil' do
      ticket = instance_double('Helpdesk::Ticket', workspace: nil)
      expect(helper.send(:msp_ws_service_desk_name, ticket)).to eql({
        "client_service_desk_name" => Account.current.portal_name
      })
    end

    it 'returns Account.current.portal_name when workspace has no portal' do
      workspace_without_portal = instance_double('Workspace', portal: nil)
      ticket = instance_double('Helpdesk::Ticket', workspace: workspace_without_portal)
      expect(helper.send(:msp_ws_service_desk_name, ticket)).to eql({
        "client_service_desk_name" => Account.current.portal_name
      })
    end

    it 'returns Account.current.portal_name when workspace portal name is nil' do
      portal = instance_double('Portal', host: 'testportal.com', name: nil)
      workspace = instance_double('Workspace', portal: portal)
      ticket = instance_double('Helpdesk::Ticket', workspace: workspace)
      expect(helper.send(:msp_ws_service_desk_name, ticket)).to eql({
         "client_service_desk_name" => Account.current.portal_name
      })
    end
  end

  describe '.itsm_host' do
    let(:current_account) { instance_double('Account', multiple_portals_itsm_enabled?: true) }
    let(:source_account) { instance_double('Account', host: 'account.example.com', full_domain: 'account.example.com') }
    let(:source) { instance_double('Helpdesk::Ticket', account: source_account) }

    before do
      allow(Account).to receive(:current).and_return(current_account)
    end

    it 'returns the recipient host when provided and multi-portal ITSM is enabled' do
      expect(helper.send(:itsm_host, source, 'recipient.example.com')).to eq('recipient.example.com')
    end

    it 'falls back to the source account host when recipient host is blank' do
      expect(helper.send(:itsm_host, source, nil)).to eq('account.example.com')
    end

    it 'falls back to the source account host when multi-portal ITSM is disabled even if recipient host is given' do
      allow(current_account).to receive(:multiple_portals_itsm_enabled?).and_return(false)

      expect(helper.send(:itsm_host, source, 'recipient.example.com')).to eq('account.example.com')
    end

    it 'falls back to the source account host when Account.current is nil' do
      allow(Account).to receive(:current).and_return(nil)

      expect(helper.send(:itsm_host, source, 'recipient.example.com')).to eq('account.example.com')
    end
  end

  describe '.itsm_resolve_template_metadata' do
    let(:account) { instance_double('Account', multiple_portals_itsm_enabled?: true, portals: [double('Portal'), double('Portal')]) }
    let(:resolved_portal) { instance_double('Portal', id: 99, host: 'resolved.example.com', url_protocol: 'https') }
    let(:workspace_double) { instance_double('Workspace', display_id: 1) }

    before do
      allow(Account).to receive(:current).and_return(account)
    end

    it 'returns an empty hash when multi-portal ITSM is disabled' do
      allow(account).to receive(:multiple_portals_itsm_enabled?).and_return(false)

      expect(helper.send(:itsm_resolve_template_metadata, nil, resolution_type: :workspace)).to eq({})
    end

    it 'returns an empty hash when Account.current is nil' do
      allow(Account).to receive(:current).and_return(nil)

      expect(helper.send(:itsm_resolve_template_metadata, nil, resolution_type: :workspace)).to eq({})
    end

    it 'returns an empty hash when the account has only one portal' do
      allow(account).to receive(:portals).and_return([double('Portal')])

      expect(helper.send(:itsm_resolve_template_metadata, nil, resolution_type: :workspace)).to eq({})
    end

    it 'returns an empty hash when resolution_type is blank' do
      expect(helper.send(:itsm_resolve_template_metadata, nil)).to eq({})
    end

    it 'returns register metadata with nil host and protocol when the resolver returns nil' do
      allow(::Email::PortalResolver).to receive(:resolve).and_return(nil)

      result = helper.send(:itsm_resolve_template_metadata, nil,
                           workspace: workspace_double,
                           resolution_type: :workspace)

      expect(result).to eq(
        registers: {
          recipient_host: nil,
          resolved_portal: nil,
          host_protocol: nil
        }
      )
    end

    it 'logs resolution details even when workspace cannot be derived from the entity' do
      allow(::Email::PortalResolver).to receive(:resolve)
        .with(hash_including(workspace: nil, resolution_type: :workspace))
        .and_return(resolved_portal)

      result = helper.send(:itsm_resolve_template_metadata, nil, resolution_type: :workspace)

      expect(result).to eq(
        registers: {
          recipient_host: 'resolved.example.com',
          resolved_portal: resolved_portal,
          host_protocol: 'https'
        }
      )
    end

    it 'resolves portal through Email::PortalResolver and returns register metadata' do
      recipient = instance_double('User', id: 1)
      requester = instance_double('User', id: 2)
      source_portal = instance_double('Portal', id: 3)

      expect(::Email::PortalResolver).to receive(:resolve).with(
        recipient: recipient,
        resolution_type: :recipient,
        workspace: workspace_double,
        requester: requester,
        source_portal: source_portal
      ).and_return(resolved_portal)

      result = helper.send(:itsm_resolve_template_metadata, recipient,
                           workspace: workspace_double,
                           resolution_type: :recipient,
                           requester: requester,
                           source_portal: source_portal)

      expect(result).to eq(
        registers: {
          recipient_host: 'resolved.example.com',
          resolved_portal: resolved_portal,
          host_protocol: 'https'
        }
      )
    end

    it 'derives workspace from the entity when workspace argument is blank' do
      entity = double('Entity', workspace: workspace_double)

      expect(::Email::PortalResolver).to receive(:resolve).with(
        hash_including(workspace: workspace_double, resolution_type: :workspace)
      ).and_return(resolved_portal)

      helper.send(:itsm_resolve_template_metadata, nil,
                  resolution_type: :workspace,
                  entity: entity)
    end

    it 'uses the entity itself as the workspace when it is a Workspace instance' do
      workspace_class = Class.new do
        def self.name
          'Workspace'
        end

        def display_id
          5
        end
      end
      workspace_entity = workspace_class.new

      expect(::Email::PortalResolver).to receive(:resolve).with(
        hash_including(workspace: workspace_entity, resolution_type: :workspace)
      ).and_return(resolved_portal)

      helper.send(:itsm_resolve_template_metadata, nil,
                  resolution_type: :workspace,
                  entity: workspace_entity)
    end
  end

  describe '.msp_resolve_template_metadata' do
    it 'returns the recipient host from the first member workspace portal' do
      msp_portal = double('Portal', host: 'msp.example.com')
      msp_workspace = double('Workspace', portal: msp_portal)
      recipient_user = double('User')
      allow(recipient_user).to receive_message_chain(:member_workspaces, :first).and_return(msp_workspace)

      expect(helper.send(:msp_resolve_template_metadata, recipient_user)).to eq(
        registers: { recipient_host: 'msp.example.com' }
      )
    end

    it 'falls back to an empty string when recipient_user is nil' do
      expect(helper.send(:msp_resolve_template_metadata, nil)).to eq(
        registers: { recipient_host: '' }
      )
    end

    it 'falls back to an empty string when the recipient has no member workspaces' do
      recipient_user = double('User')
      allow(recipient_user).to receive_message_chain(:member_workspaces, :first).and_return(nil)

      expect(helper.send(:msp_resolve_template_metadata, recipient_user)).to eq(
        registers: { recipient_host: '' }
      )
    end
  end
end
