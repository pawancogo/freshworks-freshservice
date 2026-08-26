# frozen_string_literal: true

module Ticket
  class SharerAccessRevokeService < ApplicationService
    def initialize(ticket_id:)
      @ticket = Account.current.tickets.find(ticket_id)
    end

    def call
      workspace = ticket.workspace
      ticket.sharer_subscriptions.includes(:user, user: :member_workspaces).find_each(batch_size: 100) do |subscription|
        user = subscription.user
        next if user.helpdesk_agent? || user.belongs_to_workspace_ids.include?(workspace.display_id)

        subscription.destroy
      end
    end

    private

    attr_reader :ticket
  end
end
