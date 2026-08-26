# frozen_string_literal: true
require 'spec_helper'
require 'rubocop'
require 'rubocop/rspec/support'
require_relative '../../runway/fs_cops/avoid_sneaky_save.rb'

RSpec.describe Runway::FsCops::AvoidSneakySave, :config, type: :unit do
  include RuboCop::RSpec::ExpectOffense

  it 'should register an offense when sneaky_save is called' do
    expect_offense(<<~RUBY)
      user.sneaky_save
      ^^^^^^^^^^^^^^^^ The sneaky_save is deprecated in Rails 7. Use .save(validate: false) to skip validations or use update_columns or update_all to skip the validation and callbacks
    RUBY
  end

  it 'should register an offense when sneaky_save! is called' do
    expect_offense(<<~RUBY)
      user.sneaky_save!
      ^^^^^^^^^^^^^^^^^ The sneaky_save! is deprecated in Rails 7. Use .save(validate: false) to skip validations or use update_columns or update_all to skip the validation and callbacks
    RUBY
  end

  it 'should NOT register an offense when save is called' do
    expect_no_offenses(<<~RUBY)
      user.save
    RUBY
  end

  it 'should NOT register an offense when save with validate false is called' do
    expect_no_offenses(<<~RUBY)
      user.save(validate: false)
    RUBY
  end

  it 'should NOT register an offense when update_columns is called' do
    expect_no_offenses(<<~RUBY)
      user.update_columns(name: 'John')
    RUBY
  end
end
