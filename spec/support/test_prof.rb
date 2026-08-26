# frozen_string_literal: true
require "test_prof/recipes/rspec/before_all"
require 'test_prof/recipes/rspec/let_it_be'

# TODO: Cleanup after Ruby 2.7+ upgrade
# This is patched because, in the test-prof gem, there is a handling for Rails versions > 6 using
# the Array filter_map method. filter_map method is introduced only as part of Ruby 2.7
# Patching here, since initializer is not called in all cases
module TestProf
  module BeforeAll
    module Adapters
      module ActiveRecord
        class << self
          def all_connections
            Array.wrap(::ActiveRecord::Base.connection)
          end
        end
      end
    end
  end
end

TestProf::LetItBe.configure do |config|
  # Make refind activated by default
  config.default_modifiers[:refind] = true
end