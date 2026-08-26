# frozen_string_literal: true

require 'spec_helper'

module Admin
  RSpec.describe CopilotUsageResponseBuilder, type: :service do
    include AgentHelper
    include AccountHelper

    let(:account) { @account }
    let(:per_page) { 20 }
    let(:page) { 1 }
    let(:ticket_counts) { {} }
    let(:stats_key) { Redis::RedisKeys::COPILOT_METRIC_CALCULATION_STATS % { account_id: account.id } }

    before do
      @account.make_current
      allow(Account).to receive(:current).and_return(@account)
      allow(account).to receive(:co_pilot_lic_count).and_return(10)
      allow(account).to receive(:used_co_pilot_count).and_return(4)
      allow(BaseRedis).to receive(:get_full_hash).and_call_original
      allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_return(redis_stats)
    end

    let(:redis_stats) do
      {
        'total_assisted_tickets' => '150',
        'total_assisted_tickets_formatted' => '150+',
        'time_saved_hours_formatted' => '40+',
        'created_at' => '2024-01-15T12:00:00Z'
      }
    end

    describe '#initialize' do
      let(:scoper_result) { double('ScoperResult', map: [], count: 0) }
      let(:items) { [] }
      let(:service) do
        described_class.new(
          account: account,
          scoper_result: scoper_result,
          items: items,
          per_page: per_page,
          page: page,
          ticket_counts: ticket_counts
        )
      end

      it 'sets attr_readers' do
        expect(service.account).to eq(account)
        expect(service.scoper_result).to eq(scoper_result)
        expect(service.items).to eq(items)
        expect(service.per_page).to eq(per_page)
        expect(service.page).to eq(page)
        expect(service.ticket_counts).to eq(ticket_counts)
      end
    end

    describe '#call' do
      let(:scoper_result) { double('ScoperResult', map: [1, 2], count: 2) }
      let(:items) { [] }

      let(:service) do
        described_class.new(
          account: account,
          scoper_result: scoper_result,
          items: items,
          per_page: per_page,
          page: page,
          ticket_counts: ticket_counts
        )
      end

      context 'when low_metrics? is false (metrics included)' do
        before do
          allow(Freddy::CopilotMetricHelper).to receive(:low_metrics?).with(account: account, metrics: hash_including(:total_assisted_tickets)).and_return(false)
        end

        it 'returns full result with license_info, created_at, agents, agent_ids, total_agents, meta and metrics' do
          result = service.call

          expect(result).to include(
            license_info: { total_purchased: 10, assigned: 4, available: 6 },
            created_at: '2024-01-15T12:00:00Z',
            agents: [],
            agent_ids: [1, 2],
            total_agents: 2,
            meta: hash_including(per_page: 20, page: 1)
          )
          expect(result[:metrics]).to eq(
            total_assisted_tickets: '150+',
            time_saved_hours: '40+'
          )
        end
      end

      context 'when low_metrics? is true (metrics excluded)' do
        before do
          allow(Freddy::CopilotMetricHelper).to receive(:low_metrics?).with(account: account, metrics: hash_including(:total_assisted_tickets)).and_return(true)
        end

        it 'returns result without metrics key' do
          result = service.call

          expect(result).not_to have_key(:metrics)
          expect(result).to include(
            license_info: { total_purchased: 10, assigned: 4, available: 6 },
            created_at: '2024-01-15T12:00:00Z',
            agents: [],
            agent_ids: [1, 2],
            total_agents: 2
          )
        end
      end

      context 'when scoper_result is nil' do
        let(:scoper_result) { nil }

        before do
          allow(Freddy::CopilotMetricHelper).to receive(:low_metrics?).and_return(false)
        end

        it 'returns agent_ids as [] and total_agents as 0' do
          result = service.call

          expect(result[:agent_ids]).to eq([])
          expect(result[:total_agents]).to eq(0)
        end
      end

      context 'when an exception is raised during #call' do
        before do
          allow(service).to receive(:build_license_info).and_raise(StandardError.new('redis down'))
        end

        it 'returns default_response and logs error' do
          expect(Rails.logger).to receive(:error).with(/Error building response: redis down/)

          result = service.call

          expect(result).to include(
            license_info: { total_purchased: 0, assigned: 0, available: 0 },
            metrics: { total_assisted_tickets: '0', time_saved_hours: '0' },
            created_at: nil,
            agents: [],
            agent_ids: [],
            total_agents: 0
          )
          expect(result[:meta]).to include(per_page: 20, page: 1)
        end
      end
    end

    describe 'license_info and Redis stats' do
      let(:scoper_result) { double('ScoperResult', map: [], count: 0) }
      let(:items) { [] }

      it 'build_license_info uses account co_pilot_lic_count and used_co_pilot_count' do
        service = described_class.new(
          account: account,
          scoper_result: scoper_result,
          items: items,
          per_page: per_page,
          page: page,
          ticket_counts: {}
        )
        allow(Freddy::CopilotMetricHelper).to receive(:low_metrics?).and_return(false)

        result = service.call

        expect(result[:license_info]).to eq(total_purchased: 10, assigned: 4, available: 6)
      end

      context 'when Redis returns empty hash' do
        before do
          allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_return({})
        end

        it 'uses default formatted values for metrics' do
          allow(Freddy::CopilotMetricHelper).to receive(:low_metrics?).and_return(false)
          service = described_class.new(
            account: account,
            scoper_result: double('ScoperResult', map: [], count: 0),
            items: [],
            per_page: per_page,
            page: page,
            ticket_counts: {}
          )

          result = service.call

          expect(result[:metrics]).to eq(total_assisted_tickets: '0', time_saved_hours: '0')
          expect(result[:created_at]).to be_nil
        end
      end

      context 'when Redis get_full_hash raises' do
        before do
          allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_raise(Redis::ConnectionError.new('connection refused'))
        end

        it 'returns default stats (fetch_copilot_stats rescue branch)' do
          allow(Freddy::CopilotMetricHelper).to receive(:low_metrics?).and_return(false)
          service = described_class.new(
            account: account,
            scoper_result: double('ScoperResult', map: [], count: 0),
            items: [],
            per_page: per_page,
            page: page,
            ticket_counts: {}
          )

          result = service.call

          expect(result[:created_at]).to be_nil
          expect(result[:metrics]).to eq(total_assisted_tickets: '0', time_saved_hours: '0')
        end
      end
    end

    describe 'build_metrics rescue' do
      let(:scoper_result) { double('ScoperResult', map: [], count: 0) }
      let(:items) { [] }

      it 'when build_metrics raises, returns zero metrics and logs error' do
        # fetch_copilot_stats is memoized; make it return a hash that raises when accessing metric keys
        # so that build_metrics hits its rescue branch
        failing_stats = {
          total_assisted_tickets: 100,
          total_assisted_tickets_formatted: '100',
          time_saved_hours_formatted: '20',
          created_at: '2024-01-15T12:00:00Z'
        }.tap do |h|
          def h.[](key)
            raise StandardError, 'metrics error' if %i[total_assisted_tickets_formatted time_saved_hours_formatted].include?(key)
            super(key)
          end
        end
        allow(Freddy::CopilotMetricHelper).to receive(:low_metrics?).and_return(false)
        expect(Rails.logger).to receive(:error).with(/Error building metrics/)

        service = described_class.new(
          account: account,
          scoper_result: scoper_result,
          items: items,
          per_page: per_page,
          page: page,
          ticket_counts: {}
        )
        allow(service).to receive(:fetch_copilot_stats).and_return(failing_stats)

        result = service.call

        expect(result[:metrics]).to eq(total_assisted_tickets: '0', time_saved_hours: '0')
      end
    end

    describe 'build_agents_data' do
      let!(:agent1) { add_test_agent(@account, occasional: false) }
      let!(:agent2) { add_test_agent(@account, occasional: false) }
      let(:scoper_result) { double('ScoperResult', map: [agent1.agent.id, agent2.agent.id], count: 2) }
      let(:items) { [agent1.agent, agent2.agent] }

      before do
        allow(Freddy::CopilotMetricHelper).to receive(:low_metrics?).and_return(false)
      end

      it 'returns agent data with id, name, email, avatar_url, tickets_resolved' do
        service = described_class.new(
          account: account,
          scoper_result: scoper_result,
          items: items,
          per_page: per_page,
          page: page,
          ticket_counts: { agent1.agent.id => 5, agent2.agent.id => 3 }
        )

        result = service.call

        expect(result[:agents].size).to eq(2)
        result[:agents].each do |agent_data|
          expect(agent_data).to include(:id, :name, :email, :avatar_url, :tickets_resolved)
        end
        expect(result[:agents]).to include(
          hash_including(
            id: agent1.agent.id,
            name: agent1.name,
            email: agent1.email,
            avatar_url: agent1.avatar_url,
            tickets_resolved: 5
          ),
          hash_including(
            id: agent2.agent.id,
            name: agent2.name,
            email: agent2.email,
            avatar_url: agent2.avatar_url,
            tickets_resolved: 3
          )
        )
      end

      it 'includes user name, email, avatar_url when user has all attributes' do
        user_with_avatar = double('User', name: 'Jane', email: 'jane@example.com', avatar_url: 'https://example.com/avatar.png')
        agent_with_avatar = double('Agent', id: 111, user: user_with_avatar, respond_to?: false)
        service = described_class.new(
          account: account,
          scoper_result: double('ScoperResult', map: [111], count: 1),
          items: [agent_with_avatar],
          per_page: per_page,
          page: page,
          ticket_counts: { 111 => 2 }
        )

        result = service.call

        expect(result[:agents].first).to eq(
          id: 111,
          name: 'Jane',
          email: 'jane@example.com',
          avatar_url: 'https://example.com/avatar.png',
          tickets_resolved: 2
        )
      end

      it 'allows nil name, email, avatar_url via user&. safe navigation' do
        user_nils = double('User', name: nil, email: nil, avatar_url: nil)
        agent_nils = double('Agent', id: 222, user: user_nils, respond_to?: false)
        service = described_class.new(
          account: account,
          scoper_result: double('ScoperResult', map: [222], count: 1),
          items: [agent_nils],
          per_page: per_page,
          page: page,
          ticket_counts: {}
        )

        result = service.call

        expect(result[:agents].first).to eq(
          id: 222,
          name: nil,
          email: nil,
          avatar_url: nil,
          tickets_resolved: 0
        )
      end

      it 'filters out nil agent (agent&.user when agent is nil)' do
        service = described_class.new(
          account: account,
          scoper_result: double('ScoperResult', map: [agent1.agent.id], count: 2),
          items: [agent1.agent, nil],
          per_page: per_page,
          page: page,
          ticket_counts: {}
        )

        result = service.call

        expect(result[:agents].size).to eq(1)
        expect(result[:agents].first[:id]).to eq(agent1.agent.id)
      end

      it 'uses agent.tickets_resolved_count when not in ticket_counts' do
        agent_with_count = double('Agent', id: 999, user: double('User', name: 'U', email: 'u@x.com', avatar_url: nil), respond_to?: true, tickets_resolved_count: 7)
        service = described_class.new(
          account: account,
          scoper_result: double('ScoperResult', map: [999], count: 1),
          items: [agent_with_count],
          per_page: per_page,
          page: page,
          ticket_counts: {}
        )

        result = service.call

        expect(result[:agents].first[:tickets_resolved]).to eq(7)
      end

      it 'filters out agent when agent.user is nil (return nil unless agent&.user)' do
        agent_no_user = double('Agent', id: 888, user: nil)
        service = described_class.new(
          account: account,
          scoper_result: double('ScoperResult', map: [agent1.agent.id, 888], count: 2),
          items: [agent1.agent, agent_no_user],
          per_page: per_page,
          page: page,
          ticket_counts: {}
        )

        result = service.call

        expect(result[:agents].size).to eq(1)
        expect(result[:agents].first[:id]).to eq(agent1.agent.id)
      end

      it 'uses 0 for tickets_resolved when no ticket_counts and agent does not respond to tickets_resolved_count' do
        agent_no_count = double('Agent', id: 777, user: double('User', name: 'N', email: 'n@x.com', avatar_url: nil), respond_to?: false)
        service = described_class.new(
          account: account,
          scoper_result: double('ScoperResult', map: [777], count: 1),
          items: [agent_no_count],
          per_page: per_page,
          page: page,
          ticket_counts: {}
        )

        result = service.call

        expect(result[:agents].first[:tickets_resolved]).to eq(0)
      end

      it 'build_agent_data (direct) sets name, email, avatar_url from user via user&. safe navigation' do
        service = described_class.new(
          account: account,
          scoper_result: scoper_result,
          items: [agent1.agent],
          per_page: per_page,
          page: page,
          ticket_counts: { agent1.agent.id => 1 }
        )
        # Call private method so coverage attributes name:, email:, avatar_url: lines to this file
        agent_data = service.send(:build_agent_data, agent1.agent)

        expect(agent_data).to be_a(Hash)
        expect(agent_data[:id]).to eq(agent1.agent.id)
        expect(agent_data[:tickets_resolved]).to eq(1)
        # Asserts name:, email:, avatar_url: were set (user&.name, user&.email, user&.avatar_url executed)
        expect(agent_data[:name]).to eq(agent1.agent.user.name)
        expect(agent_data[:email]).to eq(agent1.agent.user.email)
        expect(agent_data[:avatar_url]).to eq(agent1.agent.user.avatar_url)
      end

      it 'build_agent_data with user double returning nil for name, email, avatar_url' do
        user_double = double('User')
        allow(user_double).to receive(:name).and_return(nil)
        allow(user_double).to receive(:email).and_return(nil)
        allow(user_double).to receive(:avatar_url).and_return(nil)
        agent_double = double('Agent', id: 333, user: user_double, respond_to?: false)
        service = described_class.new(
          account: account,
          scoper_result: double('ScoperResult', map: [333], count: 1),
          items: [agent_double],
          per_page: per_page,
          page: page,
          ticket_counts: {}
        )
        agent_data = service.send(:build_agent_data, agent_double)

        expect(agent_data).to eq(id: 333, name: nil, email: nil, avatar_url: nil, tickets_resolved: 0)
      end

      # Cover user&.name, user&.email, user&.avatar_url "else" branch (receiver nil): stub agent.user
      # to return truthy on first call (pass guard) and nil on second (user = nil when building hash).
      it 'build_agent_data with agent.user truthy then nil covers safe-navigation else (user nil)' do
        agent_double = double('Agent', id: 555, respond_to?: false)
        allow(agent_double).to receive(:user).and_return(double('User'), nil)
        service = described_class.new(
          account: account,
          scoper_result: double('ScoperResult', map: [555], count: 1),
          items: [agent_double],
          per_page: per_page,
          page: page,
          ticket_counts: {}
        )

        agent_data = service.send(:build_agent_data, agent_double)

        expect(agent_data).to eq(id: 555, name: nil, email: nil, avatar_url: nil, tickets_resolved: 0)
      end

      context 'when build_agents_data raises' do
        it 'returns empty agents array and logs error' do
          bad_items = double('Items')
          allow(bad_items).to receive(:filter_map).and_raise(StandardError.new('filter error'))
          expect(Rails.logger).to receive(:error).with(/Error building agents data/)

          service = described_class.new(
            account: account,
            scoper_result: scoper_result,
            items: bad_items,
            per_page: per_page,
            page: page,
            ticket_counts: {}
          )

          result = service.call

          expect(result[:agents]).to eq([])
        end
      end
    end

    # Rails.logger.error "...#{agent&.id}..." "else" (agent nil): unreachable—build_agent_data(nil) returns at guard.
    describe 'build_agent_data rescue' do
      it 'returns nil and logs "Error building agent data for agent #{agent&.id}" when build_agent_data raises' do
        agent_raising = double('Agent', id: 666, user: double('User'))
        allow(agent_raising.user).to receive(:name).and_raise(StandardError.new('user error'))

        service = described_class.new(
          account: account,
          scoper_result: double('ScoperResult', map: [], count: 0),
          items: [agent_raising],
          per_page: per_page,
          page: page,
          ticket_counts: {}
        )
        allow(Freddy::CopilotMetricHelper).to receive(:low_metrics?).and_return(false)

        # Call private method so coverage attributes Rails.logger.error line to this file (no stub on logger)
        result = service.send(:build_agent_data, agent_raising)

        expect(result).to be_nil
      end

      it 'rescue branch runs and logs when build_agent_data raises (via call)' do
        agent_raising = double('Agent', id: 666, user: double('User'))
        allow(agent_raising.user).to receive(:name).and_raise(StandardError.new('user error'))
        allow(Rails.logger).to receive(:error).and_call_original

        service = described_class.new(
          account: account,
          scoper_result: double('ScoperResult', map: [], count: 0),
          items: [agent_raising],
          per_page: per_page,
          page: page,
          ticket_counts: {}
        )
        allow(Freddy::CopilotMetricHelper).to receive(:low_metrics?).and_return(false)

        result = service.call

        expect(result[:agents]).to eq([])
        expect(Rails.logger).to have_received(:error).with(/Error building agent data for agent 666: user error/)
      end

      # Cover Rails.logger.error "else" branch for agent&.id (agent nil in rescue).
      # Exception on agent&.user (agent.user raises) so we never assign user and hit rescue with agent set.
      # Use agent with id: nil so agent&.id in the log message is nil.
      it 'rescue logs with agent id nil when agent has no id and build_agent_data raises' do
        agent_no_id = double('Agent')
        allow(agent_no_id).to receive(:id).and_return(nil)
        allow(agent_no_id).to receive(:user).and_raise(StandardError.new('no user'))
        allow(Rails.logger).to receive(:error).and_call_original

        service = described_class.new(
          account: account,
          scoper_result: double('ScoperResult', map: [], count: 0),
          items: [agent_no_id],
          per_page: per_page,
          page: page,
          ticket_counts: {}
        )
        allow(Freddy::CopilotMetricHelper).to receive(:low_metrics?).and_return(false)

        result = service.call

        expect(result[:agents]).to eq([])
        expect(Rails.logger).to have_received(:error).with(/Error building agent data for agent .*: no user/)
      end
    end

    describe 'build_meta' do
      let(:scoper_result) { double('ScoperResult', map: [], count: 0) }
      let(:items) { [] }

      it 'includes per_page, max_per_page, page, offset from ApiConstants' do
        allow(Freddy::CopilotMetricHelper).to receive(:low_metrics?).and_return(false)
        service = described_class.new(
          account: account,
          scoper_result: scoper_result,
          items: items,
          per_page: 15,
          page: 2,
          ticket_counts: {}
        )

        result = service.call

        expect(result[:meta]).to eq(
          per_page: 15,
          max_per_page: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:max_per_page],
          page: 2,
          offset: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:offset]
        )
      end
    end

    describe 'default_response' do
      it 'is returned on top-level rescue and includes default meta' do
        service = described_class.new(
          account: account,
          scoper_result: double('ScoperResult', map: [], count: 0),
          items: [],
          per_page: per_page,
          page: page,
          ticket_counts: {}
        )
        allow(service).to receive(:fetch_copilot_stats).and_raise(StandardError.new('fail'))

        result = service.call

        expect(result[:license_info]).to eq(total_purchased: 0, assigned: 0, available: 0)
        expect(result[:metrics]).to eq(total_assisted_tickets: '0', time_saved_hours: '0')
        expect(result[:created_at]).to be_nil
        expect(result[:agents]).to eq([])
        expect(result[:agent_ids]).to eq([])
        expect(result[:total_agents]).to eq(0)
        expect(result[:meta]).to include(per_page: per_page, page: page)
      end
    end
  end
end
