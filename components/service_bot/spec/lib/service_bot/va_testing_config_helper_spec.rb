# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::VaTestingConfigHelper, type: :helper do
  let(:test_class) do
    Class.new do
      include ServiceBot::VaTestingConfigHelper

      attr_accessor :testing_mode_being_activated, :testing_group, :config, :params
    end
  end

  let(:instance) { test_class.new }

  before do
    instance.testing_mode_being_activated = testing_mode_being_activated
    instance.testing_group = testing_group
    instance.config = config.with_indifferent_access
    instance.params = params
  end

  let(:testing_mode_being_activated) { false }
  let(:testing_group) { {} }
  let(:config) { {} }
  let(:params) { {} }

  describe '#notification_users' do
    describe 'when users list is empty' do
      context 'when testing_mode_being_activated is true' do
        let(:testing_mode_being_activated) { true }
        let(:testing_group) { { users: [] } }

        it 'returns an empty array from all_users' do
          expect(instance.notification_users).to eq([])
        end
      end

      context 'when testing_mode_being_activated is false' do
        let(:testing_mode_being_activated) { false }
        let(:testing_group) { { users: [] } }
        let(:config) { { testing_group: { users: [] } } }
        let(:params) { { testing_group: { users: [] } } }

        it 'returns an empty array from new_users_list' do
          expect(instance.notification_users).to eq([])
        end
      end

      context 'when testing_group users is nil' do
        let(:testing_mode_being_activated) { true }
        let(:testing_group) { {} }

        it 'returns an empty array' do
          expect(instance.notification_users).to eq([])
        end
      end
    end

    describe 'when users exist' do
      let(:existing_users) { %w[U1 U2 U3] }

      context 'when testing_mode_being_activated is true' do
        let(:testing_mode_being_activated) { true }
        let(:testing_group) { { users: existing_users } }

        it 'returns all users from testing_group' do
          expect(instance.notification_users).to eq(existing_users)
        end
      end

      context 'when testing_mode_being_activated is false' do
        let(:testing_mode_being_activated) { false }

        context 'with new users in params' do
          let(:testing_group) { { users: existing_users } }
          let(:config) { { testing_group: { users: %w[U1] } } }
          let(:params) { { testing_group: { users: existing_users } } }

          it 'returns new users not already present in current_users' do
            expect(instance.notification_users).to eq(%w[U2 U3])
          end
        end

        context 'with no new users (same users in params and config)' do
          let(:testing_group) { { users: existing_users } }
          let(:config) { { testing_group: { users: existing_users } } }
          let(:params) { { testing_group: { users: existing_users } } }

          it 'returns empty array when no new users and current_users exist' do
            expect(instance.notification_users).to eq([])
          end
        end

        context 'when params has no users but testing_group has users' do
          let(:testing_group) { { users: existing_users } }
          let(:config) { { testing_group: { users: %w[U1] } } }
          let(:params) { {} }

          it 'returns empty array when no users in params and current_users exist' do
            expect(instance.notification_users).to eq([])
          end
        end
      end
    end
  end
end
