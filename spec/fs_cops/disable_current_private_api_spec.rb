# frozen_string_literal: true
require 'spec_helper'
require 'rubocop'
require 'rubocop/rspec/support'
require_relative '../../runway/fs_cops/disable_current_private_api.rb'

describe RuboCop::Cop::DisableCurrentPrivateApi do
  include RuboCop::RSpec::ExpectOffense
  subject(:cop) { described_class.new }

  it 'registers an offense when assigning true to Current.private_api' do
    expect_offense(<<~RUBY)
      Current.private_api = true
      ^^^^^^^^^^^^^^^^^^^^^^^^^^ Do not set Current.private_api directly, stub them using stub_private_api instead
    RUBY
  end

  it 'registers an offense when assigning false to Current.private_api' do
    expect_offense(<<~RUBY)
      Current.private_api = false
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Do not set Current.private_api directly, stub them using stub_private_api instead
    RUBY

  end
  it 'does not register an offense when private_api is called on callers other than Current' do
    expect_no_offenses(<<~RUBY)
      ClassName.private_api = some_variable
    RUBY
  end
end
