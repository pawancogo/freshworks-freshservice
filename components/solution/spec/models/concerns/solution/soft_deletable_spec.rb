# frozen_string_literal: true

require 'spec_helper'
require 'sidekiq/testing'

RSpec.describe Solution::SoftDeletable, type: :model do
  include SolutionsHelper

  let(:visibility_anyone) { Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone] }
  let(:status_published) { Solution::Constants::STATUS_KEYS_BY_TOKEN[:published].to_s }
  let(:art_type_permanent) { Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent].to_s }
  let(:child_article_language) { 'fr' }
  let(:nonexistent_record_id) { -1 }

  before_all do
    @account.make_current
    @agent.make_current
    visibility = Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone]
    @sd_category = create_category(
      name: Faker::Lorem.sentence(word_count: 3),
      description: Faker::Lorem.sentence(word_count: 3),
      is_default: false
    )
    @sd_folder = create_folder(
      name: Faker::Lorem.sentence(word_count: 3),
      description: Faker::Lorem.sentence(word_count: 3),
      visibility: visibility,
      category_id: @sd_category.id
    )
  end

  before do
    @account.make_current
    @agent.make_current
  end

  let(:article) do
    create_article(
      title: Faker::Lorem.sentence(word_count: 3),
      description: Faker::Lorem.sentence(word_count: 3),
      folder_id: @sd_folder.id,
      user_id: @agent.id,
      status: status_published,
      art_type: art_type_permanent
    )
  end

  # Test using Solution::Article as the including model
  describe '#soft_delete!' do
    before { Sidekiq::Worker.clear_all }

    it 'marks the record as deleted', testId: '61803638' do
      article.soft_delete!(@agent)
      expect(article.reload.deleted).to be true
    end

    context 'when record is already deleted' do
      before do
        article.soft_delete!(@agent)
        @article_deleted = @account.solution_articles.only_deleted.find_by(id: article.id)
      end

      it 'raises error on double soft delete', testId: '61803637' do
        expect { @article_deleted.soft_delete!(@agent) }.to raise_error(StandardError, /already in deleted state/)
      end
    end

    it 'returns true on successful soft delete' do
      expect(article.soft_delete!(@agent)).to be true
    end
  end

  describe 'scopes' do
    before { article.soft_delete!(@agent) }

    it 'default scope excludes soft-deleted records', testId: '61803628' do
      expect(@account.solution_articles.find_by(id: article.id)).to be_nil
    end

    it 'only_deleted returns only soft-deleted records', testId: '61803628' do
      expect(@account.solution_articles.only_deleted.find_by(id: article.id)).to be_present
    end

    it 'with_deleted returns all records including soft-deleted', testId: '61803628' do
      expect(@account.solution_articles.with_deleted.find_by(id: article.id)).to be_present
    end
  end

  describe '#restore!' do
    context 'when soft delete feature is enabled' do
      before { @account.enable_er_solution_soft_delete! }
      after { @account.clear_er_solution_soft_delete! }

      context 'when record is soft-deleted' do
        before do
          article.soft_delete!(@agent)
          @deleted_article = @account.solution_articles.only_deleted.find_by(id: article.id)
        end

        it 'restores the record and makes it visible in default scope', testId: '61803530' do
          @deleted_article.restore!
          expect(@account.solution_articles.find_by(id: article.id)).to be_present
        end
      end

      context 'when record is not deleted' do
        it 'raises error', testId: '61803620' do
          expect { article.restore! }.to raise_error(StandardError, /not in deleted state/)
        end
      end
    end

    context 'when soft delete feature is disabled' do
      before do
        @account.clear_er_solution_soft_delete!
        article.soft_delete!(@agent)
        @deleted_article = @account.solution_articles.only_deleted.find_by(id: article.id)
      end

      it 'raises error when restore is attempted', testId: '61803635' do
        expect { @deleted_article.restore! }.to raise_error(StandardError, /not enabled/)
      end
    end
  end

  describe '#permanent_delete!' do
    context 'when record is soft-deleted' do
      before do
        article.soft_delete!(@agent)
        @deleted_article = @account.solution_articles.only_deleted.find_by(id: article.id)
      end

      it 'permanently deletes the record', testId: '61803623' do
        @deleted_article.permanent_delete!
        expect(@account.solution_articles.with_deleted.find_by(id: article.id)).to be_nil
      end
    end

    context 'when record is not in deleted state' do
      it 'raises error', testId: '61803627' do
        expect { article.permanent_delete! }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end
  end

  describe '#soft_delete_enabled?' do
    context 'when feature is enabled' do
      before { @account.enable_er_solution_soft_delete! }
      after { @account.clear_er_solution_soft_delete! }

      # Classification: Medium | Type: Happy Path | Scenario: returns true when ERM feature is enabled
      # Impact: validates feature flag check returns correct boolean for enabled state
      it 'returns true' do
        expect(article.soft_delete_enabled?).to be true
      end
    end

    context 'when feature is not enabled' do
      before { @account.clear_er_solution_soft_delete! }

      # Classification: Medium | Type: Edge Case | Scenario: returns false when ERM feature is disabled
      # Impact: validates feature flag check returns correct boolean for disabled state
      it 'returns false' do
        expect(article.soft_delete_enabled?).to be false
      end
    end
  end

  describe 'rollback behavior' do
    before { @account.enable_er_solution_soft_delete! }
    after { @account.clear_er_solution_soft_delete! }

    # Jobs are enqueued immediately; worker checks record state before processing.
    # On rollback, records stay in old state so worker retries then discards.
    context 'restore! when transaction rolls back' do
      before do
        @cat = create_category(name: unique_solution_category_name('sol_soft_deletable'), description: Faker::Lorem.sentence(word_count: 3), is_default: false)
        create_folder(name: Faker::Lorem.sentence(word_count: 2), description: Faker::Lorem.sentence(word_count: 3), visibility: visibility_anyone, category_id: @cat.id)
        @cat.soft_delete!(@agent)
        @deleted_cat = @account.solution_categories.only_deleted.find_by(id: @cat.id)
        allow(@deleted_cat).to receive(:save!).and_raise(ActiveRecord::Rollback)
      end

      it 'leaves category deleted when transaction rolls back via ActiveRecord::Rollback' do
        @deleted_cat.restore!
        expect(@account.solution_categories.only_deleted.find_by(id: @cat.id)).to be_present # rollback left category deleted
      end
    end

    context 'soft_delete! when transaction rolls back' do
      before do
        @cat = create_category(name: unique_solution_category_name('sol_soft_deletable'), description: Faker::Lorem.sentence(word_count: 3), is_default: false)
        create_folder(name: Faker::Lorem.sentence(word_count: 2), description: Faker::Lorem.sentence(word_count: 3), visibility: visibility_anyone, category_id: @cat.id)
        allow(@cat).to receive(:save!).and_raise(ActiveRecord::Rollback)
      end

      it 'leaves category not deleted when transaction rolls back via ActiveRecord::Rollback' do
        @cat.soft_delete!(@agent) # Rollback is swallowed by transaction, returns true
        expect(@cat.reload.deleted).to be false # rollback left category not deleted
      end
    end
  end

  describe '#restore! with cascade: false' do
    before do
      @account.enable_er_solution_soft_delete!
      article.soft_delete!(@agent)
      @deleted_article = @account.solution_articles.only_deleted.find_by(id: article.id)
    end
    after { @account.clear_er_solution_soft_delete! }

    it 'restores without cascading to children' do
      @deleted_article.restore!(cascade: false)
      expect(@account.solution_articles.find_by(id: @deleted_article.id)).to be_present
    end
  end

  # Classification: Medium | Type: Edge Case | Scenario: soft_delete! skips cascade when model lacks cascade_soft_delete
  # Impact: validates respond_to?(:cascade_soft_delete) false branch in soft_delete!
  describe '#soft_delete! without cascade methods' do
    before do
      allow(article).to receive(:respond_to?).and_call_original
      allow(article).to receive(:respond_to?).with(:cascade_soft_delete, true).and_return(false)
    end

    it 'succeeds when model does not respond to cascade_soft_delete' do
      article.soft_delete!(@agent)
      expect(article.reload.deleted).to be true
    end
  end

  # Classification: Medium | Type: Edge Case | Scenario: permanent_delete! skips cascade when model lacks cascade_permanent_delete
  # Impact: validates respond_to?(:cascade_permanent_delete) false branch in permanent_delete!
  describe '#permanent_delete! without cascade methods' do
    before do
      article.soft_delete!(@agent)
      @deleted_art = @account.solution_articles.only_deleted.find_by(id: article.id)
      allow(@deleted_art).to receive(:respond_to?).and_call_original
      allow(@deleted_art).to receive(:respond_to?).with(:cascade_permanent_delete, true).and_return(false)
    end

    it 'succeeds when model does not respond to cascade_permanent_delete' do
      @deleted_art.permanent_delete!
      expect(@account.solution_articles.with_deleted.find_by(id: article.id)).to be_nil
    end
  end

  describe '#soft_delete_enabled? when Account.current is nil' do
    before do
      article # Force creation before clearing Account.current
      @saved_account = Account.current
      Account.reset_current
    end

    after { @saved_account&.make_current }

    # Classification: Medium | Type: Edge Case | Scenario: soft_delete_enabled? returns falsey when Account.current is nil
    # Impact: validates Account.current&. safe navigation else branch
    it 'returns falsey' do
      expect(article.soft_delete_enabled?).to be_falsey
    end
  end

  describe '#resolve_deleted_by_id' do
    context 'when user_or_id is nil' do
      before { @agent.make_current }

      it 'returns User.current&.id' do
        expect(article.send(:resolve_deleted_by_id, nil)).to eq(@agent.id)
      end
    end

    context 'when object does not respond to :id' do
      before do
        @agent.make_current
        @non_id_object = Faker::Lorem.word
      end

      it 'falls back to User.current&.id' do
        expect(article.send(:resolve_deleted_by_id, @non_id_object)).to eq(@agent.id)
      end
    end

    context 'when user_or_id is an Integer' do
      before { @user_id = Faker::Number.between(from: 1, to: 999) }

      it 'returns integer as-is' do
        expect(article.send(:resolve_deleted_by_id, @user_id)).to eq(@user_id)
      end
    end

    context 'when user_or_id is Hash with nested user hash (string keys)' do
      before { @user_id = Faker::Number.between(from: 1, to: 999) }

      it 'extracts id from nested user hash' do
        expect(article.send(:resolve_deleted_by_id, { 'user' => { 'id' => @user_id } })).to eq(@user_id)
      end
    end

    context 'when user_or_id is Hash with nested user hash (symbol keys)' do
      before { @user_id = Faker::Number.between(from: 1, to: 999) }

      it 'extracts id from nested user hash' do
        expect(article.send(:resolve_deleted_by_id, { user: { id: @user_id } })).to eq(@user_id)
      end
    end

    context 'when user_or_id is Hash with nested user object' do
      before do
        @user_id = Faker::Number.between(from: 1, to: 999)
        @user_obj = double('User', id: @user_id)
      end

      it 'extracts id from nested user object responding to :id' do
        expect(article.send(:resolve_deleted_by_id, { 'user' => @user_obj })).to eq(@user_id)
      end
    end

    context 'when user_or_id is Hash with top-level id (nested user absent)' do
      before do
        @id_str_keys = Faker::Number.between(from: 1, to: 999)
        @id_sym_keys = Faker::Number.between(from: 1, to: 999)
      end

      it 'returns id from string key' do
        expect(article.send(:resolve_deleted_by_id, { 'id' => @id_str_keys })).to eq(@id_str_keys)
      end

      it 'returns id from symbol key' do
        expect(article.send(:resolve_deleted_by_id, { id: @id_sym_keys })).to eq(@id_sym_keys)
      end
    end

    context 'when user_or_id is object responding to :id' do
      before do
        @user_id = Faker::Number.between(from: 1, to: 999)
        @user_double = double('User', id: @user_id)
      end

      it 'returns id from User-like object' do
        expect(article.send(:resolve_deleted_by_id, @user_double)).to eq(@user_id)
      end
    end
  end

  describe '#build_update_all_batch_base_args' do
    it 'omits expected_state_check when expected_deleted is nil' do
      base_args = article.send(:build_update_all_batch_base_args, 'Solution::Article', 'push_to_central_v2', nil, scope: :only_deleted)
      expect(base_args).not_to have_key(:expected_state_check)
    end

    it 'includes :includes when provided' do
      base_args = article.send(:build_update_all_batch_base_args, 'Solution::Article', 'push_to_central_v2', nil, includes: [:folder], scope: :only_deleted, expected_deleted: true)
      expect(base_args[:includes]).to eq([:folder])
    end

    it 'includes :batch_size when provided' do
      base_args = article.send(:build_update_all_batch_base_args, 'Solution::Article', 'push_to_central_v2', nil, batch_size: 100, scope: :only_deleted, expected_deleted: true)
      expect(base_args[:batch_size]).to eq(100)
    end
  end

  describe '#fetch_deleted_object' do
    context 'when record exists and is soft-deleted' do
      before do
        article.soft_delete!(@agent)
        @deleted_article = @account.solution_articles.only_deleted.find_by(id: article.id)
        @options = { central_properties: { id: article.id }, account_id: @account.id }
      end

      it 'finds the record by id and account_id' do
        result = @deleted_article.fetch_deleted_object(@options)
        expect(result).to be_present
        expect(result.id).to eq(article.id)
      end
    end

    context 'when record does not exist' do
      before { @options = { central_properties: { id: nonexistent_record_id }, account_id: @account.id } }

      it 'returns nil' do
        result = article.fetch_deleted_object(@options)
        expect(result).to be_nil
      end
    end
  end

  # Article deleted_at/deleted_by accessors tested in spec/models/solution/article_spec.rb
  describe '#deleted_at and #deleted_by accessors' do
    context 'on Solution::Folder' do
      context 'when folder is soft-deleted' do
        before do
          @folder = create_folder(name: Faker::Lorem.sentence(word_count: 3),
                                  description: Faker::Lorem.sentence(word_count: 3),
                                  visibility: visibility_anyone, category_id: @sd_category.id)
          @folder.soft_delete!(@agent)
          @deleted_folder = @account.folders.only_deleted.find_by(id: @folder.id)
        end

        it 'returns updated_at as deleted_at' do
          expect(@deleted_folder.send(:deleted_at)).to eq(@deleted_folder.updated_at)
        end

        it 'returns deleted_by from additional_data' do
          expect(@deleted_folder.send(:deleted_by)).to be_present
        end
      end

      context 'when folder is not deleted' do
        before do
          @folder = create_folder(name: Faker::Lorem.sentence(word_count: 3),
                                  description: Faker::Lorem.sentence(word_count: 3),
                                  visibility: visibility_anyone, category_id: @sd_category.id)
        end

        it 'returns nil for deleted_at' do
          expect(@folder.send(:deleted_at)).to be_nil
        end
      end
    end

    context 'on Solution::Category' do
      context 'when category is soft-deleted' do
        before do
          @cat = create_category(name: Faker::Lorem.sentence(word_count: 3),
                                 description: Faker::Lorem.sentence(word_count: 3),
                                 is_default: false)
          @cat.soft_delete!(@agent)
          @deleted_cat = @account.solution_categories.only_deleted.find_by(id: @cat.id)
        end

        it 'returns updated_at as deleted_at' do
          expect(@deleted_cat.send(:deleted_at)).to eq(@deleted_cat.updated_at)
        end
      end

      context 'when category is not deleted' do
        it 'returns nil for deleted_at' do
          expect(@sd_category.send(:deleted_at)).to be_nil
        end
      end
    end
  end

  describe 'cascade restore' do
    before { @account.enable_er_solution_soft_delete! }
    after { @account.clear_er_solution_soft_delete! }

    # restore_parent_article_chain_if_present tested in spec/models/solution/article_spec.rb

    context 'restore_parent_folder_chain' do
      before { allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true) }

      context 'when child folder has a parent' do
        before do
          @parent_folder = create_folder(
            name: Faker::Lorem.sentence(word_count: 3),
            description: Faker::Lorem.sentence(word_count: 3),
            visibility: visibility_anyone,
            category_id: @sd_category.id
          )
          @child_folder = create_folder(
            name: Faker::Lorem.sentence(word_count: 3),
            description: Faker::Lorem.sentence(word_count: 3),
            visibility: visibility_anyone,
            category_id: @sd_category.id,
            parent_folder_id: @parent_folder.id
          )
          @child_folder.reload
          @parent_folder.update_column(:deleted, true)
        end

        it 'restores deleted parent folder via restore_parent_folder_chain' do
          expect(@child_folder.ancestry).to eq(@parent_folder.id.to_s)
          expect(@account.folders.find_by(id: @parent_folder.id)).to be_nil
          expect(@account.folders.with_deleted.find_by(id: @parent_folder.id)).to be_present
          @child_folder.send(:restore_parent_folder_chain)
          restored = @account.folders.find_by(id: @parent_folder.id)
          expect(restored).to be_present
          expect(restored.deleted).to be false
        end
      end

      context 'when folder has no ancestry' do
        before do
          @folder = create_folder(
            name: Faker::Lorem.sentence(word_count: 3),
            description: Faker::Lorem.sentence(word_count: 3),
            visibility: visibility_anyone,
            category_id: @sd_category.id
          )
        end

        it 'returns early without error' do
          expect(@folder.ancestry).to be_blank
          expect { @folder.send(:restore_parent_folder_chain) }.not_to raise_error
        end
      end
    end
  end

  describe 'cascade_permanent_delete and cascade_restore (root/parent only)' do
    before { @account.enable_er_solution_soft_delete! }
    after { @account.clear_er_solution_soft_delete! }

    context 'Category: only root folders are processed' do
      before do
        allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
      end

      context 'permanent_delete!' do
        before do
          allow(SidekiqWorker).to receive(:enqueue).and_wrap_original do |original, worker_class, *rest|
            if worker_class == Solution::SoftDeletable::UpdateAllBatchPerform
              Solution::SoftDeletable::UpdateAllBatchPerform.new.perform((rest[0] || {}).deep_symbolize_keys)
              'dummy-jid'
            elsif worker_class == UpdateAllBatchPerform
              UpdateAllBatchPerform.new.perform((rest[0] || {}).deep_symbolize_keys)
              'dummy-jid'
            else
              original.call(worker_class, *rest)
            end
          end
          @cat = create_category(name: unique_solution_category_name('sol_soft_deletable'), description: Faker::Lorem.sentence(word_count: 3), is_default: false)
          @root_folder = create_folder(name: Faker::Lorem.word, description: Faker::Lorem.sentence(word_count: 1), visibility: visibility_anyone, category_id: @cat.id)
          @child_folder = create_folder(name: Faker::Lorem.word, description: Faker::Lorem.sentence(word_count: 1), visibility: visibility_anyone, category_id: @cat.id, parent_folder_id: @root_folder.id)
          @child_folder.reload
          @cat.soft_delete!(@agent)
          @deleted_cat = @account.solution_categories.only_deleted.find_by(id: @cat.id)
        end

        it 'succeeds and removes root and child folders without double-processing' do
          expect(@deleted_cat).to be_present
          expect { @deleted_cat.permanent_delete! }.not_to raise_error
          expect(@account.folders.with_deleted.find_by(id: @root_folder.id)).to be_nil
          expect(@account.folders.with_deleted.find_by(id: @child_folder.id)).to be_nil
        end
      end

      context 'restore!' do
        before do
          @cat = create_category(name: unique_solution_category_name('sol_soft_deletable'), description: Faker::Lorem.sentence(word_count: 3), is_default: false)
          @root_folder = create_folder(name: Faker::Lorem.word, description: Faker::Lorem.sentence(word_count: 1), visibility: visibility_anyone, category_id: @cat.id)
          @child_folder = create_folder(name: Faker::Lorem.word, description: Faker::Lorem.sentence(word_count: 1), visibility: visibility_anyone, category_id: @cat.id, parent_folder_id: @root_folder.id)
          @child_folder.reload
          @cat.soft_delete!(@agent)
          @deleted_cat = @account.solution_categories.only_deleted.find_by(id: @cat.id)
        end

        it 'succeeds and restores root and child folders without double-processing' do
          expect { @deleted_cat.restore! }.not_to raise_error
          expect(@account.folders.find_by(id: @root_folder.id)).to be_present
          expect(@account.folders.find_by(id: @child_folder.id)).to be_present
        end
      end
    end

    context 'Folder: only parent articles are processed' do
      context 'permanent_delete!' do
        before do
          allow(SidekiqWorker).to receive(:enqueue).and_wrap_original do |original, worker_class, *rest|
            if worker_class == Solution::SoftDeletable::UpdateAllBatchPerform
              Solution::SoftDeletable::UpdateAllBatchPerform.new.perform((rest[0] || {}).deep_symbolize_keys)
              'dummy-jid'
            elsif worker_class == UpdateAllBatchPerform
              UpdateAllBatchPerform.new.perform((rest[0] || {}).deep_symbolize_keys)
              'dummy-jid'
            else
              original.call(worker_class, *rest)
            end
          end
          add_supported_languages
          @cat = create_category(name: unique_solution_category_name('sol_soft_deletable'), description: Faker::Lorem.sentence(word_count: 3), is_default: false)
          @folder = create_folder(name: Faker::Lorem.sentence(word_count: 2), description: Faker::Lorem.sentence(word_count: 1), visibility: visibility_anyone, category_id: @cat.id)
          @parent_art = create_article(title: Faker::Lorem.sentence(word_count: 1), description: Faker::Lorem.sentence(word_count: 1), folder_id: @folder.id, user_id: @agent.id, status: status_published, art_type: art_type_permanent)
          @child_art = create_article(title: Faker::Lorem.sentence(word_count: 1), description: Faker::Lorem.sentence(word_count: 1), folder_id: @folder.id, user_id: @agent.id, status: status_published, art_type: art_type_permanent, parent_id: @parent_art.id, language: child_article_language)
          @folder.soft_delete!(@agent)
          @deleted_folder = @account.folders.only_deleted.find_by(id: @folder.id)
        end

        after { remove_supported_languages }

        it 'succeeds and removes parent and child articles without double-processing' do
          expect(@deleted_folder).to be_present
          Sidekiq::Testing.inline! do
            expect { @deleted_folder.permanent_delete! }.not_to raise_error
          end
          expect(@account.solution_articles.with_deleted.find_by(id: @parent_art.id)).to be_nil
          expect(@account.solution_articles.with_deleted.find_by(id: @child_art.id)).to be_nil
        end
      end

      context 'restore!' do
        before do
          add_supported_languages
          @cat = create_category(name: unique_solution_category_name('sol_soft_deletable'), description: Faker::Lorem.sentence(word_count: 3), is_default: false)
          @folder = create_folder(name: Faker::Lorem.sentence(word_count: 2), description: Faker::Lorem.sentence(word_count: 1), visibility: visibility_anyone, category_id: @cat.id)
          @parent_art = create_article(title: Faker::Lorem.sentence(word_count: 1), description: Faker::Lorem.sentence(word_count: 1), folder_id: @folder.id, user_id: @agent.id, status: status_published, art_type: art_type_permanent)
          @child_art = create_article(title: Faker::Lorem.sentence(word_count: 1), description: Faker::Lorem.sentence(word_count: 1), folder_id: @folder.id, user_id: @agent.id, status: status_published, art_type: art_type_permanent, parent_id: @parent_art.id, language: child_article_language)
          @folder.soft_delete!(@agent)
          @deleted_folder = @account.folders.only_deleted.find_by(id: @folder.id)
        end

        after { remove_supported_languages }

        it 'succeeds and restores parent and child articles without double-processing' do
          expect { @deleted_folder.restore! }.not_to raise_error
          expect(@account.solution_articles.find_by(id: @parent_art.id)).to be_present
          expect(@account.solution_articles.find_by(id: @child_art.id)).to be_present
        end
      end
    end
  end

  describe 'Solution::SoftDeletable::UpdateAllBatchPerform arguments and logic checks' do
    before { @account.enable_er_solution_soft_delete! }
    after { @account.clear_er_solution_soft_delete! }

    let(:worker) { Solution::SoftDeletable::UpdateAllBatchPerform.new }

    def stub_update_all_batch_exec
      allow_any_instance_of(UpdateAllBatchPerform).to receive(:exec_private_method)
      allow_any_instance_of(UpdateAllBatchPerform).to receive(:exec_public_method)
    end

    context 'process_expected_state_check' do
      context 'when expected_state_check is not in args' do
        before do
          article.soft_delete!(@agent)
          @args = { klass_name: 'Solution::Article', ids: [article.id], exec_method_name: 'push_to_central_v2', scope: :only_deleted, account_id: @account.id }
          stub_update_all_batch_exec
        end

        it 'proceeds' do
          worker.perform(@args)
        end
      end

      context 'when expected_state_check is blank (empty hash)' do
        before do
          article.soft_delete!(@agent)
          @args = { klass_name: 'Solution::Article', ids: [article.id], exec_method_name: 'push_to_central_v2', scope: :only_deleted, expected_state_check: {}, account_id: @account.id }
          stub_update_all_batch_exec
        end

        it 'proceeds without state check' do
          worker.perform(@args)
        end
      end

      context 'when expected_state_check has only column key (missing value)' do
        before do
          article.soft_delete!(@agent)
          @args = { klass_name: 'Solution::Article', ids: [article.id], exec_method_name: 'push_to_central_v2', scope: :only_deleted, expected_state_check: { column: 'deleted' }, account_id: @account.id }
          allow(Rails.logger).to receive(:info).and_call_original
          stub_update_all_batch_exec
        end

        it 'logs and proceeds without state check' do
          worker.perform(@args)
          expect(Rails.logger).to have_received(:info).with(/expected_state_check must have both :column and :value keys/)
        end
      end

      context 'when expected_state_check has only value key (missing column)' do
        before do
          article.soft_delete!(@agent)
          @args = { klass_name: 'Solution::Article', ids: [article.id], exec_method_name: 'push_to_central_v2', scope: :only_deleted, expected_state_check: { value: true }, account_id: @account.id }
          allow(Rails.logger).to receive(:info).and_call_original
          stub_update_all_batch_exec
        end

        it 'logs and proceeds without state check' do
          worker.perform(@args)
          expect(Rails.logger).to have_received(:info).with(/expected_state_check must have both :column and :value keys/)
        end
      end

      context 'when expected_state_check has both keys (with_indifferent_access path)' do
        before do
          article.soft_delete!(@agent)
          @args = { klass_name: 'Solution::Article', ids: [article.id], scope: :only_deleted, expected_state_check: { 'column' => 'deleted', 'value' => true }, account_id: @account.id }
        end

        it 'returns true when sample matches' do
          expect(worker.send(:sample_record_in_expected_state?, @args, @args[:expected_state_check])).to be true
        end
      end

      context 'when expected_state_check does not respond to with_indifferent_access' do
        before do
          article.soft_delete!(@agent)
          @expected_state_check = { column: 'deleted', value: true }
          allow(@expected_state_check).to receive(:respond_to?).and_call_original
          allow(@expected_state_check).to receive(:respond_to?).with(:with_indifferent_access).and_return(false)
          @args = { klass_name: 'Solution::Article', ids: [article.id], exec_method_name: 'push_to_central_v2', scope: :only_deleted, expected_state_check: @expected_state_check, account_id: @account.id }
          stub_update_all_batch_exec
        end

        it 'proceeds using expected_state_check as-is' do
          worker.perform(@args)
        end
      end

      context 'when records are in expected state (soft-deleted)' do
        before do
          article.soft_delete!(@agent)
          @args = { klass_name: 'Solution::Article', ids: [article.id], exec_method_name: 'push_to_central_v2', scope: :only_deleted, expected_state_check: { column: 'deleted', value: true }, account_id: @account.id }
          stub_update_all_batch_exec
        end

        it 'proceeds' do
          worker.perform(@args)
        end
      end

      context 'when records are in expected state (restored)' do
        before do
          article.soft_delete!(@agent)
          @account.solution_articles.only_deleted.find_by(id: article.id).restore!
          @args = { klass_name: 'Solution::Article', ids: [article.id], exec_method_name: 'push_to_central_v2', expected_state_check: { column: 'deleted', value: false }, account_id: @account.id }
          stub_update_all_batch_exec
        end

        it 'proceeds' do
          worker.perform(@args)
        end
      end

      context 'when records not in expected state' do
        before do
          @args = { klass_name: 'Solution::Article', ids: [article.id], exec_method_name: 'push_to_central_v2', scope: :only_deleted, expected_state_check: { column: 'deleted', value: true }, account_id: @account.id }
        end

        it 'raises ExpectedStateNotReachedError so Sidekiq retries' do
          expect { worker.perform(@args) }.to raise_error(Solution::SoftDeletable::ExpectedStateNotReachedError)
        end
      end
    end

    context 'sample_record_in_expected_state?' do
      context 'when klass has no column from expected_state_check' do
        before do
          allow(Solution::Article).to receive(:column_names).and_return(%w[id title])
          @args = { klass_name: 'Solution::Article', ids: [article.id] }
          @expected_state_check = { column: 'deleted', value: true }
        end

        it 'returns true' do
          expect(worker.send(:sample_record_in_expected_state?, @args, @expected_state_check)).to be true
        end
      end

      context 'when ids are blank' do
        before do
          @args = { klass_name: 'Solution::Article', ids: [] }
          @expected_state_check = { column: 'deleted', value: true }
        end

        it 'returns true' do
          expect(worker.send(:sample_record_in_expected_state?, @args, @expected_state_check)).to be true
        end
      end

      context 'when record does not exist in scope' do
        before do
          @args = { klass_name: 'Solution::Article', ids: [nonexistent_record_id], scope: :only_deleted, account_id: @account.id }
          @expected_state_check = { column: 'deleted', value: true }
        end

        it 'returns false' do
          expect(worker.send(:sample_record_in_expected_state?, @args, @expected_state_check)).to be false
        end
      end

      context 'when record exists and column matches expected value (deleted=true)' do
        before do
          article.soft_delete!(@agent)
          @args = { klass_name: 'Solution::Article', ids: [article.id], scope: :only_deleted, account_id: @account.id }
          @expected_state_check = { column: 'deleted', value: true }
        end

        it 'returns true' do
          expect(worker.send(:sample_record_in_expected_state?, @args, @expected_state_check)).to be true
        end
      end

      context 'when record exists and column matches expected value (deleted=false)' do
        before do
          @args = { klass_name: 'Solution::Article', ids: [article.id], account_id: @account.id }
          @expected_state_check = { column: 'deleted', value: false }
        end

        it 'returns true' do
          expect(worker.send(:sample_record_in_expected_state?, @args, @expected_state_check)).to be true
        end
      end

      context 'when record exists but column mismatches expected value' do
        before do
          @args = { klass_name: 'Solution::Article', ids: [article.id], scope: :only_deleted, account_id: @account.id }
          @expected_state_check = { column: 'deleted', value: true }
        end

        it 'returns false' do
          expect(worker.send(:sample_record_in_expected_state?, @args, @expected_state_check)).to be false
        end
      end

      context 'when expected_value is nil' do
        before do
          @args = { klass_name: 'Solution::Article', ids: [article.id], account_id: @account.id }
          @expected_state_check = { column: 'deleted', value: nil }
        end

        it 'returns true when actual_value is nil (record not in scope)' do
          # Article is not deleted; with scope :only_deleted, pick returns nil
          @args[:scope] = :only_deleted
          expect(worker.send(:sample_record_in_expected_state?, @args, @expected_state_check)).to be true
        end

        it 'returns false when actual_value is not nil' do
          article.soft_delete!(@agent)
          @args[:scope] = :only_deleted
          expect(worker.send(:sample_record_in_expected_state?, @args, @expected_state_check)).to be false
        end
      end

      context 'when Account.current is nil and args[:account_id] is present' do
        before do
          article.soft_delete!(@agent)
          @args = { klass_name: 'Solution::Article', ids: [article.id], account_id: @account.id, scope: :only_deleted }
          @expected_state_check = { column: 'deleted', value: true }
          @saved_account = Account.current
          Account.reset_current
        end
        after { @saved_account&.make_current }

        it 'returns false (relies on middleware to set Account.current; args[:account_id] is moved to msg)' do
          expect(Account.current).to be_nil
          expect(worker.send(:sample_record_in_expected_state?, @args, @expected_state_check)).to be false
        end
      end

      context 'when Account.current is nil and args[:account_id] is absent' do
        before do
          article.soft_delete!(@agent)
          @args = { klass_name: 'Solution::Article', ids: [article.id], scope: :only_deleted }
          @expected_state_check = { column: 'deleted', value: true }
          @saved_account = Account.current
          Account.reset_current
        end
        after { @saved_account&.make_current }

        it 'returns false' do
          expect(Account.current).to be_nil
          expect(worker.send(:sample_record_in_expected_state?, @args, @expected_state_check)).to be false
        end
      end
    end

    context 'build_relation' do
      it 'returns exec_class when scope_val is blank' do
        expect(worker.send(:build_relation, Solution::Article, nil)).to eq(Solution::Article)
        expect(worker.send(:build_relation, Solution::Article, '')).to eq(Solution::Article)
      end

      it 'returns exec_class when exec_class does not respond to scope_val' do
        expect(worker.send(:build_relation, Solution::Article, :nonexistent_scope)).to eq(Solution::Article)
      end

      it 'returns relation when exec_class responds to scope_val and returns ActiveRecord::Relation' do
        result = worker.send(:build_relation, Solution::Article, :only_deleted)
        expect(result).to be_a(ActiveRecord::Relation)
        expect(result.model).to eq(Solution::Article)
      end

      it 'returns exec_class when scope returns non-Relation' do
        allow(Solution::Article).to receive(:only_deleted).and_return([])
        expect(worker.send(:build_relation, Solution::Article, :only_deleted)).to eq(Solution::Article)
      end
    end

    context 'when Account.current is nil' do
      before do
        article.soft_delete!(@agent)
        @saved_account = Account.current
        Account.reset_current
      end
      after { @saved_account&.make_current }

      context 'when account_id is in args (middleware would set Account.current before perform)' do
        before do
          @args = {
            klass_name: 'Solution::Article',
            ids: [article.id],
            exec_method_name: 'push_to_central_v2',
            scope: :only_deleted,
            expected_state_check: { column: 'deleted', value: true },
            account_id: @account.id
          }
          stub_update_all_batch_exec
          # Simulate middleware: set Account.current before perform (in real flow, belongs_to_account does this)
          Sharding.select_shard_of(@account.id) { @account.make_current }
        end

        it 'proceeds when Account.current is set by middleware' do
          expect_any_instance_of(UpdateAllBatchPerform).to receive(:exec_private_method)
          worker.perform(@args)
        end
      end

      context 'when account_id is absent in args and expected_state_check fails' do
        before do
          @args = {
            klass_name: 'Solution::Article',
            ids: [article.id],
            exec_method_name: 'push_to_central_v2',
            scope: :only_deleted,
            expected_state_check: { column: 'deleted', value: true }
          }
        end

        it 'raises ExpectedStateNotReachedError (sample_record returns false without acct_id)' do
          expect(Account.current).to be_nil
          expect { worker.perform(@args) }.to raise_error(Solution::SoftDeletable::ExpectedStateNotReachedError)
        end
      end

      context 'when account_id is absent and expected_state_check is absent' do
        before do
          @args = {
            klass_name: 'Solution::Article',
            ids: [article.id],
            exec_method_name: 'push_to_central_v2',
            scope: :only_deleted
          }
          stub_update_all_batch_exec
        end

        it 'returns early at UpdateAllBatchPerform acct_id check (no batch processing)' do
          expect_any_instance_of(UpdateAllBatchPerform).not_to receive(:exec_private_method)
          worker.perform(@args)
        end
      end
    end
  end
end
