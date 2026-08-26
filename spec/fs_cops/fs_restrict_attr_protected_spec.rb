# frozen_string_literal: true
require 'spec_helper'
require 'rubocop'
require 'rubocop/rspec/support'
require_relative '../../runway/fs_cops/fs_restrict_attr_protected.rb'

RSpec.describe RuboCop::Cop::FsRestrictAttrProtected, :config, type: :unit do
  include RuboCop::RSpec::ExpectOffense

  it 'should register an offense when attr_protected is used' do
    expect_offense(<<~RUBY)
      class User < ApplicationRecord
        attr_protected :password
        ^^^^^^^^^^^^^^ Avoid using attr_protected/attr_accessible for mass assignment protection. Use strong parameters in controllers instead.
      end
    RUBY
  end

  it 'should register an offense when attr_accessible is used' do
    expect_offense(<<~RUBY)
      class User < ApplicationRecord
        attr_accessible :name, :email
        ^^^^^^^^^^^^^^^ Avoid using attr_protected/attr_accessible for mass assignment protection. Use strong parameters in controllers instead.
      end
    RUBY
  end

  it 'should register an offense when attr_accessible is used without arguments' do
    expect_offense(<<~RUBY)
      class User < ApplicationRecord
        attr_accessible
        ^^^^^^^^^^^^^^^ Avoid using attr_protected/attr_accessible for mass assignment protection. Use strong parameters in controllers instead.
      end
    RUBY
  end

  it 'should register multiple offenses when both attr_protected and attr_accessible are used' do
    expect_offense(<<~RUBY)
      class User < ApplicationRecord
        attr_protected :password
        ^^^^^^^^^^^^^^ Avoid using attr_protected/attr_accessible for mass assignment protection. Use strong parameters in controllers instead.
        attr_accessible :name
        ^^^^^^^^^^^^^^^ Avoid using attr_protected/attr_accessible for mass assignment protection. Use strong parameters in controllers instead.
      end
    RUBY
  end

  it 'should NOT register an offense when other methods are used' do
    expect_no_offenses(<<~RUBY)
      class User < ApplicationRecord
        validates :name, presence: true
      end
    RUBY
  end
end
