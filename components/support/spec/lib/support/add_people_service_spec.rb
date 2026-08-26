# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Support::Tickets::AddPeopleService do
  include TicketHelper
  include GroupHelper

  before(:each) do
    @account = Account.current
    @account.make_current
    @user = create_dummy_customer
    @user.make_current
  end

  describe '#call' do
    context 'when sharer ids are blank' do
      it 'should return empty added_sharers' do
        params = {
          "helpdesk_ticket" => {
            "sharer_ids" => "",
            "cc_email" => {
              "cc_emails" => ""
            }
          },
          "id" => "4"
        }.with_indifferent_access
        ticket = create_ticket
        service = Support::Tickets::AddPeopleService.new(ticket: ticket, params: params)
        expect(service.call).to be true
        expect(service.added_sharers).to eq([])
      end
    end

    context 'when sharer ids are passed' do
      let(:params) do
        {
          "helpdesk_ticket" => {
            "sharer_ids" => "4,5",
            "cc_email" => {
              "cc_emails" => ""
            }
          },
          "id" => "4"
        }.with_indifferent_access
      end
      let(:ticket) { create_ticket }
      let(:service) { Support::Tickets::AddPeopleService.new(ticket: ticket, params: params) }
      context 'when ticket_sharing_department_search? is true' do
        before do
          allow(account).to receive(:ticket_sharing_department_search?).and_return(true)
        end
        it 'should filter by user department' do
          allow(current_account.users).to receive_message_chain(:joins, :where, :ids).and_return([4])
          expect(service.added_sharers).to eq([4])
        end

        it 'should return an empty array if no matching departments' do
          allow(current_account.users).to receive_message_chain(:joins, :where, :ids).and_return([])
          expect(service.added_sharers).to eq([])
        end

        it 'returns empty array when passed_sharers_to_add is empty' do
          allow(service).to receive(:passed_sharers_to_add).and_return([])
          expect(service.added_sharers).to eq([])
        end

        it 'handles nil departments for current user' do
          allow(current_user).to receive(:departments).and_return(nil)
          allow(current_account.users).to receive_message_chain(:joins, :where, :ids).and_return([])
          expect(service.added_sharers).to eq([])
        end

        it 'matches users across multiple departments' do
          allow(current_user).to receive(:departments).and_return(double(ids: [1, 2]))
          allow(current_account.users).to receive_message_chain(:joins, :where, :ids).and_return([4, 5])
          expect(service.added_sharers).to eq([4, 5])
        end

        it 'handles duplicate IDs and removes them' do
          allow(current_user).to receive(:departments).and_return(double(ids: [1]))
          allow(current_account.users).to receive_message_chain(:joins, :where, :ids).and_return([4, 4, 5])
          expect(service.added_sharers).to eq([4, 5])
        end

        it 'handles restricted ticket to be shared' do
          allow_any_instance_of(Account).to receive(:restricted_groups_for_secondary_workspaces?).and_return(true)
          @account.features.secret_groups.create
          restricted_group_agent = add_test_agent(@account)
          restricted_group = create_group_with_agents(@account, {restricted: true, leader_list: [restricted_group_agent.id], agent_list: [restricted_group_agent.id]})
          restricted_group_ticket = create_ticket({}, restricted_group)
          share_params = { "helpdesk_ticket" => { "sharer_ids" => "#{restricted_group_agent.id},4,5", "cc_email" => { "cc_emails" => "" } } }.with_indifferent_access
          allow(current_account.users).to receive_message_chain(:joins, :where, :ids).and_return([4, 5, restricted_group_agent.id])
          add_people_service = Support::Tickets::AddPeopleService.new(ticket: restricted_group_ticket, params: share_params)
          add_people_service.call
          expect(add_people_service.added_sharers).to eq([restricted_group_agent.id])
          @account.features.secret_groups.destroy
        end
      end

      context 'when ticket_sharing_department_search? is false' do
        it 'should ignore department filter' do
          allow(account).to receive(:ticket_sharing_department_search?).and_return(false)
          expect(service.added_sharers).to eq([4, 5])
        end
      end

      context 'when add_sharer_information runs with added sharers' do
        it 'plucks shared user emails and calls Ticket::AddCcEmail with cc_emails and reply_cc (lines 82-83)' do
          ticket = create_ticket
          user1 = add_test_agent(@account)
          user2 = add_test_agent(@account)
          share_params = {
            'helpdesk_ticket' => {
              'sharer_ids' => "#{user1.id},#{user2.id}",
              'cc_email' => { 'cc_emails' => '' }
            },
            'id' => ticket.display_id
          }.with_indifferent_access
          service_instance = described_class.new(ticket: ticket, params: share_params)

          allow(service_instance).to receive(:add_cc).and_return(true)
          allow(@account).to receive(:ticket_sharing_department_search?).and_return(false)
          # When true, users are allowed and sharer_subscriptions are created; when false they go to restricted_sharers
          allow(@account.account_additional_settings).to receive(:additional_settings).and_return({ ticket_sharing_restricted_group_or_workspace: true }.with_indifferent_access)
          allow(service_instance).to receive(:restricted_entity_access).and_return(false)
          allow(Helpdesk::TicketNotifier).to receive(:send_with_sidekiq)

          # Stub shared_users so pluck(:email) returns expected emails (through-association can be empty in test)
          shared_users_relation = double('shared_users_relation')
          allow(ticket).to receive(:shared_users).and_return(shared_users_relation)
          allow(shared_users_relation).to receive(:where).with(id: match_array([user1.id, user2.id])).and_return(shared_users_relation)
          allow(shared_users_relation).to receive(:pluck).with(:email).and_return([user1.email, user2.email])

          add_cc_double = instance_double(Ticket::AddCcEmail, call: true)
          expect(Ticket::AddCcEmail).to receive(:new).with(
            match_array([user1.email, user2.email]),
            ticket,
            [:cc_emails, :reply_cc]
          ).and_return(add_cc_double)

          expect(service_instance.call).to be true
        end
      end
    end
  end
end
