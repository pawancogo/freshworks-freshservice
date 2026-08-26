# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspaceStrategies::Helpers::EmailConfig do
  include TicketHelper
  include EmailConfigsHelper
  include WorkspaceTestHelper

  let(:email_configs) { described_class }

  def force_workspace_primary_email_config!(workspace_id, email_config)
    EmailConfig.where(workspace_id: workspace_id).where.not(id: email_config.id).update_all(primary_role: false)
    email_config.update_column(:primary_role, true)
    email_config.reload
  end

  describe '#allowed_keys' do
    it '#should return allowed_keys' do
      expect(email_configs.send(:allowed_keys)).to eq(%i(reply_email_config))
    end
  end

  describe '#itsm_reply_email_config' do
    before_all do
      @email_config = create_email_config({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
    end

    it '#should return ticket email config' do
      ticket = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      ticket.email_config_id = @email_config.id
      expect(email_configs.send(:itsm_reply_email_config, ticket)).to eq(@email_config)
    end

    it '#should return workspace email config' do
      ticket = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      expect(ticket.email_config_id).to be_nil
      expect(email_configs.send(:itsm_reply_email_config, ticket)).to eq(ticket.workspace.primary_email_config)
    end
  end

  describe '#msp_reply_email_config', account_mode: :msp do
    before_all do
      @test_workspace = create_workspace(primary: false)
      @email_config = create_email_config({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      @global_email_config = create_email_config({ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
    end

    it '#should return ticket email config' do
      ticket = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      ticket.email_config_id = @email_config.id
      expect(email_configs.send(:msp_reply_email_config, ticket)).to eq(@email_config)
    end

    it '#should return workspace email config' do
      ticket = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      expect(ticket.email_config_id).to be_nil
      expect(email_configs.send(:msp_reply_email_config, ticket)).to eq(ticket.workspace.primary_email_config)
    end

    it '#should return account\'s default primary email config if ticket & workspace email config not configured' do
      ticket = build_ticket({ workspace_id: @test_workspace.display_id })
      expect(ticket.email_config_id).to be_nil
      expect(@test_workspace.primary_email_config).to be_nil
      expect(email_configs.send(:msp_reply_email_config, ticket)).to eq(@account.primary_email_config)
    end

    it '#should prioritize local workspace primary email config over global workspace primary email config' do
      # Create a local workspace with a primary email config
      local_workspace = create_workspace(primary: false)
      local_primary_config = create_email_config({
        workspace_id: local_workspace.display_id,
        primary_role: true
      })
      force_workspace_primary_email_config!(local_workspace.display_id, local_primary_config)
      local_workspace.reload

      # Ensure global workspace has a primary email config
      global_workspace = ::Account.current.global_workspace_from_cache
      allow(::Account.current).to receive(:global_workspace_from_cache).and_return(global_workspace)
      global_primary_config = create_email_config({
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        primary_role: true
      })
      force_workspace_primary_email_config!(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, global_primary_config)
      global_workspace&.reload

      # Create a ticket in the local workspace without ticket-level email config
      ticket = build_ticket({ workspace_id: local_workspace.display_id })
      allow(ticket).to receive(:workspace).and_return(local_workspace.reload)
      expect(ticket.email_config_id).to be_nil

      # Verify local primary email config is returned (not global)
      result = email_configs.send(:msp_reply_email_config, ticket)
      expect(result).to eq(local_primary_config)
      expect(result).not_to eq(global_primary_config)
    end

    it '#should fall back to global workspace primary email config when local workspace has no primary' do
      # Create a local workspace without a primary email config
      local_workspace = create_workspace(primary: false)
      expect(local_workspace.primary_email_config).to be_nil

      # Ensure global workspace has a primary email config
      global_workspace = ::Account.current.global_workspace_from_cache
      allow(::Account.current).to receive(:global_workspace_from_cache).and_return(global_workspace)
      global_primary_config = create_email_config({
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        primary_role: true
      })
      force_workspace_primary_email_config!(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, global_primary_config)
      global_workspace&.reload

      # Create a ticket in the local workspace without ticket-level email config
      ticket = build_ticket({ workspace_id: local_workspace.display_id })
      expect(ticket.email_config_id).to be_nil

      # Verify global workspace primary email config is returned
      result = email_configs.send(:msp_reply_email_config, ticket)
      expect(result).to eq(global_primary_config)
    end

    it '#should prioritize ticket-level email config over workspace primary email configs' do
      # Create a local workspace with a primary email config
      local_workspace = create_workspace(primary: false)
      local_primary_config = create_email_config({
        workspace_id: local_workspace.display_id,
        primary_role: true
      })
      force_workspace_primary_email_config!(local_workspace.display_id, local_primary_config)
      local_workspace.reload

      # Create a different email config for ticket-level
      ticket_level_config = create_email_config({
        workspace_id: local_workspace.display_id,
        primary_role: false
      })

      # Create a ticket with ticket-level email config set
      ticket = build_ticket({ workspace_id: local_workspace.display_id })
      ticket.email_config_id = ticket_level_config.id

      # Verify ticket-level email config is returned (highest priority)
      result = email_configs.send(:msp_reply_email_config, ticket)
      expect(result).to eq(ticket_level_config)
      expect(result).not_to eq(local_primary_config)
    end

    it '#should return nil when entity workspace is nil' do
      # Create a ticket without a workspace
      ticket = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      allow(ticket).to receive(:workspace).and_return(nil)
      expect(ticket.email_config_id).to be_nil

      # Verify nil is returned when workspace is nil
      result = email_configs.send(:msp_reply_email_config, ticket)
      expect(result).to be_nil
    end

    it '#should fall back to account primary email config when global workspace is nil' do
      # Create a local workspace without a primary email config
      local_workspace = create_workspace(primary: false)
      expect(local_workspace.primary_email_config).to be_nil

      # Stub global_workspace_from_cache to return nil
      allow(::Account.current).to receive(:global_workspace_from_cache).and_return(nil)

      # Create a ticket in the local workspace without ticket-level email config
      ticket = build_ticket({ workspace_id: local_workspace.display_id })
      expect(ticket.email_config_id).to be_nil

      # Verify account primary email config is returned when global workspace is nil
      result = email_configs.send(:msp_reply_email_config, ticket)
      expect(result).to eq(@account.primary_email_config)
    end
  end
end
