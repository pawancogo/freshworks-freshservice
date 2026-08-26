# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::AiAgent::Services::UserSearchService, type: :unit do
  let(:account) { Account.current }
  let(:search_term) { 'john' }
  let(:limit) { 20 }

  let(:service) do
    described_class.new(search_term: search_term, limit: limit)
  end

  before do
    account.make_current
  end

  describe '#initialize' do
    it 'sets account from Account.current' do
      expect(service.instance_variable_get(:@account)).to eq(account)
    end

    it 'strips search term' do
      service = described_class.new(search_term: '  john  ', limit: limit)
      expect(service.instance_variable_get(:@search_term)).to eq('john')
    end

    it 'handles nil search term' do
      service = described_class.new(search_term: nil, limit: limit)
      expect(service.instance_variable_get(:@search_term)).to eq('')
    end

    context 'limit boundaries' do
      it 'enforces minimum limit of 1' do
        service = described_class.new(search_term: search_term, limit: 0)
        expect(service.instance_variable_get(:@limit)).to eq(1)
      end

      it 'enforces maximum limit of 50' do
        service = described_class.new(search_term: search_term, limit: 100)
        expect(service.instance_variable_get(:@limit)).to eq(50)
      end

      it 'uses default limit when not provided' do
        service = described_class.new(search_term: search_term)
        expect(service.instance_variable_get(:@limit)).to eq(20)
      end
    end
  end

  describe '#call' do
    context 'when search term is blank' do
      let(:search_term) { '' }

      it 'returns empty response' do
        result = service.call
        expect(result).to eq([])
      end

      it 'does not call search service' do
        expect(Search::UsersFromEsV2).not_to receive(:new)
        service.call
      end
    end

    context 'when search term is whitespace only' do
      let(:search_term) { '   ' }

      it 'returns empty response' do
        result = service.call
        expect(result).to eq([])
      end
    end

    context 'when search term is provided' do
      let(:user1) { double('User', id: 1, name: 'John Doe', email: 'john@example.com') }
      let(:user2) { double('User', id: 2, name: 'Johnny Smith', email: 'johnny@example.com') }
      let(:es_search_service) { instance_double(Search::UsersFromEsV2) }

      before do
        allow(Search::UsersFromEsV2).to receive(:new).and_return(es_search_service)
        allow(es_search_service).to receive(:call).and_return([user1, user2])
        allow(user1).to receive(:avatar_url_with_expiry).with(:thumb).and_return('avatar1.png')
        allow(user2).to receive(:avatar_url_with_expiry).with(:thumb).and_return('avatar2.png')
      end

      it 'returns users with profile_url' do
        result = service.call
        expect(result).to be_an(Array)
        expect(result.size).to eq(2)
      end

      it 'includes user id in response' do
        result = service.call
        expect(result.first[:id]).to eq(1)
      end

      it 'includes user name in response' do
        result = service.call
        expect(result.first[:name]).to eq('John Doe')
      end

      it 'includes user email in response' do
        result = service.call
        expect(result.first[:email]).to eq('john@example.com')
      end

      it 'includes profile_url in response' do
        result = service.call
        expect(result.first[:profile_url]).to eq('avatar1.png')
      end

      it 'calls Search::UsersFromEsV2 with correct params' do
        expect(Search::UsersFromEsV2).to receive(:new).with(
          search_term: search_term,
          department: false,
          per_page: limit,
          freshquery_params: 'deleted:false',
          search_context: :requester_autocomplete
        ).and_return(es_search_service)
        service.call
      end
    end

    context 'when avatar_url_with_expiry raises an error' do
      let(:user) { double('User', id: 1, name: 'John Doe', email: 'john@example.com') }
      let(:es_search_service) { instance_double(Search::UsersFromEsV2) }

      before do
        allow(Search::UsersFromEsV2).to receive(:new).and_return(es_search_service)
        allow(es_search_service).to receive(:call).and_return([user])
        allow(user).to receive(:avatar_url_with_expiry).and_raise(StandardError.new('Avatar error'))
      end

      it 'returns nil for profile_url' do
        result = service.call
        expect(result.first[:profile_url]).to be_nil
      end

      it 'does not raise error' do
        expect { service.call }.not_to raise_error
      end
    end
  end

  describe 'constants' do
    it 'has DEFAULT_LIMIT of 20' do
      expect(described_class::DEFAULT_LIMIT).to eq(20)
    end

    it 'has MAX_LIMIT of 50' do
      expect(described_class::MAX_LIMIT).to eq(50)
    end
  end
end
