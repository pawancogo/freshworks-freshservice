# frozen_string_literal: true
require 'spec_helper'
require 'rubocop'
require 'rubocop/rspec/support'
require_relative '../../runway/fs_cops/sidekiq_testing_mode_without_block.rb'

RSpec.describe RuboCop::Cop::SidekiqTestingModeWithoutBlock do
  include RuboCop::RSpec::ExpectOffense
  subject(:cop) { described_class.new }

  it 'registers an offense for Sidekiq::Testing.disable! without a block' do
    expect_offense(<<~RUBY)
      Sidekiq::Testing.disable!
      ^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid using Sidekiq::Testing modes without a block. Refer sidekiq_testing_mode_without_block.rb for block usage example
    RUBY
  end

  it 'registers an offense for Sidekiq::Testing.inline! without a block' do
    expect_offense(<<~RUBY)
      Sidekiq::Testing.inline!
      ^^^^^^^^^^^^^^^^^^^^^^^^ Avoid using Sidekiq::Testing modes without a block. Refer sidekiq_testing_mode_without_block.rb for block usage example
    RUBY
  end

  it 'registers an offense for Sidekiq::Testing.fake! without a block' do
    expect_offense(<<~RUBY)
      Sidekiq::Testing.fake!
      ^^^^^^^^^^^^^^^^^^^^^^ Avoid using Sidekiq::Testing modes without a block. Refer sidekiq_testing_mode_without_block.rb for block usage example
    RUBY
  end

  it 'does not register an offense when Sidekiq::Testing methods are used with do/end block' do
    offenses = inspect_source(<<~RUBY)
      Sidekiq::Testing.disable! do
        Worker.new.perform(args)
      end
    RUBY
    expect(offenses).to be_empty
  end

  it 'does not register an offense when Sidekiq::Testing methods are used with inline block' do
    offenses = inspect_source(<<~RUBY)
      Sidekiq::Testing.disable! { worker.run }
    RUBY
    expect(offenses).to be_empty
  end
end
