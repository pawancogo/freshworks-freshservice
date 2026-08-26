# frozen_string_literal: true

require 'spec_helper'

RSpec.describe TimeTracking::ProxyService, type: :service do
  include AccountHelper
  include UsersHelper

  before_all do
    @account = create_test_account
  end

  let(:agent_user) { add_test_agent(@account) }
  let(:delegatee_user) { add_test_agent(@account) }

  before do
    @account.make_current
    User.current = agent_user
  end

  let(:args) { { key: 'value' } }
  let(:endpoint) { '/test-endpoint' }
  let(:method) { :post }
  let(:proxy_service) { described_class.new(args, endpoint, method) }

  describe '#agent_additional_fields' do
    let(:reporting_manager) { add_test_agent(@account) }
    let(:delegation) { double('delegation', delegatee_id: delegatee_user.id) }

    context 'when user has a reporting manager with delegation' do
      let(:agent_cache_entry) { double('agent_cache', :[] => nil, user: reporting_manager).tap { |d| allow(d).to receive(:[]).with(:user_id).and_return(reporting_manager.id) } }

      before do
        allow(agent_user).to receive(:reporting_manager_id).and_return(reporting_manager.id)
        allow(agent_user).to receive(:is_reporting_manager?).and_return(false)
        allow(agent_user).to receive(:time_zone).and_return('America/New_York')
        allow(Itil::Delegation).to receive(:current_delegation).with(reporting_manager.id).and_return(delegation)
        allow(Account.current).to receive(:agents_from_cache).and_return([agent_cache_entry])
        allow(reporting_manager).to receive(:privilege?).with(:view_time_entries).and_return(false)
      end

      it 'returns reporting manager delegatee_id' do
        fields = proxy_service.send(:agent_additional_fields)

        expect(fields).to eq({
          reporting_manager_id: reporting_manager.id,
          is_reporting_manager: false,
          agent_timezone: 'America/New_York',
          delegatee_id: delegatee_user.id,
          has_view_time_entries_privilege: false
        })
      end

      it 'calls Itil::Delegation.current_delegation with reporting_manager_id' do
        expect(Itil::Delegation).to receive(:current_delegation).with(reporting_manager.id).and_return(delegation)
        proxy_service.send(:agent_additional_fields)
      end
    end

    context 'when reporting manager has no delegation' do
      let(:agent_cache_entry) { double('agent_cache', :[] => nil, user: reporting_manager).tap { |d| allow(d).to receive(:[]).with(:user_id).and_return(reporting_manager.id) } }

      before do
        allow(agent_user).to receive(:reporting_manager_id).and_return(reporting_manager.id)
        allow(agent_user).to receive(:is_reporting_manager?).and_return(false)
        allow(agent_user).to receive(:time_zone).and_return('UTC')
        allow(Itil::Delegation).to receive(:current_delegation).with(reporting_manager.id).and_return(nil)
        allow(Account.current).to receive(:agents_from_cache).and_return([agent_cache_entry])
        allow(reporting_manager).to receive(:privilege?).with(:view_time_entries).and_return(false)
      end

      it 'returns fields with nil delegatee_id' do
        fields = proxy_service.send(:agent_additional_fields)

        expect(fields).to eq({
          reporting_manager_id: reporting_manager.id,
          is_reporting_manager: false,
          agent_timezone: 'UTC',
          delegatee_id: nil,
          has_view_time_entries_privilege: false
        })
      end
    end

    context 'when reporting manager is not found in agents_from_cache' do
      before do
        allow(agent_user).to receive(:reporting_manager_id).and_return(reporting_manager.id)
        allow(agent_user).to receive(:is_reporting_manager?).and_return(false)
        allow(agent_user).to receive(:time_zone).and_return('UTC')
        allow(Itil::Delegation).to receive(:current_delegation).with(reporting_manager.id).and_return(nil)
        allow(Account.current).to receive(:agents_from_cache).and_return([])
      end

      it 'returns has_view_time_entries_privilege as false when reporting_manager_user is nil' do
        fields = proxy_service.send(:agent_additional_fields)

        expect(fields).to eq({
          reporting_manager_id: reporting_manager.id,
          is_reporting_manager: false,
          agent_timezone: 'UTC',
          delegatee_id: nil,
          has_view_time_entries_privilege: false
        })
      end
    end

    context 'when user has no reporting manager' do
      before do
        allow(agent_user).to receive(:reporting_manager_id).and_return(nil)
        allow(agent_user).to receive(:is_reporting_manager?).and_return(false)
        allow(agent_user).to receive(:time_zone).and_return('UTC')
      end

      it 'does not call Itil::Delegation.current_delegation' do
        expect(Itil::Delegation).not_to receive(:current_delegation)
        proxy_service.send(:agent_additional_fields)
      end

      it 'returns fields with nil delegatee_id' do
        fields = proxy_service.send(:agent_additional_fields)

        expect(fields).to eq({
          reporting_manager_id: nil,
          is_reporting_manager: false,
          agent_timezone: 'UTC',
          delegatee_id: nil,
          has_view_time_entries_privilege: nil
        })
      end
    end
  end

  describe '#generate_jwt_auth_token' do
    let(:reporting_manager) { add_test_agent(@account) }
    let(:delegation) { double('delegation', delegatee_id: delegatee_user.id) }
    let(:agent_cache_entry) { double('agent_cache', :[] => nil, user: reporting_manager).tap { |d| allow(d).to receive(:[]).with(:user_id).and_return(reporting_manager.id) } }

    context 'when User.current is an agent' do
      before do
        allow(agent_user).to receive(:reporting_manager_id).and_return(reporting_manager.id)
        allow(agent_user).to receive(:is_reporting_manager?).and_return(false)
        allow(agent_user).to receive(:time_zone).and_return('Asia/Kolkata')
        allow(agent_user).to receive(:agent?).and_return(true)
        allow(Itil::Delegation).to receive(:current_delegation).with(reporting_manager.id).and_return(delegation)
        allow(TimeTracking::Privileges).to receive(:for).with(agent_user).and_return([])
        allow(Account.current).to receive(:agents_from_cache).and_return([agent_cache_entry])
        allow(reporting_manager).to receive(:privilege?).with(:view_time_entries).and_return(true)
      end

      it 'merges agent additional fields into JWT payload under user key' do
        expect(proxy_service).to receive(:agent_additional_fields).and_call_original

        token = proxy_service.send(:generate_jwt_auth_token)

        decoded_token = JWT.decode(token, proxy_service.send(:secret), true, { algorithm: 'HS256' })
        payload = decoded_token[0]

        expect(payload).to have_key('user')
        expect(payload['user']['reporting_manager_id']).to eq(reporting_manager.id)
        expect(payload['user']['is_reporting_manager']).to eq(false)
        expect(payload['user']['agent_timezone']).to eq('Asia/Kolkata')
        expect(payload['user']['delegatee_id']).to eq(delegatee_user.id)
        expect(payload['user']['has_view_time_entries_privilege']).to eq(true)
      end

      it 'calls agent_additional_fields when user is an agent' do
        expect(proxy_service).to receive(:agent_additional_fields).and_return({
          reporting_manager_id: reporting_manager.id,
          is_reporting_manager: false,
          agent_timezone: 'UTC',
          delegatee_id: nil,
          has_view_time_entries_privilege: false
        })

        proxy_service.send(:generate_jwt_auth_token)
      end
    end

    context 'when User.current is not an agent' do
      let(:regular_user) { add_new_user(@account) }

      before do
        User.current = regular_user
        allow(regular_user).to receive(:agent?).and_return(false)
        allow(TimeTracking::Privileges).to receive(:for).with(regular_user).and_return([])
      end

      it 'does not merge agent additional fields into JWT payload' do
        expect(proxy_service).not_to receive(:agent_additional_fields)

        token = proxy_service.send(:generate_jwt_auth_token)

        decoded_token = JWT.decode(token, proxy_service.send(:secret), true, { algorithm: 'HS256' })
        payload = decoded_token[0]

        expect(payload).not_to have_key('user')
      end
    end

    context 'when User.current is nil' do
      before do
        User.current = nil
        allow(TimeTracking::Privileges).to receive(:for).with(nil).and_return([])
      end

      it 'does not merge agent additional fields when user is nil' do
        expect(proxy_service).not_to receive(:agent_additional_fields)

        token = proxy_service.send(:generate_jwt_auth_token)

        decoded_token = JWT.decode(token, proxy_service.send(:secret), true, { algorithm: 'HS256' })
        payload = decoded_token[0]

        expect(payload).not_to have_key('user')
      end
    end
  end
end
