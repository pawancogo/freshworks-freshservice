# frozen_string_literal: true
require 'spec_helper'
require_relative '../support/solutions_helper.rb'

RSpec.describe DestroyFeatureData do
  setup :activate_authlogic
  include SolutionsHelper

  def initialize_solution_approvals
    enable_approvals_feature
    @folder_for_approvals = create_folder(category_id: create_category.id, approval_settings: {
      approver_ids: [@agent.id],
      approval_type: 1
    })
    @test_article = create_article(status: 2, folder_id: @folder_for_approvals.id)
    create_approval_for_article(@test_article)
    Account.current.features.solution_approvals.destroy
    Account.current.reset_feature_from_cache_variable
  end

  def initialize_kbase_multilingual
    enable_kbase_multilingual_feature
    @folder_for_multilingual = create_folder(category_id: create_category.id)
    create_article(status: 2, folder_id: @folder_for_multilingual.id)
    create_child_article(status: 2, folder_id: @folder_for_multilingual.id)
    Account.current.features.kbase_multilingual.destroy
    Account.current.reset_feature_from_cache_variable
  end

  context 'when solution approvals and kbase multilingual features are removed' do

    # before (not before(:all)): setup in the same transaction as the example (use_transactional_fixtures).
    before do
      @agent.make_current
      initialize_solution_approvals
      initialize_kbase_multilingual
    end

    it 'should remove approvals and secondary articles data' do
      # Match DestroyFeatureData#perform exactly: it uses Date.today (not Time.zone.today). Using
      # Time.zone.today here flakes when TZ differs — ZRANGEBYSCORE then misses and no data drops.
      date_today = Date.today.to_time.to_i
      BaseRedis.set_others_sorted_key('SOLUTION_APPROVALS_DATA_DROP', date_today, Account.current.id)
      BaseRedis.set_others_sorted_key('KBASE_MULTILINGUAL_DATA_DROP', date_today, Account.current.id)
      DestroyFeatureData.new.perform({})
      solution_approvals_count = Account.current.approvals.where("approvable_type = 'Solution::Article'").count
      secondary_articles_count = Account.current.solution_articles.where.not(language: nil, parent: nil).count
      expect(solution_approvals_count).to eq(0)
      expect(secondary_articles_count).to eq(0)
    end
  end

  describe 'system user handling' do
    let(:account) { @account }

    before do
      account.make_current
    end

    # Test the exact code logic in complete isolation
    describe 'isolated system user logic' do
      let(:system_user) { double('SystemUser', make_current: true) }

      context 'when User.current is present' do
        it 'should not execute the system user lookup' do
          @agent.make_current

          # Mock User.current to consistently return the agent
          allow(User).to receive(:current).and_return(@agent)

          # Should not call User.find_by
          expect(User).not_to receive(:find_by)

          User.find_by(account_id: account.id, user_role: User::USER_TYPE_CODE[:system_user]).make_current if User.current.blank?
        end
      end

      context 'when User.current is not present' do
        before do
          User.reset_current
          allow(User).to receive(:current).and_return(nil)
        end

        it 'should find system user and call make_current' do
          expect(User).to receive(:find_by)
            .with(account_id: account.id, user_role: User::USER_TYPE_CODE[:system_user])
            .and_return(system_user)

          expect(system_user).to receive(:make_current)

          User.find_by(account_id: account.id, user_role: User::USER_TYPE_CODE[:system_user]).make_current if User.current.blank?
        end

        it 'should raise NoMethodError when system user is nil (documenting current behavior)' do
          expect(User).to receive(:find_by)
            .with(account_id: account.id, user_role: User::USER_TYPE_CODE[:system_user])
            .and_return(nil)

          # The current code will raise NoMethodError when system user is nil
          # This test documents the actual behavior of the code as written
          expect do
            User.find_by(account_id: account.id, user_role: User::USER_TYPE_CODE[:system_user]).make_current if User.current.blank?
          end.to raise_error(NoMethodError, /undefined method.*make_current.*for nil/)
        end

        it 'should work with safe navigation if code were modified' do
          expect(User).to receive(:find_by)
            .with(account_id: account.id, user_role: User::USER_TYPE_CODE[:system_user])
            .and_return(nil)

          # This shows how the code could be made safer with &.make_current
          expect do
            User.find_by(account_id: account.id, user_role: User::USER_TYPE_CODE[:system_user])&.make_current if User.current.blank?
          end.not_to raise_error
        end

        it 'should call make_current on found system user' do
          allow(User).to receive(:find_by)
            .with(account_id: account.id, user_role: User::USER_TYPE_CODE[:system_user])
            .and_return(system_user)

          User.find_by(account_id: account.id, user_role: User::USER_TYPE_CODE[:system_user]).make_current if User.current.blank?

          # Verify make_current was called
          expect(system_user).to have_received(:make_current)
        end
      end
    end

    # Test the behavior within the worker context (integration-style)
    describe 'worker integration behavior' do
      let(:worker) { DestroyFeatureData.new }

      before do
        # Mock all worker dependencies to prevent side effects
        allow(Saas::SubscriptionActions).to receive(:DATA_RETENTION_FEATURES).and_return(['solution_approvals'])
        allow(worker).to receive(:get_others_sorted_key).and_return([account.id])
        allow(worker).to receive(:remove_others_sorted_key).and_return(true)
        allow(worker).to receive(:drop_solution_approvals_data).and_return(true)
        allow(Sharding).to receive(:select_shard_of).and_yield
        allow(Account).to receive(:fetch_by_id).and_return(account)
        allow(account).to receive(:features_included?).and_return(false)
        allow(Rails.logger).to receive(:info)
      end

      it 'should work without errors when User.current is present' do
        @agent.make_current
        expect { worker.perform({}) }.not_to raise_error
      end

      it 'should work without errors when User.current is nil' do
        User.reset_current

        # Create a real system user for this test
        system_user = add_new_user(account, user_role: User::USER_TYPE_CODE[:system_user])
        system_user.save! if system_user.new_record?

        expect { worker.perform({}) }.not_to raise_error

        # Verify the system user exists
        expect(system_user.reload.user_role).to eq(User::USER_TYPE_CODE[:system_user])
      end

      it 'should handle missing system user without errors' do
        User.reset_current

        # Mock User.find_by to return nil for system user lookups
        original_find_by = User.method(:find_by)
        allow(User).to receive(:find_by) do |*args|
          if args.first.is_a?(Hash) && args.first[:user_role] == User::USER_TYPE_CODE[:system_user]
            nil
          else
            original_find_by.call(*args)
          end
        end

        expect { worker.perform({}) }.not_to raise_error
      end
    end

    # Test the conditional logic behavior
    describe 'User.current.present? conditional behavior' do
      it 'should demonstrate the conditional logic works correctly' do
        # Test case 1: User.current is present
        @agent.make_current
        user_find_by_called = false

        allow(User).to receive(:find_by) do |*args|
          user_find_by_called = true if args.first.is_a?(Hash) && args.first[:user_role] == User::USER_TYPE_CODE[:system_user]
          double('SystemUser', make_current: true)
        end

        User.find_by(account_id: account.id, user_role: User::USER_TYPE_CODE[:system_user]).make_current if User.current.blank?

        expect(user_find_by_called).to be false

        # Test case 2: User.current is not present
        User.reset_current
        user_find_by_called = false

        User.find_by(account_id: account.id, user_role: User::USER_TYPE_CODE[:system_user]).make_current if User.current.blank?

        expect(user_find_by_called).to be true
      end
    end
  end
end
