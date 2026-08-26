require 'spec_helper'
RSpec.describe TimeEntryValidation do
  it "user numericality" do
    allow(Account).to(receive(:current).and_return(Account.first))
    controller_params = { "agent_id" => "x" }
    item = nil
    time_entry = TimeEntryValidation.new(controller_params, item, true)
    time_entry.valid?(:create)
    error = time_entry.errors.full_messages
    expect(error.include?("Agent datatype_mismatch")).to(eq(true))

  end
  it "start time timer not running" do
    allow(Account).to(receive(:current).and_return(Account.first))
    tkt = Helpdesk::Ticket.first
    time = Time.zone.now.to_s
    controller_params = { "timer_running" => false, "start_time" => time }
    item = nil
    time_entry = TimeEntryValidation.new(controller_params, item, false)
    time_entry.valid?
    error = time_entry.errors.full_messages
    expect(error.include?("Start time timer_running_false")).to(eq(true))
    expect(error.include?("User is not a number")).to(eq(false))
    expect(time_entry.error_options).to(eq(:timer_running => ({}), :start_time => ({ :code => :incompatible_field })))

  end
  it "invalid time spent minutes" do
    allow(Account).to(receive(:current).and_return(Account.first))
    tkt = Helpdesk::Ticket.first
    controller_params = { "timer_running" => false, "time_spent" => "89:78" }
    item = nil
    time_entry = TimeEntryValidation.new(controller_params, item, false)
    time_entry.valid?
    error = time_entry.errors.full_messages
    expect(error.include?("Time spent invalid_format")).to(eq(true))

  end
  it "invalid time spent string" do
    allow(Account).to(receive(:current).and_return(Account.first))
    tkt = Helpdesk::Ticket.first
    controller_params = { "timer_running" => false, "time_spent" => "sdfdgfd" }
    item = nil
    time_entry = TimeEntryValidation.new(controller_params, item, false)
    time_entry.valid?
    error = time_entry.errors.full_messages
    expect(error.include?("Time spent invalid_format")).to(eq(true))
    expect(time_entry.error_options).to(eq(:timer_running => ({}), :time_spent => ({ :accepted => :"hh:mm" })))

  end
  it "start time multiple errors" do
    allow(Account).to(receive(:current).and_return(Account.first))
    tkt = Helpdesk::Ticket.first
    controller_params = { "timer_running" => false, "time_spent" => "sdfdgfd", "start_time" => "23/12/2001" }
    item = nil
    time_entry = TimeEntryValidation.new(controller_params, item, false)
    time_entry.valid?
    error = time_entry.errors.full_messages
    expect(error.include?("Start time timer_running_false")).to(eq(true))

  end
  it "start time when timer running already" do
    allow(Account).to(receive(:current).and_return(Account.first))
    tkt = Helpdesk::Ticket.first
    item = Helpdesk::TimeSheet.new(:timer_running => true, :user_id => 2)
    controller_params = { :start_time => "" }.stringify_keys!
    time_entry = TimeEntryValidation.new(controller_params, item, true)
    time_entry.valid?(:update)
    error = time_entry.errors.full_messages
    expect(error.include?("Start time timer_running_true")).to(eq(true))

  end
  it "start time when timer running is false" do
    allow(Account).to(receive(:current).and_return(Account.first))
    tkt = Helpdesk::Ticket.first
    controller_params = { :start_time => "", :timer_running => false }.stringify_keys!
    time_entry = TimeEntryValidation.new(controller_params, nil, false)
    time_entry.valid?
    error = time_entry.errors.full_messages
    expect(error.include?("Start time timer_running_false")).to(eq(true))

  end
  it "agent id multiple errors" do
    allow(Account).to(receive(:current).and_return(Account.first))
    tkt = Helpdesk::Ticket.first
    controller_params = { "timer_running" => false, "agent_id" => "89", "start_time" => "23/12/2001" }
    item = Helpdesk::TimeSheet.new(:timer_running => true, :user_id => 2)
    time_entry = TimeEntryValidation.new(controller_params, item, false)
    time_entry.valid?(:update)
    error = time_entry.errors.full_messages
    expect(error.include?("Agent cant_update_user")).to(eq(true))
    expect(time_entry.error_options).to(eq(:billable => ({}), :timer_running => ({}), :start_time => ({ :code => :incompatible_field }), :agent_id => ({ :code => :incompatible_field })))

  end
  it "agent id when timer running" do
    allow(Account).to(receive(:current).and_return(Account.first))
    tkt = Helpdesk::Ticket.first
    controller_params = { "agent_id" => nil }
    item = Helpdesk::TimeSheet.new(:timer_running => true, :user_id => 2)
    time_entry = TimeEntryValidation.new(controller_params, item, false)
    time_entry.valid?(:update)
    error = time_entry.errors.full_messages
    expect(error.include?("Agent cant_update_user")).to(eq(true))
    expect(time_entry.error_options).to(eq(:billable => ({}), :timer_running => ({}), :agent_id => ({ :code => :incompatible_field })))

  end
  it "billable does not allow empty string" do
    allow(Account).to(receive(:current).and_return(Account.first))
    tkt = Helpdesk::Ticket.first
    controller_params = { "billable" => "" }
    item = Helpdesk::TimeSheet.new(:timer_running => true, :user_id => 2)
    time_entry = TimeEntryValidation.new(controller_params, item, false)
    time_entry.valid?(:update)
    error = time_entry.errors.full_messages
    expect(error.include?("Billable datatype_mismatch")).to(eq(true))
  end
  it "billable allows nil true and false" do
    allow(Account).to(receive(:current).and_return(Account.first))
    tkt = Helpdesk::Ticket.first
    item = Helpdesk::TimeSheet.new(:timer_running => true, :user_id => 2)
    controller_params = {}
    time_entry = TimeEntryValidation.new(controller_params, item, false)
    time_entry.valid?(:update)
    error = time_entry.errors.full_messages
    expect(error).to(eq([]))
    controller_params = { :billable => true }
    time_entry = TimeEntryValidation.new(controller_params, item, false)
    time_entry.valid?(:update)
    error = time_entry.errors.full_messages
    expect(error).to(eq([]))
    controller_params = { :billable => false }
    time_entry = TimeEntryValidation.new(controller_params, item, false)
    time_entry.valid?(:update)
    error = time_entry.errors.full_messages
    expect(error).to(eq([]))
  end
end
