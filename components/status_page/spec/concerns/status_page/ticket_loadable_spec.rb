# frozen_string_literal: true

require_relative '../../spec_helper'

class TestTicketLoadableController < ApplicationController
  include StatusPage::TicketLoadable

  attr_accessor :current_account, :current_user, :params
end

RSpec.describe StatusPage::TicketLoadable, type: :controller do
  include WorkspacesHelper
  include RolesHelper
  include TicketHelper

  let(:account) { Account.current || @account }
  let(:agent) do
    account.users.find_by(helpdesk_agent: true) ||
    FactoryBot.create(:agent, account: account, email: 'agent@example.com')
  end

  let(:valid_ticket) do
    account.tickets.where.not(deleted: true).first ||
      FactoryBot.create(:ticket, account: account, requester: agent)
  end

  let(:controller_instance) { TestTicketLoadableController.new }

  before do
    controller_instance.current_account = account
    controller_instance.current_user = agent
  end

  describe 'concern inclusion' do
    it 'should be includable in controllers' do
      expect(TestTicketLoadableController.included_modules).to include(StatusPage::TicketLoadable)
    end

    it 'should extend ActiveSupport::Concern' do
      expect(StatusPage::TicketLoadable).to respond_to(:included)
    end

    it 'should add private methods to including class' do
      expect(controller_instance.private_methods).to include(:load_ticket)
      expect(controller_instance.private_methods).to include(:change_current_workspace)
    end
  end

  describe '#load_ticket' do
    context 'with valid ticket_id' do
      it 'should load ticket and set @ticket instance variable' do
        controller_instance.params = { ticket_id: valid_ticket.display_id }

        controller_instance.send(:load_ticket)

        expect(controller_instance.instance_variable_get(:@ticket)).to eq(valid_ticket)
      end

      it 'should load ticket using current_account.tickets scope' do
        controller_instance.params = { ticket_id: valid_ticket.display_id }

        permissible_relation = double('permissible_relation')
        expect(controller_instance.current_account.tickets).to receive(:permissible)
          .with(controller_instance.current_user)
          .and_return(permissible_relation)
        expect(permissible_relation).to receive(:find_by)
          .with(display_id: valid_ticket.display_id)
          .and_return(valid_ticket)

        controller_instance.send(:load_ticket)

        expect(controller_instance.instance_variable_get(:@ticket)).to eq(valid_ticket)
      end

      it 'should respect permissible scope for current_user' do
        controller_instance.params = { ticket_id: valid_ticket.display_id }

        empty_relation = account.tickets.none
        expect(controller_instance.current_account.tickets).to receive(:permissible)
          .with(controller_instance.current_user)
          .and_return(empty_relation)

        expect(controller_instance).to receive('log_and_render_404')

        controller_instance.send(:load_ticket)

        expect(controller_instance.instance_variable_get(:@ticket)).to be_nil
      end
    end

    context 'with invalid ticket_id' do
      it 'should not set @ticket and call log_and_render_404 for non-existent ticket' do
        controller_instance.params = { ticket_id: 'non-existent-ticket-id' }

        expect(controller_instance).to receive('log_and_render_404')

        controller_instance.send(:load_ticket)

        expect(controller_instance.instance_variable_get(:@ticket)).to be_nil
      end

      it 'should not set @ticket and call log_and_render_404 for nil ticket_id' do
        controller_instance.params = { ticket_id: nil }

        expect(controller_instance).to receive('log_and_render_404')

        controller_instance.send(:load_ticket)

        expect(controller_instance.instance_variable_get(:@ticket)).to be_nil
      end

      it 'should not set @ticket and call log_and_render_404 for empty string ticket_id' do
        controller_instance.params = { ticket_id: '' }

        expect(controller_instance).to receive('log_and_render_404')

        controller_instance.send(:load_ticket)

        expect(controller_instance.instance_variable_get(:@ticket)).to be_nil
      end
    end

    context 'edge cases' do
      it 'should handle missing params gracefully' do
        controller_instance.params = {}

        expect(controller_instance).to receive('log_and_render_404')

        expect { controller_instance.send(:load_ticket) }.not_to raise_error
        expect(controller_instance.instance_variable_get(:@ticket)).to be_nil
      end

      it 'should handle integer ticket_id' do
        controller_instance.params = { ticket_id: valid_ticket.display_id.to_i }

        controller_instance.send(:load_ticket)

        expect(controller_instance.instance_variable_get(:@ticket)).to eq(valid_ticket)
      end
    end
  end

  describe '#change_current_workspace' do
    context 'with ticket having workspace' do
      it 'should call make_current on ticket workspace' do
        mock_workspace = double('workspace')
        valid_ticket.instance_variable_set(:@workspace, mock_workspace)
        allow(valid_ticket).to receive(:workspace).and_return(mock_workspace)

        controller_instance.instance_variable_set(:@ticket, valid_ticket)

        expect(mock_workspace).to receive(:make_current)

        controller_instance.send(:change_current_workspace)
      end

      it 'should access workspace through @ticket instance variable' do
        mock_workspace = double('workspace')
        allow(mock_workspace).to receive(:make_current)

        mock_ticket = double('ticket')
        allow(mock_ticket).to receive(:workspace).and_return(mock_workspace)

        controller_instance.instance_variable_set(:@ticket, mock_ticket)

        expect(mock_ticket).to receive(:workspace).and_return(mock_workspace)

        controller_instance.send(:change_current_workspace)
      end
    end

    context 'error scenarios' do
      it 'should raise error when ticket has no workspace' do
        mock_ticket = double('ticket')
        allow(mock_ticket).to receive(:workspace).and_return(nil)

        controller_instance.instance_variable_set(:@ticket, mock_ticket)

        expect { controller_instance.send(:change_current_workspace) }.to raise_error(NoMethodError)
      end

      it 'should raise error when @ticket is not set' do
        controller_instance.instance_variable_set(:@ticket, nil)

        expect { controller_instance.send(:change_current_workspace) }.to raise_error(NoMethodError)
      end
    end
  end

  describe 'method visibility' do
    it 'should define load_ticket as private method' do
      expect(controller_instance.private_methods).to include(:load_ticket)
      expect(controller_instance.public_methods).not_to include(:load_ticket)
    end

    it 'should define change_current_workspace as private method' do
      expect(controller_instance.private_methods).to include(:change_current_workspace)
      expect(controller_instance.public_methods).not_to include(:change_current_workspace)
    end
  end

  describe 'integration' do
    it 'should work together - load ticket then change workspace' do
      mock_workspace = double('workspace')
      controller_instance.params = { ticket_id: valid_ticket.display_id }

      controller_instance.send(:load_ticket)
      expect(controller_instance.instance_variable_get(:@ticket)).to eq(valid_ticket)

      ticket = controller_instance.instance_variable_get(:@ticket)
      allow(ticket).to receive(:workspace).and_return(mock_workspace)

      expect(mock_workspace).to receive(:make_current)
      controller_instance.send(:change_current_workspace)
    end
  end
end
