# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Resque::AroundPerform do

  include Resque::AroundPerform

  it 'should reset the email config' do
    Thread.current[:email_config] = @account.primary_email_config
    after_perform_reset_email_config({})
    expect(Thread.current[:email_config]).to be_nil
  end

end
