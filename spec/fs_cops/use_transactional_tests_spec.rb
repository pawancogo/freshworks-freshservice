# frozen_string_literal: true
require 'spec_helper'
require 'rubocop'
require 'rubocop/rspec/support'
require_relative '../../runway/fs_cops/use_transactional_fixtures_finders.rb'
describe RuboCop::Cop::UseTransactionalFixturesFinders do
    include RuboCop::RSpec::ExpectOffense
    subject(:cop) { described_class.new }

    it 'registers an offense when assigning false to self.use_transactional_tests' do
      expect_offense(<<~RUBY)
      self.use_transactional_tests = false
           ^^^^^^^^^^^^^^^^^^^^^^^ Use global configuration for use_transactional_fixtures.
      RUBY
    end

  end
