# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Services::IncidentFormHandler, type: :service do
  include Ticket::TicketFieldsSpecHelper
  include WorkspacesHelper
  include TicketHelper
  include WorkspaceHelper
  include ClientHelper

  let(:account) { Account.current }
  let(:agent) { @agent }
  let(:requester) { add_new_user(account) }
  let(:field) { create_department_field }
  let(:params) { { 'requester' => requester.email, 'teamsPayload' => {} } }
  let(:handler) { described_class.new(params) }
  let(:department) { Itil::Department.create!(name: 'dep1', account: Account.current) }
  let(:department2) { Itil::Department.create!(name: 'dep2', account: Account.current) }

  describe '#department_field_data' do
    context 'when current user is a customer' do
      before do
        requester.make_current
      end

      context 'when requester user exists' do
        before do
          requester.departments << department
        end

        it 'returns department choices from requester user departments' do
          result = handler.send(:department_field_data, field)
          expect(result).to be_a(Hash)
          expect(result[:type]).to eq('dropdown')
          expect(result[:choices]).to contain_exactly(
                                        { title: department.name, value: department.id.to_s }
                                      )
        end
      end

      context 'when requester user does not exist' do
        let(:params) { { 'requester' => 'nonexistent@example.com', 'teamsPayload' => {} } }

        it 'returns empty choices array' do
          result = handler.send(:department_field_data, field)
          expect(result[:choices]).to eq([])
        end
      end

      context 'when requester user has no departments' do
        it 'returns empty choices array' do
          result = handler.send(:department_field_data, field)
          expect(result[:choices]).to eq([])
        end
      end
    end

    context 'when current user is an agent', account_mode: :msp do

      before do
        agent.make_current
      end

      context 'when workspace has multiple departments' do
        let(:client1) { create_client(primary: false) }
        let(:dep1) { Itil::Department.create!(name: 'dep1', account: Account.current, workspace: client1) }
        let(:dep2) { Itil::Department.create!(name: 'dep2', account: Account.current, workspace: client1) }

        before do
          client1.make_current
          allow(Workspace.current).to receive(:departments).and_return([dep1, dep2])
        end

        it 'returns all workspace departments as choices' do
          result = handler.send(:department_field_data, field)
          expect(result[:choices]).to contain_exactly(
                                       { title: dep1.name, value: dep1.id.to_s },
                                       { title: dep2.name, value: dep2.id.to_s }
                                     )
        end
      end

      context 'when workspace has no departments' do
        let(:empty_client) { create_client(primary: false) }

        before do
          empty_client.make_current
        end

        it 'returns empty choices array' do
          result = handler.send(:department_field_data, field)
          expect(result[:choices]).to eq([])
        end
      end
    end
  end

  private

  def create_department_field
    account.ticket_fields.find_by(field_type: 'default_department') ||
      create_custom_field_ticket('default_department', :dropdown, { field_type: 'default_department' })
  end

end
