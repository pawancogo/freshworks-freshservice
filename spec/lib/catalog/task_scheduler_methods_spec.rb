# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Catalog::TaskSchedulerMethods do
  it 'should return webhook url with https' do
    test_instance = Object.new.extend(Catalog::TaskSchedulerMethods)
    output = test_instance.safe_send(:schedule_args, Account.current, Time.zone.now, Time.zone.now + 5.minutes, 123, true, 'sc_lr')
    expect(output[:webhook_url].include?('https://')).to(be_truthy)
  end
end
