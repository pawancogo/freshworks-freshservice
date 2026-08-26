# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.to_s.concat('/spec/lib/shared_examples/itam_placeholders_drop.rb')

describe ::Change::ChangeDrop do
  include Itil::ChangeHelper

  setup :activate_authlogic
  before do
    @account.reload
    @account.make_current
    login_admin
  end

  let(:test_change) { create_change({status: 2}) }

  it_should_behave_like 'ItamPlaceholdersDrop', {module_name: 'change'}

  it 'test due_by_hrs' do
    test_change.due_by = Time.zone.now + 1
    cd = ::Change::ChangeDrop.new(test_change)
    instance_variable_set(:@source, test_change)
    cd.send('due_by_hrs').should eql(test_change.send(:due_by).in_time_zone(User.current.time_zone).strftime('%I:%M %p'))
  end

  it 'test due_by_time' do
    test_change.due_by = Time.zone.now + 1
    cd = ::Change::ChangeDrop.new(test_change)
    instance_variable_set(:@source, test_change)
    result = test_change.send(:due_by).in_time_zone(User.current.time_zone)
    cd.send('due_by_time').should eql(result.strftime(@account.date_type(:short_day_with_time_and_zone)))
  end
end
