# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Va::TimerNode do
  include TicketHelper
  include GroupHelper
  include WorkflowsHelper

  setup :activate_authlogic

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @account.features.workflow.create
  end

  context 'Out of business hour timer node' do

    it 'Out of business hour time calculation' do
      bh = Account.current.business_calendar.active.first
      timer_obj = Object.new.extend(Va::TimerNode)
      end_of_day = Time.end_of_workday(Time.zone.now, bh)
      timer_obj.send(:adjust_out_of_business_hour, (end_of_day + 1.hour), bh)
    end

  end

  context 'append time to central' do

    it 'should convert timestamp in the message to user timezone' do
      timer_obj = Object.new.extend(Va::TimerNode)
      prefix_message = 'Timer started. Scheduled to end at'
      time = '2022-04-20T06:35:03Z'
      message = "#{prefix_message} #{time}"
      expected_message = "#{prefix_message} #{Time.parse(time).in_time_zone(TimeZone.find_time_zone).strftime(Account.current.date_type(:short_day_with_long_time_separated))}"
      new_message = timer_obj.send(:append_time_to_central, message)
      expect(new_message).to be_eql(expected_message)
    end

    it 'should return the passed message' do
      timer_obj = Object.new.extend(Va::TimerNode)
      message = 'Timer started. Scheduled to end at invalid timestamp'
      new_message = timer_obj.send(:append_time_to_central, message)
      expect(new_message).to be_eql(message)
    end

  end

  context 'log status to central' do

    before_all do
      workflow_hash = {
          name: "Ticket timer automation - #{rand(1..1000)}", description: 'Based on calendar hours',
          status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}, 80001 => {c: '2', r: '2'}, 40002 => {c: '3', r: '2'}} ,
          events: [{
                       wf_node: 1, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'create'}]},
                       flow: {1 => 40001, 40001 => 80001, 80001 => 2} , label: 'tkt raised',
                       nodes: [
                         {
                               label: 'Set priority as medium', wf_node: 40001,
                               data: {target: 'ticket', actions: [{name: 'priority', value: '2'}]}
                           },
                           {
                               label: 'based on clendar hours', wf_node: 80001,
                               data: {based_on: {'value' => '1'}, title: 'based on clendar hours', evaluate_on: 'ticket', name: 'time_node', time: {'value' => 5, 'format' => '1'}, label_id: '1'}
                           }
                       ]
                   },
                   {
                       wf_node: 2, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'schedule'}]},
                       flow: {2 => 40002} , label: 'Timer Node', additional_config: {visible: 0, type: 4},
                       nodes: [
                         {
                               label: 'Set priority as high', wf_node: 40002,
                               data: {target: 'ticket', actions: [{name: 'priority', value: '3'}]}
                           }
                       ]
                   }
               ]
      }
      @workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      end
    end

    it 'should log failure status to central' do
      timer_obj = Object.new.extend(Va::TimerNode)
      node = @workflow.events.first.nodes.first
      timer_obj.send(:fetch_meta_data)
      timer_obj.send(:log_status_to_central, false, node, @test_ticket, Time.now.getlocal)
    end

    it 'should not execute when timer limit exceed' do
      @actions_performed = {}
      timer_limit_key = Itil::RedisKeys::WF_TIMER_LIMIT % {account_id: Account.current.id}
      $redis_others.set(timer_limit_key, 100001)
      timer_obj = Object.new.extend(Va::TimerNode)
      node = @workflow.events.first.nodes.first
      timer_obj.send(:eval_timer, node, @test_ticket)
      $redis_others.expire(timer_limit_key, 3)
    end

    it 'should log success status to central' do
      timer_obj = Object.new.extend(Va::TimerNode)
      node = @workflow.events.first.nodes.last
      expect(timer_obj).to receive(:push_log_to_central).at_least(:once).and_call_original
      timer_obj.send(:fetch_meta_data)
      timer_obj.send(:log_status_to_central, true, node, @test_ticket, Time.now.getlocal)
    end

    it 'should log success status for execution' do
      timer_obj = Object.new.extend(Va::TimerNode)
      allow(timer_obj).to receive(:workflow_id).and_return(@workflow.id)
      allow(timer_obj).to receive(:workflow).and_return(@workflow)
      allow(timer_obj).to receive(:next_event_id).and_return(2)
      allow(timer_obj).to receive(:id).and_return(@workflow.events.first.id)
      allow(timer_obj).to receive(:check_timer_limit).and_return(true)
      timer_obj.instance_variable_set("@actions_performed", [])
      node = @workflow.events.first.nodes.last
      expect(timer_obj).to receive(:push_log_to_central).at_least(:once).and_call_original
      timer_obj.send(:fetch_meta_data)
      timer_obj.send(:eval_timer, node, @test_ticket)
    ensure
      timer_obj.instance_variable_set("@actions_performed", nil)
    end

    it 'should not log success status to central' do
      timer_obj = Object.new.extend(Va::TimerNode)
      node = @workflow.events.first.nodes.last
      timer_obj.send(:fetch_meta_data)
      timer_obj.send(:log_status_to_central, true, node, @test_ticket, Time.now.getlocal)
    end

    it 'should not log success status for execution' do
      timer_obj = Object.new.extend(Va::TimerNode)
      allow(timer_obj).to receive(:workflow_id).and_return(@workflow.id)
      allow(timer_obj).to receive(:workflow).and_return(@workflow)
      allow(timer_obj).to receive(:next_event_id).and_return(2)
      allow(timer_obj).to receive(:id).and_return(@workflow.events.first.id)
      timer_obj.instance_variable_set("@actions_performed", [])
      node = @workflow.events.first.nodes.last
      timer_obj.send(:fetch_meta_data)
      timer_obj.send(:eval_timer, node, @test_ticket)
    ensure
      timer_obj.instance_variable_set("@actions_performed", nil)
    end

    it 'should not execute when custom timer limit exceed' do
      # @workflow = account.workflows.last
      timer_obj = Object.new.extend(Va::TimerNode)
      allow(timer_obj).to receive(:check_timer_limit).and_return(true)
      allow(timer_obj).to receive(:enqueue_workflow).and_return([false, '2022'])
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:enqueue_workflow).and_return([false, DateTime.now])
      timer_obj.instance_variable_set("@actions_performed", [])
      node = @workflow.events.first.nodes.last
      allow(timer_obj).to receive(:workflow).and_return(@workflow)
      allow(timer_obj).to receive(:id).and_return(@workflow.events.first.id)

      timer_obj.send(:fetch_meta_data)
      timer_obj.send(:eval_timer, node, account.tickets.first)
    end

  end

  context 'check limit' do
    it 'should not execute when custom timer limit exceed' do
      @actions_performed = {}
      exec_limit_key = Itil::RedisKeys::TIMER_EXE_LIMIT % {account_id: Account.current.id}
      $redis_others.set(exec_limit_key, 1)
      timer_limit_key = Itil::RedisKeys::WF_TIMER_LIMIT % {account_id: Account.current.id}
      $redis_others.set(timer_limit_key, 2)
      timer_obj = Object.new.extend(Va::TimerNode)
      response = timer_obj.send(:check_timer_limit)
      expect(response).to be_eql(false)
      $redis_others.del(exec_limit_key)
    end

    it 'should set the expiry, if there is no limit' do
      @actions_performed = {}
      exec_limit_key = Itil::RedisKeys::TIMER_EXE_LIMIT % {account_id: Account.current.id}
      $redis_others.set(exec_limit_key, 1)
      timer_limit_key = Itil::RedisKeys::WF_TIMER_LIMIT % {account_id: Account.current.id}
      $redis_others.del(timer_limit_key) if $redis_others.get(timer_limit_key)
      timer_obj = Object.new.extend(Va::TimerNode)
      response = timer_obj.send(:check_timer_limit)
      expect(response).to be_eql(true)
      expiry = BaseRedis.get_expiry(timer_limit_key)
      expect(expiry).to be > 0
      $redis_others.del(exec_limit_key)
    end

    it 'should execute when custom timer limit exceed' do
      @actions_performed = {}
      exec_limit_key = Itil::RedisKeys::TIMER_EXE_LIMIT % {account_id: Account.current.id}
      $redis_others.set(exec_limit_key, 2)
      timer_limit_key = Itil::RedisKeys::WF_TIMER_LIMIT % {account_id: Account.current.id}
      $redis_others.set(timer_limit_key, 1)
      timer_obj = Object.new.extend(Va::TimerNode)
      response = timer_obj.send(:check_timer_limit)
      expect(response).to be_eql(true)
      $redis_others.del(exec_limit_key)
    end

    it 'should take default limit when no custom limit is set' do
      @actions_performed = {}
      timer_limit_key = Itil::RedisKeys::WF_TIMER_LIMIT % {account_id: Account.current.id}
      $redis_others.set(timer_limit_key, 100001)
      timer_obj = Object.new.extend(Va::TimerNode)
      response = timer_obj.send(:check_timer_limit)
      expect(response).to be_eql(false)
      $redis_others.del(timer_limit_key)
    end
  end
end
