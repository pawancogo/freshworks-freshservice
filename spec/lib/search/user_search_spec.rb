# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Search::UserSearch do
  include Search::UserSearch

  before { @agent.make_current }
  before_all do
    @agent.make_current
    @additional_settings = Account.current.account_additional_settings.additional_settings
  end

  let(:ticket_controller_obj) { Support::TicketsController.new }

  describe '#search_users_for_sharing' do
    it 'returns empty array when user does not have deparments associated' do
      allow(ticket_controller_obj).to receive(:current_account).and_return(@account)
      @account.account_additional_settings.update(additional_settings: { ticket_sharing_for_requester_option: 'department_users'})
      allow(ticket_controller_obj).to receive(:current_account).and_return(Account.current)
      res = ticket_controller_obj.search_users_for_sharing
      expect(res).to eq([])
    end

    it 'returns the user name when user have access to view all users' do
      ticket_controller_obj.params = { query: "#{@agent.email}" }
      @account.account_additional_settings.update(additional_settings: { ticket_sharing_for_requester_option: 'all_users'})
      allow(ticket_controller_obj).to receive(:current_account).and_return(Account.current)
      res = ticket_controller_obj.search_users_for_sharing
      expect(res.first.name).to eq(@agent.name)
    end
  end

  describe '#search_users_from_es_v2' do
    context 'when department search is enabled and user has no departments' do
      before do
        allow(User).to receive(:current).and_return(double('User', customer?: true, departments: []))
        allow(current_account).to receive(:msp_enabled?).and_return(true)
      end

      it 'returns an empty array' do
        query = 'test query'
        result = search_users_from_es_v2(query, true)
        expect(result).to eq([])
      end
    end

    context 'when department search is enabled and user has departments' do
      before do
        allow(User).to receive(:current).and_return(double('User', customer?: true, departments: %w[dept1 dept2]))
        allow(current_account).to receive(:msp_enabled?).and_return(true)
        allow_any_instance_of(Search::UserSearch).to receive(:params).and_return({})
      end

      it 'returns the result from Search::UsersFromEsV2' do
        query = 'test query'
        result = %w[user1 user2]
        allow(Search::UsersFromEsV2).to receive(:new).and_return(double('Search::UsersFromEsV2', call: result))
        expect(search_users_from_es_v2(query)).to eq(result)
      end
    end
  end
end
