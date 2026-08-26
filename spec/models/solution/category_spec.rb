require 'spec_helper'
require 'sidekiq/testing'

RSpec.describe Solution::Category do
  include SolutionsHelper
	include Redis::RedisKeys
	include Redis::OthersRedis
	include PushToCentralHelper

	before_all do
		@account.make_current
		@user = create_dummy_customer
	    time = (Time.now.to_f*1000).to_i
	    @now = (Time.now.to_f*1000).to_i
	    @test_category = create_category({ name: unique_solution_category_name('before_all_1'), description: Faker::Lorem.sentence(word_count: 3), is_default: false })
    	@test_category2 = create_category({ name: unique_solution_category_name('before_all_2'), description: Faker::Lorem.sentence(word_count: 3), is_default: false })
    	@test_category3 = create_category({ name: unique_solution_category_name('before_all_3'), description: Faker::Lorem.sentence(word_count: 3), is_default: false })
	end

	# before(:each) do
 #    	log_in(@user)
 #    	stub_s3_writes
 #  	end

	it "should create a new solution category" do
		Sidekiq::Worker.clear_all
	    now = (Time.now.to_f*1000).to_i
	    @new_category = create_category({ name: unique_solution_category_name('new_category'), description: Faker::Lorem.sentence(word_count: 3), is_default: false })
	  
	  Sidekiq::Worker.jobs.select{ |process_id,thread_id| 
      if process_id == FreshPipe 
        job = thread_id[0]["args"][0]["params"]
        expect(job["properties"]["id"]).to eq(@new_category.id)
        expect(job["properties"]["description"]).to eq(@new_category.description)

      end
     
    }
    end
    
    it "should be able to update a category folder" do
		Sidekiq::Worker.clear_all
		@user.make_current
	    @test_category.update(:description =>  "#{Faker::Lorem.sentence(word_count: 3)}")
	    Sidekiq::Worker.jobs.select{ |process_id,thread_id| 
	      if process_id == FreshPipe
	        job = thread_id[0]["args"][0]["params"]
	        expect(job["changes"]["description"][1]).to eq(@test_category.description)
	      end
	    }
	end 

	it "should delete a category folder" do
		Sidekiq::Worker.clear_all
		@test_category3.destroy
	    Sidekiq::Worker.jobs.select{ |process_id,thread_id| 
	      if process_id == FreshPipe
	        job = thread_id[0]["args"][0]["params"]
	        expect(job["properties"]["id"]).to eq(@test_category3.id)
	      end
	    }
    end
	describe '#translated_description' do
	  let(:category) { Solution::Category.new }
	  context 'when user provided translated category description present' do
	    it 'returns the provided translated category description' do
	  	  custom_description = 'Custom translated description'
	  	  allow(category).to receive_message_chain(:translations, :dig)
	  	    .with(Solution::Language.current_language, 'description')
	  	    .and_return(custom_description)
	  	  expect(category.translated_description).to eq(custom_description)
	    end
	  end

	  context 'when user provided translated category description not present' do
	    context 'when the category is default' do
	  	  it 'returns translated default category description' do
	  	    allow(category).to receive(:is_default).and_return(true)
	  	    expect(category.translated_description).to eq(I18n.t("default_category_description", locale: User.current&.language || Account.current&.language || I18n.default_locale, full_domain: Account.current.kbase_email, default: category.description))
	  	  end
	    end

		context 'when the category is non default' do
		  it 'it returns description' do
			category.description = 'My category description'
			allow(category).to receive(:is_default).and_return(false)
			expect(category.translated_description).to eq(category.description)
		  end
		end
	  end
	end

  describe '#validate_category_type' do
    let(:category) { @account.solution_categories.find_by(is_default: true) }
    let(:description) { Faker::Lorem.sentence(word_count: 3) }
    context 'when skip_category_type_validation is true' do
      before do
        RequestStore.store[:skip_category_type_validation] = true
      end

      it 'does not add error to the category' do
        category.update(description: description)
        expect(category).to be_valid
      end
    end

    context 'when skip_category_type_validation is false' do
      context 'when the category is non default' do
        let(:category) { @account.solution_categories.find_by(is_default: false) }

        it 'does not add error to the category' do
          category.update(description: description)
          expect(category).to be_valid
        end
      end

      context 'when the category is default' do
        context 'when additional data is changed' do
          it 'does not add error to the category' do
            category.translations = { Solution::Language.current_language => { 'description' => description } }
            expect(category).to be_valid
          end
        end

        context 'when additional data is not changed' do
          it 'adds error to the category' do
            category.update(description: description)
            expect(category).to be_invalid
          end
        end
      end
    end
  end

  it 'includes untranslated_name in the category payload' do
    category = @account.solution_categories.find_by(name: 'Default Category')
    Sidekiq::Worker.clear_all
    category.safe_send(:push_to_central_v2)
    category_payload = central_v2_payload('category_update')[:payload]
    expect(category_payload[:model_properties][:untranslated_name]).to eq('Default Category')
  end

  describe 'Soft Delete - Category' do
    def build_category_hierarchy(with_article: false, workspace_id: nil)
      ws_id = workspace_id || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
      cat = create_category(name: unique_solution_category_name('hierarchy_cat'), description: Faker::Lorem.sentence(word_count: 3), is_default: false, workspace_id: ws_id)
      fld = create_folder(name: Faker::Lorem.sentence(word_count: 2), description: Faker::Lorem.sentence(word_count: 3), visibility: 1, category_id: cat.id)
      art = with_article ? create_article(title: Faker::Lorem.sentence(word_count: 3), description: Faker::Lorem.sentence(word_count: 3), folder_id: fld.id, user_id: @agent.id, status: '2', art_type: '1') : nil
      { category: cat, folder: fld, article: art }
    end

    shared_examples 'soft delete category operations' do
      before do
        @account.make_current
        @agent.make_current
        @account.enable_er_solution_soft_delete!
      end

      after { @account.clear_er_solution_soft_delete! }

      # Classification: High | Type: Happy Path | Scenario: soft delete cascades to all child folders and articles
      # Impact: ensures entire category hierarchy is moved to trash atomically
      describe '#soft_delete! cascade' do
        it 'soft deletes all folders and articles when category is soft deleted', testId: %w(61803452 61803454) do
          h = build_category_hierarchy(with_article: true)
          h[:category].soft_delete!(@agent)

          expect(@account.solution_categories.only_deleted.find_by(id: h[:category].id)).to be_present
          expect(@account.folders.only_deleted.find_by(id: h[:folder].id)).to be_present
          expect(@account.solution_articles.only_deleted.find_by(id: h[:article].id)).to be_present
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: deleted_at and deleted_by metadata are recorded on soft delete
      # Impact: confirms audit trail fields are set for compliance and display in trash view
      describe '#deleted_at and #deleted_by' do
        it 'returns deleted metadata for a soft-deleted category', testId: '61803459' do
          h = build_category_hierarchy
          h[:category].soft_delete!(@agent)
          deleted = @account.solution_categories.only_deleted.find_by(id: h[:category].id)
          expect(deleted.deleted_at).to be_present
          expect(deleted.deleted_by).to eq(@agent.id)
        end

        # Classification: Medium | Type: Edge Case | Scenario: metadata is nil for non-deleted category
        # Impact: confirms metadata accessors return nil when not in deleted state
        it 'returns nil metadata for a non-deleted category' do
          h = build_category_hierarchy
          expect(h[:category].deleted_at).to be_nil
          expect(h[:category].deleted_by).to be_nil
        end
      end

      # Classification: High | Type: Happy Path | Scenario: restore cascades to all child folders and articles
      # Impact: ensures entire category hierarchy is recovered from trash atomically
      describe '#restore! cascade' do
        it 'restores all folders and articles when category is restored', testId: %w(61803619 61803467) do
          h = build_category_hierarchy(with_article: true)
          h[:category].soft_delete!(@agent)
          @account.solution_categories.only_deleted.find_by(id: h[:category].id).restore!

          expect(@account.solution_categories.find_by(id: h[:category].id)).to be_present
          expect(@account.folders.find_by(id: h[:folder].id)).to be_present
          expect(@account.solution_articles.find_by(id: h[:article].id)).to be_present
        end

        it 'returns early when category has no deleted folders' do
          cat = create_category(name: unique_solution_category_name('restore_no_deleted_folders'), description: Faker::Lorem.sentence(word_count: 3), is_default: false)
          cat.soft_delete!(@agent)
          expect { @account.solution_categories.only_deleted.find_by(id: cat.id).restore! }.not_to raise_error
          expect(@account.solution_categories.find_by(id: cat.id)).to be_present
        end

        it 'restores category with modified_by nil when User.current is nil' do
          h = build_category_hierarchy(with_article: true)
          h[:category].soft_delete!(@agent)
          deleted_cat = @account.solution_categories.only_deleted.find_by(id: h[:category].id)
          saved_user = User.current
          User.reset_current
          begin
            deleted_cat.restore!
            expect(@account.solution_categories.find_by(id: h[:category].id)).to be_present
            expect(@account.folders.find_by(id: h[:folder].id)).to be_present
            expect(@account.solution_articles.find_by(id: h[:article].id)).to be_present
          ensure
            saved_user&.make_current
          end
        end
      end

      # Classification: High | Type: Happy Path | Scenario: permanent delete cascades to all child folders and articles
      # Impact: ensures entire category hierarchy is fully purged from the database
      describe '#permanent_delete! cascade' do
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
        end

        it 'permanently deletes all folders and articles', testId: '61803625' do
          h = build_category_hierarchy(with_article: true)
          h[:category].soft_delete!(@agent)
          Sidekiq::Testing.inline! do
            @account.solution_categories.only_deleted.find_by(id: h[:category].id).permanent_delete!
          end

          expect(@account.solution_categories.with_deleted.find_by(id: h[:category].id)).to be_nil
          expect(@account.folders.with_deleted.find_by(id: h[:folder].id)).to be_nil
          expect(@account.solution_articles.with_deleted.find_by(id: h[:article].id)).to be_nil
        end
      end

      describe 'UpdateAllBatchPerform worker branches' do
        it 'returns exec_class when scope_val is blank' do
          h = build_category_hierarchy(with_article: true)
          h[:article].soft_delete!(@agent)
          args = {
            klass_name: 'Solution::Article',
            ids: [h[:article].id],
            exec_method_name: 'push_to_central_v2',
            params: nil
          }
          expect { UpdateAllBatchPerform.new.perform(args) }.not_to raise_error
        end

        it 'returns exec_class when exec_class does not respond_to scope' do
          h = build_category_hierarchy(with_article: true)
          h[:article].soft_delete!(@agent)
          args = {
            klass_name: 'Solution::Article',
            ids: [h[:article].id],
            exec_method_name: 'push_to_central_v2',
            params: nil,
            scope: :nonexistent_scope
          }
          expect { UpdateAllBatchPerform.new.perform(args) }.not_to raise_error
        end

        it 'uses DEFAULT_BATCH_SIZE when batch_size is 0 or negative' do
          h = build_category_hierarchy(with_article: true)
          h[:article].soft_delete!(@agent)
          args = {
            klass_name: 'Solution::Article',
            ids: [h[:article].id],
            exec_method_name: 'push_to_central_v2',
            params: nil,
            scope: :only_deleted,
            batch_size: 0
          }
          expect { UpdateAllBatchPerform.new.perform(args) }.not_to raise_error
          args[:batch_size] = -1
          expect { UpdateAllBatchPerform.new.perform(args) }.not_to raise_error
        end

        it 'calls exec_public_method for public methods like permanent_delete!' do
          h = build_category_hierarchy(with_article: true)
          h[:article].soft_delete!(@agent)
          args = {
            klass_name: 'Solution::Article',
            ids: [h[:article].id],
            exec_method_name: 'permanent_delete!',
            params: nil,
            scope: :only_deleted
          }
          expect { UpdateAllBatchPerform.new.perform(args) }.not_to raise_error
          expect(@account.solution_articles.with_deleted.find_by(id: h[:article].id)).to be_nil
        end

        it 'calls exec_public_method with params when params.present?' do
          h = build_category_hierarchy(with_article: true)
          art = h[:article]
          args = {
            klass_name: 'Solution::Article',
            ids: [art.id],
            exec_method_name: 'update',
            params: [{ title: 'Updated via worker' }],
            scope: nil
          }
          expect { UpdateAllBatchPerform.new.perform(args) }.not_to raise_error
          expect(art.reload.title).to eq('Updated via worker')
        end

        it 'does nothing when exec_method_name is neither public nor whitelisted private' do
          h = build_category_hierarchy(with_article: true)
          art_id = h[:article].id
          args = {
            klass_name: 'Solution::Article',
            ids: [art_id],
            exec_method_name: 'nonexistent_method',
            params: nil
          }
          expect { UpdateAllBatchPerform.new.perform(args) }.not_to raise_error
          expect(@account.solution_articles.find_by(id: art_id)).to be_present
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: name uniqueness enforced across active and deleted
      # Impact: prevents duplicate category names across active and trashed records
      describe 'uniqueness validation with soft-deleted records' do
        it 'prevents creating a category with the same name as a soft-deleted category', testId: '61803463' do
          h = build_category_hierarchy
          cat_name = h[:category].name
          h[:category].soft_delete!(@agent)

          new_cat = @account.solution_categories.build(name: cat_name)
          new_cat.workspace_id = h[:category].workspace_id
          expect(new_cat).not_to be_valid
          expect(new_cat.errors[:name]).to be_present
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: clear_deleted_metadata resets audit fields on restore
      # Impact: ensures deleted_by and deleted_at are cleared after successful restore
      describe '#clear_deleted_metadata' do
        it 'clears deleted metadata on restore', testId: '61803467' do
          h = build_category_hierarchy
          h[:category].soft_delete!(@agent)
          deleted = @account.solution_categories.only_deleted.find_by(id: h[:category].id)
          deleted.restore!
          restored = @account.solution_categories.find_by(id: h[:category].id)
          expect(restored.deleted_at).to be_nil
          expect(restored.deleted_by).to be_nil
        end

        # Classification: Medium | Type: Edge Case | Scenario: clear_deleted_metadata is no-op for nil additional_data
        # Impact: confirms no error when additional_data is nil during metadata clear
        it 'handles nil additional_data gracefully' do
          h = build_category_hierarchy
          h[:category].update_column(:additional_data, nil)
          h[:category].soft_delete!(@agent)
          deleted = @account.solution_categories.only_deleted.find_by(id: h[:category].id)
          deleted.restore!
          restored = @account.solution_categories.find_by(id: h[:category].id)
          expect(restored.deleted_by).to be_nil
        end

        # Classification: Medium | Type: Edge Case | Scenario: clear_deleted_metadata returns early when blank at restore
        # Impact: validates early return branch when additional_data cleared before restore
        it 'returns early when additional_data is blank at restore time' do
          h = build_category_hierarchy
          h[:category].soft_delete!(@agent)
          deleted = @account.solution_categories.only_deleted.find_by(id: h[:category].id)
          deleted.update_column(:additional_data, nil)
          deleted.reload
          deleted.restore!
          restored = @account.solution_categories.find_by(id: h[:category].id)
          expect(restored.deleted_by).to be_nil
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: set_deleted_metadata stores deleter in additional_data
      # Impact: validates category-specific metadata storage using additional_data hash
      describe '#set_deleted_metadata' do
        it 'stores deleted_by in additional_data', testId: '61803459' do
          h = build_category_hierarchy
          h[:category].soft_delete!(@agent)
          deleted = @account.solution_categories.only_deleted.find_by(id: h[:category].id)
          expect(deleted.additional_data['deleted_by']).to eq(@agent.id)
        end

        # Classification: Medium | Type: Edge Case | Scenario: set_deleted_metadata falls back to User.current
        # Impact: validates || fallback when deleted_by_user is nil
        it 'falls back to User.current when deleted_by_user is nil' do
          h = build_category_hierarchy
          h[:category].soft_delete!(nil)
          deleted = @account.solution_categories.only_deleted.find_by(id: h[:category].id)
          expect(deleted.additional_data['deleted_by']).to eq(User.current&.id)
        end

        # Classification: Medium | Type: Edge Case | Scenario: set_deleted_metadata stores nil when both user args are nil
        # Impact: validates User.current&.id safe navigation else branch when User.current is nil
        it 'stores nil deleted_by when both deleted_by_user and User.current are nil' do
          h = build_category_hierarchy
          saved_user = User.current
          User.reset_current
          h[:category].soft_delete!(nil)
          deleted = @account.solution_categories.only_deleted.find_by(id: h[:category].id)
          expect(deleted.additional_data['deleted_by']).to be_nil
        ensure
          saved_user&.make_current
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: deleted_at returns updated_at for deleted category
      # Impact: validates ternary true branch in deleted_at accessor
      describe '#deleted_at true branch' do
        it 'returns updated_at when category is deleted', testId: '61803459' do
          h = build_category_hierarchy
          h[:category].soft_delete!(@agent)
          deleted = @account.solution_categories.only_deleted.find_by(id: h[:category].id)
          expect(deleted.deleted_at).to eq(deleted.updated_at)
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: deleted_by returns additional_data value for deleted category
      # Impact: validates ternary true branch in deleted_by accessor with string key
      describe '#deleted_by true branch' do
        it 'returns deleted_by user from additional_data string key' do
          h = build_category_hierarchy
          h[:category].soft_delete!(@agent)
          deleted = @account.solution_categories.only_deleted.find_by(id: h[:category].id)
          expect(deleted.deleted_by).to eq(@agent.id)
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: deleted_by returns nil when additional_data is nil on deleted record
      # Impact: validates safe navigation &. else branch in deleted_by accessor
      describe '#soft_delete! for empty category' do
        it 'soft deletes an empty category with no folders or articles', testId: '61803461' do
          cat = create_category(name: unique_solution_category_name('empty_category_soft_delete'), description: Faker::Lorem.sentence(word_count: 3), is_default: false)
          cat.soft_delete!(@agent)
          expect(@account.solution_categories.only_deleted.find_by(id: cat.id)).to be_present
        end
      end

      describe '#soft_delete! with mixed draft and published articles' do
        it 'soft deletes category with articles in both draft and published status', testId: '61803460' do
          h = build_category_hierarchy(with_article: true)
          draft_art = create_article(title: Faker::Lorem.sentence(word_count: 3), description: Faker::Lorem.sentence(word_count: 3),
                                     folder_id: h[:folder].id, user_id: @agent.id, status: '1', art_type: '1')
          h[:category].soft_delete!(@agent)
          expect(@account.solution_categories.only_deleted.find_by(id: h[:category].id)).to be_present
          expect(@account.solution_articles.only_deleted.find_by(id: h[:article].id)).to be_present
          expect(@account.solution_articles.only_deleted.find_by(id: draft_art.id)).to be_present
        end
      end

      describe '#deleted_by with nil additional_data' do
        it 'returns nil when additional_data is nil on a deleted category' do
          h = build_category_hierarchy
          h[:category].soft_delete!(@agent)
          deleted = @account.solution_categories.only_deleted.find_by(id: h[:category].id)
          deleted.update_column(:additional_data, nil)
          deleted.reload
          expect(deleted.deleted_by).to be_nil
        end
      end
    end

    context 'in ITSM mode', account_mode: :itsm do
      it_behaves_like 'soft delete category operations'
    end

    context 'in MSP mode', account_mode: :msp do
      before do
        global_ws = Workspace.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        global_ws&.make_current
      end

      it_behaves_like 'soft delete category operations'
    end
  end
end
