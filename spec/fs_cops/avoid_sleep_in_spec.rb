# frozen_string_literal: true
require 'spec_helper'
require 'rubocop'
require 'rubocop/rspec/support'
require_relative '../../runway/fs_cops/avoid_sleep_in_specs.rb'

RSpec.describe RuboCop::Cop::AvoidSleepInSpecs do
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }
  let(:cop_config) { {  } }

  let(:message) { 'Avoid using sleep in test cases' }

  it 'registers an offense for sleep' do
    expect_offense(<<~RUBY, message: message)
      it 'does something' do
        sleep 1
        ^^^^^ {message}
      end
    RUBY
  end

  it 'registers an offense for sleep with brackets' do
    expect_offense(<<~RUBY, message: message)
      it 'does something' do
        sleep (10)
        ^^^^^ {message}
      end
    RUBY
  end

  it 'does not register an offense for other methods' do
    expect_no_offenses(<<~RUBY)
      it 'does something' do
        wait_for_ajax
      end
    RUBY
  end
end
