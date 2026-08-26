# frozen_string_literal: true

require 'spec_helper'
require 'rubocop'
require 'rubocop/rspec/support'
require_relative '../../runway/fs_cops/prevent_global_route_drawing'

RSpec.describe Runway::FsCops::PreventGlobalRouteDrawing, :config, type: :unit do
  include RuboCop::RSpec::ExpectOffense

  let(:message_helpkit) { 'Do not use global route drawing (`Helpkit::Application.routes.draw`) in specs. Use `fake_routes` helper instead.' }
  let(:message_rails) { 'Do not use global route drawing (`Rails.application.routes.draw`) in specs. Use `fake_routes` helper instead.' }
  let(:message_ivar) { 'Do not use global route drawing (`@routes.draw`) in specs. Use `fake_routes` helper instead.' }

  context 'when using global route drawing in spec file' do
    it 'registers an offense for Helpkit::Application.routes.draw' do
      expect_offense(<<~RUBY, 'spec/example_spec.rb')
        RSpec.describe 'Something' do
          it 'does something' do
            Helpkit::Application.routes.draw do
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Do not use global route drawing (`Helpkit::Application.routes.draw`) in specs. Use `fake_routes` helper instead.
              mount Engine => '/engine'
            end
          end
        end
      RUBY
    end

    it 'registers an offense for Rails.application.routes.draw' do
      expect_offense(<<~RUBY, 'spec/example_spec.rb')
        RSpec.describe 'Something' do
          it 'does something' do
            Rails.application.routes.draw do
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Do not use global route drawing (`Rails.application.routes.draw`) in specs. Use `fake_routes` helper instead.
              mount Engine => '/engine'
            end
          end
        end
      RUBY
    end

    it 'registers an offense for @routes.draw' do
      expect_offense(<<~RUBY, 'spec/example_spec.rb')
        RSpec.describe 'Something' do
          it 'does something' do
            @routes.draw do
            ^^^^^^^^^^^^ Do not use global route drawing (`@routes.draw`) in specs. Use `fake_routes` helper instead.
              mount Engine => '/engine'
            end
          end
        end
      RUBY
    end
  end

  context 'when using global route drawing in non-spec file' do
    it 'does not register an offense' do
      expect_no_offenses(<<~RUBY, 'app/models/user.rb')
        class User
          def setup_routes
            Rails.application.routes.draw do
              mount Engine => '/engine'
            end
          end
        end
      RUBY
    end
  end

  context 'when using fake_routes helper' do
    it 'does not register an offense' do
      expect_no_offenses(<<~RUBY, 'spec/example_spec.rb')
        RSpec.describe 'Something' do
          it 'does something' do
            fake_routes do
              mount Engine => '/engine'
            end
          end
        end
      RUBY
    end
  end
end
