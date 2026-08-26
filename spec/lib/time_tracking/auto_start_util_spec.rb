# frozen_string_literal: true

require 'spec_helper'

RSpec.describe TimeTracking::AutoStartUtil, type: :helper do
  include AccountHelper
  include UsersHelper
  include TicketHelper

  # Test class to include the module
  let(:test_class) do
    Class.new do
      include TimeTracking::AutoStartUtil

      attr_accessor :item

      def initialize(item = nil)
        @item = item
      end
    end
  end

  let(:mock_item) { create_ticket({responder_id: @agent.id}) }
  let(:test_instance) { test_class.new(mock_item) }
  let(:mock_responder) { @agent }

  before do
    @account.make_current
    User.current = @agent
    allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
    allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
    allow(::Config).to receive(:time_tracking_config).and_return({
      'ticket_time_entry_configs' => {
        auto_start_timer: true,
        disable_time_tracking_by_status_ids: [1, 3]
      }
    })
  end

  describe '#remove_first_time_visit_key' do
    it 'removes the first time visit key from Redis' do
      expect(::BaseRedis).to receive(:remove_key).with(test_instance.send(:first_time_visit_redis_key))

      test_instance.remove_first_time_visit_key
    end
  end

  describe '#set_first_time_visit_key' do
    it 'sets the first time visit key to true in Redis' do
      expect(::BaseRedis).to receive(:set_key).with(test_instance.send(:first_time_visit_redis_key), true)

      test_instance.set_first_time_visit_key
    end
  end

  describe '#first_time_visit?' do
    context 'when all conditions are met' do
      before do
        allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
        allow(test_instance).to receive(:current_user_is_assigned_agent?).and_return(true)
      end

      it 'returns true' do
        expect(test_instance.first_time_visit?).to be true
      end
    end

    context 'when current user is not assigned agent' do
      before do
        allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
        allow(test_instance).to receive(:current_user_is_assigned_agent?).and_return(false)
      end

      it 'returns false' do
        expect(test_instance.first_time_visit?).to be false
      end
    end
  end

  describe 'private methods' do
    describe '#current_object' do
      context 'when instance is not having @item' do
        let(:test_instance_without_item) { test_class.new(nil) }
        it 'returns self' do
          expect(test_instance_without_item.send(:current_object)).to eq(test_instance_without_item)
        end
      end

      context 'when instance is having @item' do
        let(:test_instance_with_item) { test_class.new(mock_item) }

        it 'returns @item' do
          expect(test_instance_with_item.send(:current_object)).to eq(mock_item)
        end
      end
    end

    describe '#current_user_is_assigned_agent?' do
      context 'when current object has a current responder' do
        before do
          test_instance.instance_variable_set(:@item, mock_item)
        end

        it 'returns true' do
          expect(test_instance.send(:current_user_is_assigned_agent?)).to be true
        end
      end

      context 'when current object has no responder' do
        it 'returns nil' do
          item_without_responder = create_ticket({responder_id: nil})
          test_instance.instance_variable_set(:@item, item_without_responder)
          expect(test_instance.send(:current_user_is_assigned_agent?)).to be nil
        end
      end

      context 'when responder is not current' do
        it 'returns false' do
          agent1 = add_agent_to_account(Account.current, {first_name: 'testing1', last_name: 'testing1lname', email: Faker::Internet.email,
                                                                                              active: 1, role: 1 })
          item_with_non_current_responder = create_ticket({responder_id: agent1.user_id})
          test_instance.instance_variable_set(:@item, item_with_non_current_responder)
          expect(test_instance.send(:current_user_is_assigned_agent?)).to be false
        end
      end
    end

    describe '#time_entry_actions_allowed?' do

      context 'time_tracking_configs is nil' do
        before do
          allow(test_instance).to receive(:time_tracking_configs).and_return(nil)
        end

        it 'returns false' do
          expect(test_instance.send(:time_entry_actions_allowed?)).to be false
        end
      end

      context 'when auto_start_timer is enabled and status is not disabled' do
        before do
          allow(test_instance).to receive(:module_configs).and_return({
            auto_start_timer: true,
            disable_time_tracking_by_status_ids: [1, 3]
          })
        end

        it 'returns true' do
          expect(test_instance.send(:time_entry_actions_allowed?)).to be true
        end
      end

      context 'when auto_start_timer is disabled' do
        before do
          allow(test_instance).to receive(:module_configs).and_return({
            auto_start_timer: false,
            disable_time_tracking_by_status_ids: [1, 3]
          })
        end

        it 'returns false' do
          expect(test_instance.send(:time_entry_actions_allowed?)).to be false
        end
      end

      context 'when status is in disabled list' do
        it 'returns false' do
          allow(test_instance).to receive(:module_configs).and_return({
            auto_start_timer: true,
            disable_time_tracking_by_status_ids: [2, 3]
          })
          expect(test_instance.send(:time_entry_actions_allowed?)).to be false
        end
      end
    end

    describe '#time_entry_creation_allowed?' do
      context 'when time_tracking_configs is blank' do
        before do
          allow(test_instance).to receive(:time_tracking_configs).and_return(nil)
        end

        it 'returns true' do
          expect(test_instance.send(:time_entry_creation_allowed?)).to be true
        end
      end

      context 'when module_configs is nil' do
        before do
          allow(test_instance).to receive(:time_tracking_configs).and_return({})
          allow(test_instance).to receive(:module_configs).and_return(nil)
        end

        it 'returns true' do
          expect(test_instance.send(:time_entry_creation_allowed?)).to be true
        end
      end

      context 'when status is not in disabled list' do
        before do
          allow(test_instance).to receive(:module_configs).and_return({
            disable_time_tracking_by_status_ids: [1, 3]
          })
          mock_item.status = 2
        end

        it 'returns true' do
          expect(test_instance.send(:time_entry_creation_allowed?)).to be true
        end
      end

      context 'when status is in disabled list' do
        before do
          allow(test_instance).to receive(:module_configs).and_return({
            disable_time_tracking_by_status_ids: [1, 3]
          })
          mock_item.status = 1
        end

        it 'returns false' do
          expect(test_instance.send(:time_entry_creation_allowed?)).to be false
        end
      end

      context 'when disable_time_tracking_by_status_ids is nil' do
        before do
          allow(test_instance).to receive(:module_configs).and_return({
            disable_time_tracking_by_status_ids: nil
          })
          mock_item.status = 1
        end

        it 'returns true (treats nil as empty array)' do
          expect(test_instance.send(:time_entry_creation_allowed?)).to be true
        end
      end
    end

    describe '#time_tracking_configs' do
      it 'returns symbolized config from Config.time_tracking_config' do
        config = { 'key' => 'value' }
        allow(::Config).to receive(:time_tracking_config).and_return(config)

        result = test_instance.send(:time_tracking_configs)
        expect(result).to eq({ key: 'value' })
      end

      it 'memoizes the result' do
        allow(::Config).to receive(:time_tracking_config).and_return({ 'key' => 'value' })

        test_instance.send(:time_tracking_configs)
        test_instance.send(:time_tracking_configs)

        expect(::Config).to have_received(:time_tracking_config).once
      end
    end

    describe '#module_configs' do

      it 'returns configs for the current module' do
        result = test_instance.send(:module_configs)
        expect(result).to eq({auto_start_timer: true, disable_time_tracking_by_status_ids: [1, 3]})
      end

      it 'should memoize the result' do
        test_instance.send(:module_configs)
        test_instance.send(:module_configs)

        expect(::Config).to have_received(:time_tracking_config).once
      end
    end

    describe '#module_name' do
      context 'when current object is a Ticket' do
        let(:ticket_item) { double('ticket', class: 'Ticket') }

        before do
          test_instance.instance_variable_set(:@item, ticket_item)
        end

        it 'returns "ticket"' do
          expect(test_instance.send(:module_name)).to eq('ticket')
        end
      end

      context 'when current object is a Change' do
        let(:change_item) { double('change', class: 'Change') }

        before do
          test_instance.instance_variable_set(:@item, change_item)
        end

        it 'returns "change"' do
          expect(test_instance.send(:module_name)).to eq('change')
        end
      end

      it 'memoizes the result' do
        test_instance.send(:module_name)
        test_instance.send(:module_name)

        expect(test_instance.instance_variable_get(:@module_name)).to be_present
      end
    end

    describe '#first_time_visit_redis_key' do

      it 'generates the correct Redis key format' do
        key = test_instance.send(:first_time_visit_redis_key)
        expected_key = ::Redis::RedisKeys::FIRST_TIME_VISIT_BY_ASSIGNED_AGENT % {
          account_id: @account.id,
          display_id: mock_item.display_id,
          module_name: mock_item.class.to_s.demodulize.downcase
        }
        expect(key).to eq(expected_key)
      end

      it 'memoizes the result' do
        test_instance.send(:first_time_visit_redis_key)
        test_instance.send(:first_time_visit_redis_key)

        expect(test_instance.instance_variable_get(:@first_time_visit_redis_key)).to be_present
      end
    end
  end
end
