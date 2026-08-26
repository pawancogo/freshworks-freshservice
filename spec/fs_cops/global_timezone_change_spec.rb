# frozen_string_literal: true
require 'spec_helper'
require 'rubocop'
require 'rubocop/rspec/support'
require_relative '../../runway/fs_cops/global_timezone_change.rb'

RSpec.describe RuboCop::Cop::GlobalTimezoneChange, :config do
  include RuboCop::RSpec::ExpectOffense
  
  it 'registers an offense when timezone is changed globally' do
    expect_offense(<<~RUBY)
      Time.zone = 'Chennai'
      ^^^^^^^^^^^^^^^^^^^^^ Avoid changing timezone directly as it leaks state to other specs
    RUBY
  end
end
