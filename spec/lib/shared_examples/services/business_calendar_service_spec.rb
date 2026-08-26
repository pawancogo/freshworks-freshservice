# frozen_string_literal: true
require Sla::Engine.root.join('spec/support/sla_policy_helper.rb')
RSpec.shared_examples 'Business Calendar Service' do |mod|
  include BusinessCalendarPolicyHelper
  include SlaPolicyHelper

  let(:group) { @account.groups_from_cache.sample }

  context '#initialize' do
    it 'should initialize with item and group' do
      item = send("create_#{mod}")
      service = described_class.new(item, group)
      expect(service.item).to eq(item)
      expect(service.group).to eq(group)
    end
  end

  context '#execute' do
    it 'should set the matching time zone' do
      item = send("create_#{mod}")
      service = described_class.new(item, group)
      expect(service).to receive(:set_matching_time_zone).and_return(true)
      service.execute do
        # do nothing
      end
    end

    it 'should yield the block given' do
      item = send("create_#{mod}")
      service = described_class.new(item, group)
      expect(service).to receive(:set_matching_time_zone).and_return(true)
      val = false
      service.execute do
        val = true
      end
      expect(val).to eq(true)
    end

    it 'should reset the thread variable' do
      item = send("create_#{mod}")
      service = described_class.new(item, group)
      expect(service).to receive(:set_matching_time_zone).and_return(true)
      service.execute do
        # do nothing
      end
      expect(Thread.current[TicketConstants::BUSINESS_HOUR_CALLER_THREAD]).to eq(nil)
    end

    it 'should reset the time zone' do
      curr_time_zone = Time.zone
      item = send("create_#{mod}")
      service = described_class.new(item, group)
      allow(service).to receive(:set_matching_time_zone) do
        Time.zone = "America/New_York"
      end
      service.execute do
        # do nothing
      end
      expect(Time.zone).to eq(curr_time_zone)
    end
  end

  context '#set_matching_time_zone' do
    it 'should set the thread variable' do
      item = send("create_#{mod}")
      service = described_class.new(item, group)
      expect(service).to receive(:sla_in_bh?).and_return(true)
      expect(service).to receive(:set_matching_calendar_time_zone).and_return(true)
      service.set_matching_time_zone
      expect(Thread.current[TicketConstants::BUSINESS_HOUR_CALLER_THREAD]).to eq(group)
    end

    it 'should set the time zone to account time zone if multiple_business_hours is not enabled' do
      item = send("create_#{mod}")
      service = described_class.new(item, group)
      allow(service.current_account).to receive(:features_included?).with(:multiple_business_hours).and_return(false)
      expect(service).to receive(:set_account_time_zone).and_call_original
      service.set_matching_time_zone
      expect(Time.zone.name).to eq(@account.time_zone)
      expect(Thread.current[TicketConstants::BUSINESS_HOUR_CALLER_THREAD]).to eq(group)
    end

    it 'should set the calendar time zone if multiple_business_hours is enabled and sla_in_bh? is false' do
      item = send("create_#{mod}")
      service = described_class.new(item, group)
      allow(service.current_account).to receive(:features_included?).with(:multiple_business_hours).and_return(true)
      expect(service).to receive(:sla_in_bh?).and_return(false)
      expect(service).to receive(:set_calendar_time_zone).and_return(true)
      service.set_matching_time_zone
      expect(Thread.current[TicketConstants::BUSINESS_HOUR_CALLER_THREAD]).to eq(group)
    end

    it 'should set matching calendar time zone if sla_in_bh? is true' do
      item = send("create_#{mod}")
      service = described_class.new(item, group)
      allow(service.current_account).to receive(:features_included?).with(:multiple_business_hours).and_return(true)
      expect(service).to receive(:sla_in_bh?).and_return(true)
      expect(service).to receive(:set_matching_calendar_time_zone).and_return(true)
      service.set_matching_time_zone
      expect(Thread.current[TicketConstants::BUSINESS_HOUR_CALLER_THREAD]).to eq(group)
    end
  end

  context '#sla_in_bh?' do
    it 'should return true if override_bhrs is false' do
      item = send("create_#{mod}", { priority: 4 })
      item.sla_policy = send("create_#{mod}_sla_policy") # defaults to priority 4 and override_bhrs is false
      service = described_class.new(item, group)
      expect(service.sla_in_bh?).to eq(true)
    end

    it 'should return false if override_bhrs is true' do
      item = send("create_#{mod}")
      item.priority = 4
      item.sla_policy = send("create_#{mod}_sla_policy")
      item.sla_policy.sla_details.find_by(priority: 4).update({ override_bhrs: true })
      item.sla_policy.reload
      service = described_class.new(item, group)
      expect(service.sla_in_bh?).to eq(false)
    end

    it 'should return false if sla_policy is deleted' do
      item = send("create_#{mod}")
      item.sla_policy = nil
      service = described_class.new(item, group)
      expect(service.sla_in_bh?).to eq(false)
    end
  end

  context '#set_matching_calendar_time_zone' do
    it 'should set the time zone to the matching calendar time zone' do
      item = send("create_#{mod}")
      service = described_class.new(item, group)
      calendar = create_business_calendar
      expect(service).to receive(:matching_calendar_by_policies).and_return(calendar)
      service.set_matching_calendar_time_zone
      expect(Time.zone.name).to eq(calendar.time_zone)
      expect(item.business_calendar_id).to eq(calendar.id)
    end

    it 'should set account time zone if time zone is not present' do
      item = send("create_#{mod}")
      service = described_class.new(item, group)
      calendar = create_business_calendar
      calendar.time_zone = nil
      calendar.save(validate: false)
      expect(service).to receive(:matching_calendar_by_policies).and_return(calendar)
      service.set_matching_calendar_time_zone
      expect(Time.zone.name).to eq(@account.time_zone)
      expect(item.business_calendar_id).to eq(calendar.id)
    end
  end

  context '#matching_calendar_by_policies' do
    it 'should return the matching calendar if the condition is met' do
      item = send("create_#{mod}")
      service = described_class.new(item, group)
      calendar = @account.business_calendar.sample
      calendar2 = @account.business_calendar.where.not(id: calendar.id).sample || create_business_calendar
      policy = create_business_calendar_policy(business_calendar_policy_param({ conditions: { all: [
        {
          "name": 'priority',
          "value": '1',
          "operator": 'is',
          "evaluate_on": mod
        }] }, module_type: mod.to_sym, business_calendar_id: calendar.id }))
      policy2 = create_business_calendar_policy(business_calendar_policy_param({ conditions: { all: [
        {
          "name": 'priority',
          "value": '4',
          "operator": 'is',
          "evaluate_on": mod
        }] }, module_type: mod.to_sym, business_calendar_id: calendar2.id }))
      item.priority = 4
      expect(service).to receive(:fetch_policies).and_return([policy, policy2])
      expect(service.matching_calendar_by_policies).to eq(calendar2)
    end

    it 'should return the default calendar if no condition is met' do
      item = send("create_#{mod}")
      service = described_class.new(item, group)
      calendar = @account.business_calendar.sample
      calendar2 = @account.business_calendar.where.not(id: calendar.id).sample || create_business_calendar
      policy = create_business_calendar_policy(business_calendar_policy_param({ conditions: { all: [
        {
          "name": 'priority',
          "value": '1',
          "operator": 'is',
          "evaluate_on": mod
        }] }, module_type: mod.to_sym, business_calendar_id: calendar.id }))
      policy2 = create_business_calendar_policy(business_calendar_policy_param({ conditions: { all: [
        {
          "name": 'priority',
          "value": '4',
          "operator": 'is',
          "evaluate_on": mod
        }] }, module_type: mod.to_sym, business_calendar_id: calendar2.id }))
      item.priority = 2
      expect(service).to receive(:fetch_policies).and_return([policy, policy2])
      expect(service.matching_calendar_by_policies).to eq(@account.default_business_calendar)
    end

    it 'should return the calendar if condition_data is blank' do
      item = send("create_#{mod}")
      service = described_class.new(item, group)
      calendar = @account.business_calendar.sample
      calendar2 = @account.business_calendar.where.not(id: calendar.id).sample || create_business_calendar
      policy = create_business_calendar_policy(business_calendar_policy_param({ conditions: {}, module_type: mod.to_sym, business_calendar_id: calendar.id }))
      policy.data = {}
      policy2 = create_business_calendar_policy(business_calendar_policy_param({ conditions: { all: [
        {
          "name": 'priority',
          "value": '4',
          "operator": 'is',
          "evaluate_on": mod
        }] }, module_type: mod.to_sym, business_calendar_id: calendar2.id }))
      item.priority = 2
      expect(service).to receive(:fetch_policies).and_return([policy, policy2])
      expect(service.matching_calendar_by_policies).to eq(calendar)
    end
  end

  context '#fetch_policies' do
    it 'should return the policies' do
      @account.business_calendar_policies.delete_all
      item = send("create_#{mod}")
      service = described_class.new(item, group)
      10.times { create_business_calendar_policy(business_calendar_policy_param({ module_type: :change })) }
      10.times { create_business_calendar_policy(business_calendar_policy_param({ module_type: :ticket })) }
      10.times { create_business_calendar_policy(business_calendar_policy_param({ module_type: :problem })) }
      expect(service.fetch_policies.length).to eq(10)
      expect(service.fetch_policies.map(&:module_type).uniq).to eq([mod])
    end

    it 'should return the policies by order of position' do
      @account.business_calendar_policies.delete_all
      item = send("create_#{mod}")
      service = described_class.new(item, group)
      10.times { create_business_calendar_policy(business_calendar_policy_param({ module_type: :change })) }
      10.times { create_business_calendar_policy(business_calendar_policy_param({ module_type: :ticket })) }
      10.times { create_business_calendar_policy(business_calendar_policy_param({ module_type: :problem })) }
      pos = service.fetch_policies.map(&:position)
      expect(pos).to eq(pos.sort)
    end

    it 'should return the policies by workspace order of position' do

      @workspace1 = @account.workspaces.create(
        name: 'Workspace2', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )
      @workspace2 = @account.workspaces.create(
        name: 'Workspace3', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )
      @workspace1.make_current
      @account.default_business_calendar.workspace_id = 1
      @account.default_business_calendar.save(validate: false)
      10.times { create_business_calendar_policy(business_calendar_policy_param({ module_type: mod, workspace_id: @workspace1.display_id })) }
      10.times { create_business_calendar_policy(business_calendar_policy_param({ module_type: mod, workspace_id: @workspace2.display_id })) }
      allow_any_instance_of(mod.capitalize.constantize.const_get('ServiceObjects::SlaService')).to receive(:default_sla_policy).and_return(@account.sla_policies.send("#{mod}_default"))
      item = send("create_#{mod}", { workspace_id: @workspace1.display_id })
      service = described_class.new(item, group)
      pos = service.fetch_policies.map(&:position)
      expect(pos).to eq(pos.sort)
    end
  end

  context '#set_calendar_time_zone' do
    it 'should set the group calendar time zone if present' do
      item = send("create_#{mod}")
      grp = group
      grp.business_calendar = create_business_calendar
      service = described_class.new(item, grp)
      service.set_calendar_time_zone
      expect(Time.zone.name).to eq(grp.business_calendar.time_zone)
    end

    it 'should set the account time zone if group calendar is not present' do
      item = send("create_#{mod}")
      grp = group
      grp.business_calendar = nil
      service = described_class.new(item, group)
      service.set_calendar_time_zone
      expect(Time.zone.name).to eq(@account.time_zone)
    end

    it 'should set the account time zone if group is not present' do
      item = send("create_#{mod}")
      service = described_class.new(item, nil)
      service.set_calendar_time_zone
      expect(Time.zone.name).to eq(@account.time_zone)
    end
  end

  context '#set_group_calendar_time_zone' do
    it 'should set the group calendar time zone' do
      item = send("create_#{mod}")
      grp = group
      grp.business_calendar = create_business_calendar
      service = described_class.new(item, grp)
      service.set_group_calendar_time_zone
      expect(Time.zone.name).to eq(grp.business_calendar.time_zone)
    end

    it 'should set the account time zone if group calendar is not present' do
      item = send("create_#{mod}")
      grp = group
      calendar = create_business_calendar
      calendar.time_zone = nil
      grp.business_calendar = calendar
      service = described_class.new(item, group)
      service.set_group_calendar_time_zone
      expect(Time.zone.name).to eq(@account.time_zone)
    end
  end

  context '#set_account_time_zone' do
    it 'should set the account time zone' do
      item = send("create_#{mod}")
      allow(Account.current).to receive(:time_zone).and_return('America/New_York')
      service = described_class.new(item, group)
      service.set_account_time_zone
      expect(Time.zone.name).to eq('America/New_York')
    end
  end

  context '#current_account' do
    it 'should return the current account' do
      item = send("create_#{mod}")
      service = described_class.new(item, group)
      expect(service.current_account).to eq(@account)
    end

    it 'should memoize the current account' do
      item = send("create_#{mod}")
      service = described_class.new(item, group)
      expect(service.current_account).to eq(@account)
      expect(service.current_account).to eq(@account)
    end
  end
end