# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe StatusPage::TicketDefaultViewFixtureService do
  let(:it_workspace) { @account.workspaces.create({ name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:it], primary: true }) }
  let(:non_it_workspace) { @account.workspaces.create({ name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr], primary: false }) }

  describe '#call' do
    context 'for existing IT workspaces' do
      before { @account.ticket_filters.where(name: "#{it_workspace.name} Status Page Incidents").destroy_all }

      it 'seeds default views' do
        expect(@account.ticket_filters.where(name: "#{it_workspace.name} Status Page Incidents").count).to be_eql(0)
        described_class.new.call
        expect(@account.ticket_filters.where(name: "#{it_workspace.name} Status Page Incidents").count).to be_eql(1)
        filter_condition = [{ 'condition' => "helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.status_page_ref_id}", 'operator' => 'is_provided', 'value' => 'is_provided' },
                            { 'condition' => 'workspace_id', 'operator' => 'is', 'value' => it_workspace.display_id }, StatusPage::TicketDefaultViewFixtureService::NOT_SPAM, StatusPage::TicketDefaultViewFixtureService::NOT_DELETED]
        expect(@account.ticket_filters.find_by(name: "#{it_workspace.name} Status Page Incidents").data[:data_hash]).to be_eql(filter_condition)
      end
    end

    context 'for non-IT workspaces' do
      before { @account.ticket_filters.where(name: "#{non_it_workspace.name} Status Page Incidents").destroy_all }

      it 'does not seed default views' do
        expect(@account.ticket_filters.where(name: "#{non_it_workspace.name} Status Page Incidents").count).to be_eql(0)
        described_class.new.call
        expect(@account.ticket_filters.where(name: "#{non_it_workspace.name} Status Page Incidents").count).to be_eql(0)
      end
    end

    context 'seed-fu behavior' do
      before { @account.ticket_filters.where(name: "#{it_workspace.name} Status Page Incidents").destroy_all }

      it 'will not duplicate the default views if the filters are present by any chance' do
        expect(@account.ticket_filters.where(name: "#{it_workspace.name} Status Page Incidents").count).to be_eql(0)
        3.times { described_class.new.call }
        expect(@account.ticket_filters.where(name: "#{it_workspace.name} Status Page Incidents").count).to be_eql(1)
      end
    end
  end
end
