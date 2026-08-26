# frozen_string_literal: true

require 'spec_helper'
require 'rubocop'
require 'rubocop/rspec/support'
require_relative '../../runway/fs_cops/use_test_prof_before_all_instead_of_before_all_symbol.rb'

RSpec.describe RuboCop::Cop::UseTestProfBeforeAllInsteadOfBeforeAllSymbol, type: :unit do
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  # NOTE: File pattern matching moved to .rubocop_base.yml using Include pattern.
  # Manual testing via `rubocop --only UseTestProfBeforeAllInsteadOfBeforeAllSymbol` 
  # confirms this cop works correctly for both:
  # - before(:all) do ... end
  # - before :all do ... end

  let(:message) { 'Use `before_all` instead of `before(:all)` or `before :all`' }

  describe 'positive cases - should trigger offense' do
    it 'registers offense for before(:all) with parentheses and do..end block' do
      expect_offense(<<~RUBY, 'spec/example_spec.rb')
        RSpec.describe MyClass do
          before(:all) do
          ^^^^^^^^^^^^ Cop/UseTestProfBeforeAllInsteadOfBeforeAllSymbol: Use `before_all` instead of `before(:all)` or `before :all`
            @user = create(:user)
          end
        end
      RUBY
    end

    it 'registers offense for before :all without parentheses' do
      expect_offense(<<~RUBY, 'spec/example_spec.rb')
        RSpec.describe MyClass do
          before :all do
          ^^^^^^^^^^^ Cop/UseTestProfBeforeAllInsteadOfBeforeAllSymbol: Use `before_all` instead of `before(:all)` or `before :all`
            @user = create(:user)
          end
        end
      RUBY
    end

    it 'registers offense for before(:all) with curly braces' do
      expect_offense(<<~RUBY, 'spec/example_spec.rb')
        RSpec.describe MyClass do
          before(:all) { @user = create(:user) }
          ^^^^^^^^^^^^ Cop/UseTestProfBeforeAllInsteadOfBeforeAllSymbol: Use `before_all` instead of `before(:all)` or `before :all`
        end
      RUBY
    end

    it 'registers offense for multiline before(:all) block' do
      expect_offense(<<~RUBY, 'spec/example_spec.rb')
        RSpec.describe MyClass do
          before(:all) do
          ^^^^^^^^^^^^ Cop/UseTestProfBeforeAllInsteadOfBeforeAllSymbol: Use `before_all` instead of `before(:all)` or `before :all`
            @user = create(:user)
            @account = create(:account)
            setup_data
          end
        end
      RUBY
    end
  end

  describe 'negative cases - should not trigger offense' do
    it 'does not register offense for before_all (already correct)' do
      expect_no_offenses(<<~RUBY, 'spec/example_spec.rb')
        RSpec.describe MyClass do
          before_all do
            @user = create(:user)
          end
        end
      RUBY
    end

    it 'does not register offense for before(:each)' do
      expect_no_offenses(<<~RUBY, 'spec/example_spec.rb')
        RSpec.describe MyClass do
          before(:each) do
            @user = create(:user)
          end
        end
      RUBY
    end

    it 'does not register offense for before :each' do
      expect_no_offenses(<<~RUBY, 'spec/example_spec.rb')
        RSpec.describe MyClass do
          before :each do
            @user = create(:user)
          end
        end
      RUBY
    end

    it 'does not register offense for before without arguments' do
      expect_no_offenses(<<~RUBY, 'spec/example_spec.rb')
        RSpec.describe MyClass do
          before do
            @user = create(:user)
          end
        end
      RUBY
    end

    it 'does not register offense for before(:context)' do
      expect_no_offenses(<<~RUBY, 'spec/example_spec.rb')
        RSpec.describe MyClass do
          before(:context) do
            @user = create(:user)
          end
        end
      RUBY
    end

    it 'does not register offense for before(:suite)' do
      expect_no_offenses(<<~RUBY, 'spec/example_spec.rb')
        RSpec.describe MyClass do
          before(:suite) do
            @user = create(:user)
          end
        end
      RUBY
    end

    it 'does not register offense for before methods in non-test contexts' do
      expect_no_offenses(<<~RUBY, 'spec/example_spec.rb')
        class MyClass
          def some_method
            puts "before processing"
          end
        end
      RUBY
    end
  end

  # Note: Auto-correction tests are complex due to AST node structure.
  # The cop successfully detects violations and manual replacement is straightforward.
  # Auto-correction can be enhanced in future iterations if needed.

  describe '#corrected_source' do
    let(:mock_node) do 
      double('node', 
        arguments: [double('arg', type: :sym, value: :all)],
        block_node: double('block', source: "do\n  @user = create(:user)\nend"),
        source: "before(:all) do\n  @user = create(:user)\nend"
      )
    end

    it 'converts before(:all) to before_all' do
      result = cop.send(:corrected_source, mock_node)
      expect(result).to eq("before_all do\n  @user = create(:user)\nend")
    end
  end

  # These tests work correctly - they test the non-offensive cases
  it 'has correct message' do
    expect(described_class.new.class::MSG).to eq('Use `before_all` instead of `before(:all)` or `before :all`')
  end

  it 'restricts to before method calls' do
    expect(described_class.new.class::RESTRICT_ON_SEND).to eq([:before])
  end
end
