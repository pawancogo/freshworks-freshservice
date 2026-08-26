# frozen_string_literal: true

require 'spec_helper'
RSpec.describe SlackBlockKitHelpers::TicketHelper, type: :helper do
  include Ticket::TicketsTestHelper
  include ClientHelper

  describe '#self.ember_ticket_url' do
    context 'when account mode is ITSM' do
      let(:ticket) { create_ticket }

      it 'should return the ember ticket url' do
        expect(SlackBlockKitHelpers::TicketHelper.ember_ticket_url(ticket)).to eq("#{Account.current.full_url}/a/tickets/#{ticket.display_id}")
      end
    end

    context 'when account mode is MSP', account_mode: :msp do
      let(:portal) { create_portal }
      let(:client) { create_client(@account, support_portal_id: portal.id) }
      let(:ticket) { create_ticket(workspace_id: client.display_id) }

      context 'when current user is present' do
        it 'should return the ember ticket url with current user workspace portal host' do
          expect(SlackBlockKitHelpers::TicketHelper.ember_ticket_url(ticket)).to eq("#{Account.current.url_protocol}://#{@agent.client.portal.host}/a/tickets/#{ticket.display_id}")
        end
      end

      context 'when current user is absent' do
        before do
          ticket
          allow(User).to receive(:current).and_return(nil)
        end

        context 'when ticket has a workspace portal mapping' do
          it 'should return the ember ticket url with ticket workspace portal host' do
            expect(SlackBlockKitHelpers::TicketHelper.ember_ticket_url(ticket)).to eq("#{Account.current.url_protocol}://#{client.portal.host}/a/tickets/#{ticket.display_id}")
          end
        end

        context 'when ticket has no workspace portal mapping' do
          let(:ticket) { create_ticket }

          it 'should return the ember ticket url with account main portal host' do
            expect(SlackBlockKitHelpers::TicketHelper.ember_ticket_url(ticket)).to eq("#{Account.current.url_protocol}://#{Account.current.full_domain}/a/tickets/#{ticket.display_id}")
          end
        end
      end
    end
  end

  describe '#department_arr', account_mode: :msp do

    context 'when workspace is not present' do
      let(:dep1) { Itil::Department.create!(name: 'dep1', account: Account.current) }
      let(:dep2) { Itil::Department.create!(name: 'dep2', account: Account.current) }

      before do
        @agent.make_current
      end

      context 'when user is agent' do
        before do
          allow(Workspace).to receive(:current).and_return(nil)
          allow(Account.current).to receive(:departments).and_return([dep1, dep2])
        end
        it 'returns account departments when workspace is not selected' do
          departments = helper.department_arr
          expect(departments).to include(dep1)
          expect(departments).to include(dep2)
        end
      end
    end

    context 'when workspace is present' do
      let(:client1) { create_client(primary: false) }
      let(:client2) { create_client(primary: false) }
      let(:dep1) { Itil::Department.create!(name: 'dep1', account: Account.current, workspace: client1) }
      let(:dep2) { Itil::Department.create!(name: 'dep2', account: Account.current, workspace: client2) }

      before do
        @agent.make_current
      end

      context 'when user is agent' do
        context 'when workspace have departments' do
          before do
            client1.make_current
          end
          it 'returns departments from selected workspace' do
            departments = helper.department_arr
            expect(departments).to contain_exactly(dep1)
            expect(departments).not_to include(dep2)
          end
        end

        context 'when workspace does not have any departments' do
          let(:client3) { create_client(primary: false) }
          before do
            client3.make_current
          end
          it ' returns empty' do
            departments = helper.department_arr
            expect(departments).to be_empty
          end
        end
      end
    end
  end

  private

  def create_portal(portal_url = "#{Faker::Internet.domain_name}.com")
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
    portal = Portal.new({name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: portal_url})
    portal.save!
    portal.reload
  end
end
