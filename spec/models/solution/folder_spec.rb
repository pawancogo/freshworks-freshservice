require 'spec_helper'
require 'sidekiq/testing'

RSpec.describe Solution::Folder do
	include SolutionsHelper
	include Redis::RedisKeys
	include Redis::OthersRedis
	include GroupHelper
	include WorkspaceHelper

	before_all do
		@account.make_current
		@user = create_dummy_customer
	    time = (Time.now.to_f*1000).to_i
	    @now = (Time.now.to_f*1000).to_i
	    @test_category = create_category( {:name => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :is_default => false} )       

	    @test_folder = create_folder( {:name => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :visibility => 1,
	     :category_id => @test_category.id } )
	    @test_folder2 = create_folder( {:name => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :visibility => 1,
	     :category_id => @test_category.id } )
	end

	# before(:each) do
 #    	log_in(@user)
 #    	stub_s3_writes
 #  	end

	it "should create a new solution category folder" do
		Sidekiq::Worker.clear_all
	    now = (Time.now.to_f*1000).to_i
	    name = Faker::Lorem.characters(number: 30)

	    @folder_test = create_folder( {:name => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :visibility => 1,
	     :category_id => @test_category.id } )
	    
	        
	    
	  
	  Sidekiq::Worker.jobs.select{ |process_id,thread_id| 
      if process_id == FreshPipe 
        job = thread_id[0]["args"][0]["params"]
        expect(job["properties"]["id"]).to eq(@folder.id)
        expect(job["properties"]["description"]).to eq(@folder.description)
      end
     
    }
    end
    
    it "should be able to update a category folder" do
		Sidekiq::Worker.clear_all
		@user.make_current
	    @test_folder.update(:description =>  "#{Faker::Lorem.sentence(word_count: 3)}")
	    Sidekiq::Worker.jobs.select{ |process_id,thread_id| 
	      if process_id == FreshPipe
	        job = thread_id[0]["args"][0]["params"]
	        expect(job["changes"]["description"][1]).to eq(@test_folder.description)
	      end
	    }
	end 

	it "should delete a category folder" do
		Sidekiq::Worker.clear_all
		#delete_id = @test_article2.id
	    @test_folder2.destroy
	    Sidekiq::Worker.jobs.select{ |process_id,thread_id| 
	      if process_id == FreshPipe
	        job = thread_id[0]["args"][0]["params"]
	        expect(job["properties"]["id"]).to eq(@test_folder2.id)
	      end
	    }
    end
	describe '#translated_description' do
	  let(:folder) { Solution::Folder.new }
	  context 'when user provided translated folder description present' do
	    it 'returns the translated folder description' do
	  	  custom_description = 'Custom translated folder'
	  	  allow(folder).to receive_message_chain(:translations, :dig)
	  		.with(Solution::Language.current_language, 'description')
	  		.and_return(custom_description)
	  	  expect(folder.translated_description).to eq(custom_description)
	    end
	  end

	  context 'when user provided translated folder description not present' do
	    context 'when the folder is default' do
	  	  it 'returns translated default folder description' do
	  		allow(folder).to receive(:is_default).and_return(true)
	  		expect(folder.translated_description).to eq(I18n.t("default_folder_description", locale: User.current&.language || Account.current&.language || I18n.default_locale, full_domain: Account.current.kbase_email, default: folder.description))
	  	  end
	    end

	    context 'when the folder is non default' do
	  	  it 'it returns description' do
	  	    folder.description = 'My folder description'
	  	    allow(folder).to receive(:is_default).and_return(false)
	  	    expect(folder.translated_description).to eq(folder.description)
	  	  end
	    end
	  end
	end

	describe '#delete_helpdesk_accesses_on_ancestry_change' do
		let(:test_folder1) do
			Solution::Folder.new(
			category_id: 1,
			name: 'Test Folder',
			ancestry: nil
			)
		end

		before do
			allow(test_folder1).to receive(:destroy_group_folder)
			allow(test_folder1).to receive(:saved_change_to_ancestry?)
		end

		context 'when ancestry is updated' do
			context 'and ancestry is not nil' do
				it 'calls destroy_group_folder' do
					allow(test_folder1).to receive(:saved_change_to_ancestry?).and_return(true)
					test_folder1.ancestry = '1'
					test_folder1.send(:delete_helpdesk_accesses_on_ancestry_change)
					expect(test_folder1).to have_received(:destroy_group_folder).once
				end
			end

			context 'and ancestry is nil' do
				it 'does not call destroy_group_folder' do
					allow(test_folder1).to receive(:saved_change_to_ancestry?).and_return(true)
					test_folder1.ancestry = nil
					test_folder1.send(:delete_helpdesk_accesses_on_ancestry_change)
					expect(test_folder1).not_to have_received(:destroy_group_folder)
				end
			end
		end

		context 'when ancestry is not updated' do
			it 'does not call destroy_group_folder' do
				allow(test_folder1).to receive(:saved_change_to_ancestry?).and_return(false)
				test_folder1.send(:delete_helpdesk_accesses_on_ancestry_change)
				expect(test_folder1).not_to have_received(:destroy_group_folder)
			end
		end
	end

	describe '#destroy_group_accesses' do
		let(:workspace_groups) { [1, 2] }
		let(:workspace) { instance_double('Workspace', groups: workspace_groups.map { |id| double(id: id) }) }
		let(:managing_group_folder) { instance_double('ManagingGroupFolder') }
		let(:folder) do
			Solution::Folder.new.tap do |f|
				allow(f).to receive(:workspace).and_return(workspace)
				allow(f).to receive(:manage_by_group_ids).and_return([1, 2, 3])
				allow(f).to receive(:managing_group_folder).and_return(managing_group_folder)
			end
		end
		before do
			allow(managing_group_folder).to receive_message_chain(:group_accesses, :where, :delete_all)
		end
		it 'removes group accesses not in the workspace' do
			folder.send(:destroy_group_accesses)
			expect(managing_group_folder.group_accesses.where(group_id: [3])).to have_received(:delete_all).once
		end
		it 'does not remove accesses when there are no groups to remove' do
			allow(folder).to receive(:manage_by_group_ids).and_return([1, 2])
			folder.send(:destroy_group_accesses)
			expect(managing_group_folder.group_accesses.where).not_to have_received(:delete_all)
		end
		it 'removes all accesses when workspace is nil' do
			allow(folder).to receive(:workspace).and_return(nil)
			folder.send(:destroy_group_accesses)
			expect(managing_group_folder.group_accesses.where(group_id: [1, 2, 3])).to have_received(:delete_all).once
		end

		context 'when creating a new folder and changing workspace ID before save', account_mode: :msp do
			let(:category) { create_category(workspace_id: Client::MSP_CLIENT_DISPLAY_ID) }
			let(:group) { create_group(@account, workspace_id: Client::MSP_CLIENT_DISPLAY_ID) }

			it 'does not destroy managing group access' do
				folder = Solution::Folder.new(name: Faker::Lorem.word, managing_group_folder_attributes: { group_ids: [group.id] }, category: category)
				folder.workspace_id = Client::MSP_CLIENT_DISPLAY_ID
				folder.save
				expect(folder.managing_group_folder).to be_present
			end
		end
	end

	describe '#applicable_to_workspace_ids' do
		# context 'when account mode is MSP', account_mode: :msp do
		# 	let!(:msp_client)  { create_workspaces(name: 'MSP Client') }
		# 	let(:category) { create_category(workspace_id: msp_client.display_id) }
		# 	let(:folder) { create_folder(applicable_to_workspace_ids: [msp_client.display_id], category_id: category.id) }

		# 	it 'returns the applicable workspace ids for the folder' do
		# 		expect(folder.applicable_to_workspace_ids).to eq([msp_client.display_id])
		# 	end
		# end

		context 'when account mode is ITSM' do
			let(:category) { create_category }
			let(:folder) { create_folder(category_id: category.id) }

			it 'returns an empty array' do
				expect(folder.applicable_to_workspace_ids).to be_empty
			end
		end
	end

	describe '#applicable_to_workspace_ids=' do
		shared_examples 'applicable_to_workspace_ids=' do
			it 'assigns all workspaces ids to the folder' do
				expect(folder.applicable_to_workspace_ids).to be_empty
				folder.applicable_to_workspace_ids = [new_workspace.display_id]
				folder.save
				expect(folder.reload.applicable_to_workspace_ids).to eq([new_workspace.display_id])
			end
		end

		context 'when account mode is MSP', account_mode: :msp do
			let!(:new_workspace)  { create_workspaces(name: 'MSP Client') }
			let(:category) { create_category(workspace_id: new_workspace.display_id) }
			let(:folder) { create_folder(category_id: category.id) }

			it_behaves_like 'applicable_to_workspace_ids='
		end

		context 'when account mode is ITSM' do
			let!(:new_workspace)  { create_workspaces }
			let(:category) { create_category(workspace_id: new_workspace.display_id) }
			let(:folder) { create_folder(category_id: category.id) }

			it_behaves_like 'applicable_to_workspace_ids='
		end
	end

	describe '#fixture_seeding?' do
		before do
			allow(Current).to receive(:workspace_creation_seeding).and_return(workspace_creation_seeding)
		end
		let(:folder) { Solution::Folder.new }
		context 'when workspace_creation_seeding is present' do
			let(:workspace_creation_seeding) { 'some value' }
			it 'returns true' do
				expect(folder.send(:fixture_seeding?)).to be_truthy
			end
		end
		context 'when workspace_creation_seeding is nil' do
			let(:workspace_creation_seeding) { nil }
			it 'returns false' do
				expect(folder.send(:fixture_seeding?)).to be_falsey
			end
		end
	end

	describe '#set_workspace_id' do
		let(:category) { Solution::Category.create(workspace_id: 123) }
		let(:folder) { Solution::Folder.new(category: category) }
		before do
			allow(folder).to receive(:can_set_workspace_id?).and_return(can_set)
		end
		context 'when can_set_workspace_id? returns true' do
			let(:can_set) { true }
			it 'sets the workspace_id to the category workspace_id' do
				folder.send(:set_workspace_id)
				expect(folder.workspace_id).to eq(123)
			end
		end
		context 'when can_set_workspace_id? returns false' do
			let(:can_set) { false }
			it 'does not change the workspace_id' do
				folder.workspace_id = 456
				folder.send(:set_workspace_id)
				expect(folder.workspace_id).to eq(456)
			end
		end
	end

	describe '#can_set_workspace_id' do
		shared_context 'when category is nil' do
			it 'returns false' do
				expect(folder.send(:can_set_workspace_id?)).to be_falsey
			end
		end

		shared_context 'when from_import? is true' do
			before do
				allow(folder).to receive(:from_import?).and_return(true)
			end

			it 'returns true' do
				expect(folder.send(:can_set_workspace_id?)).to be_truthy
			end
		end

		shared_context 'when current user is not set' do
			it 'returns false' do
				expect(folder.send(:can_set_workspace_id?)).to be_falsey
			end
		end

		context 'when account mode is MSP', account_mode: :msp do
			let(:folder) { Solution::Folder.new }

			context 'when category is nil' do
				include_context 'when category is nil'
			end

			context 'when current user is not set' do
				include_context 'when current user is not set'
			end

			context 'when category is present' do
				let(:workspace_id) { Faker::Number.number }
				let(:category) { Solution::Category.create(workspace_id: workspace_id) }
				let(:folder) { Solution::Folder.new(category: category) }

				context 'when from_import? is true' do
					include_context 'when from_import? is true'
				end

				context 'when category workspace_id is not present in user workspaces' do
					before do
						@agent.make_current
						allow_any_instance_of(User).to receive(:accessible_workspace_ids).and_return([Faker::Number.number])
					end
					after { User.reset_current }

					it 'returns false' do
						expect(folder.send(:can_set_workspace_id?)).to be_falsey
					end
				end

				context 'when category workspace_id is present in user workspaces' do
					let(:workspace_ids) { [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }

					before do
						@agent.make_current
						allow_any_instance_of(User).to receive(:accessible_workspace_ids).and_return(workspace_ids)
					end
					after { User.reset_current }

					it 'returns true' do
						expect(folder.send(:can_set_workspace_id?)).to be_truthy
					end
				end
			end
		end

		context 'when account mode is ITSM' do
			let(:folder) { Solution::Folder.new }

			context 'when category is nil' do
				include_context 'when category is nil'
			end

			context 'when current user is not set' do
				include_context 'when current user is not set'
			end

			context 'when category is present' do
				let(:workspace_id) { Faker::Number.number }
				let(:category) { Solution::Category.create(workspace_id: workspace_id) }
				let(:folder) { Solution::Folder.new(category: category) }

				context 'when from_import? is true' do
					include_context 'when from_import? is true'
				end

				context 'when category workspace_id is not present in user workspaces' do
					before do
						@agent.make_current
						allow(folder).to receive(:accessible_workspace_ids).and_return([Faker::Number.number])
					end

					after { User.reset_current }

					it 'returns false' do
						expect(folder.send(:can_set_workspace_id?)).to be_falsey
					end
				end

				context 'when category workspace_id is present in user workspaces' do
					let(:workspace_id) { Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

					before { @agent.make_current }
					after { User.reset_current }

					it 'returns true' do
						expect(folder.send(:can_set_workspace_id?)).to be_truthy
					end
				end
			end
		end
	end

  describe '#visible_ids_for_api' do
    let(:instance) { described_class.new }

    before do
      allow(instance).to receive(:visible_to_departments?).and_return(false)
      allow(instance).to receive(:visible_to_groups?).and_return(false)
      allow(instance).to receive(:visible_to_requester_groups?).and_return(false)
      allow(instance).to receive(:visible_to_workspaces?).and_return(false)
    end

    context 'when visible_to_departments? is true' do
      it 'returns department permissible IDs' do
        allow(instance).to receive(:visible_to_departments?).and_return(true)
        allow(instance).to receive(:department_accesses).and_return([ double(permissible_id: 1), double(permissible_id: 2) ])
        expect(instance.visible_ids_for_api).to eq([1, 2])
      end

      it 'returns an empty array when department_accesses is nil' do
        allow(instance).to receive(:visible_to_departments?).and_return(true)
        allow(instance).to receive(:department_accesses).and_return(nil)
        expect(instance.visible_ids_for_api).to eq([])
      end
    end

    context 'when visible_to_groups? is true' do
      it 'returns group IDs' do
        allow(instance).to receive(:visible_to_groups?).and_return(true)
        allow(instance).to receive(:group_accesses).and_return([ double(group_id: 3), double(group_id: 4) ])
        expect(instance.visible_ids_for_api).to eq([3, 4])
      end

      it 'returns an empty array when group_accesses is nil' do
        allow(instance).to receive(:visible_to_groups?).and_return(true)
        allow(instance).to receive(:group_accesses).and_return(nil)
        expect(instance.visible_ids_for_api).to eq([])
      end
    end

    context 'when visible_to_requester_groups? is true' do
      it 'returns requester group permissible IDs' do
        allow(instance).to receive(:visible_to_requester_groups?).and_return(true)
        allow(instance).to receive(:requester_group_accesses).and_return([ double(permissible_id: 5), double(permissible_id: 6) ])
        expect(instance.visible_ids_for_api).to eq([5, 6])
      end

      it 'returns an empty array when requester_group_accesses is nil' do
        allow(instance).to receive(:visible_to_requester_groups?).and_return(true)
        allow(instance).to receive(:requester_group_accesses).and_return(nil)
        expect(instance.visible_ids_for_api).to eq([])
      end
    end

    context 'when visible_to_workspaces? is true' do
      it 'returns non-archived workspace permissible IDs' do
        allow(instance).to receive(:visible_to_workspaces?).and_return(true)
        allow(instance).to receive(:non_archived_workspace_accesses).and_return([ double(permissible_id: 7), double(permissible_id: 8) ])
        expect(instance.visible_ids_for_api).to eq([7, 8])
      end

      it 'returns an empty array when non_archived_workspace_accesses is nil' do
        allow(instance).to receive(:visible_to_workspaces?).and_return(true)
        allow(instance).to receive(:non_archived_workspace_accesses).and_return(nil)
        expect(instance.visible_ids_for_api).to eq([])
      end
    end

    context 'when none of the visibility conditions are true' do
      it 'returns nil' do
        expect(instance.visible_ids_for_api).to be_nil
      end
    end
  end

  describe '#folders_for_category' do
    let!(:category_id) { 123 }
    let!(:folder) { Solution::Folder.new(category_id: category_id) }

    context 'when a folder with the given category_id exists' do
      it 'returns the folder' do
		allow(Solution::Folder).to receive(:find_by).with(category_id: 123).and_return(folder)
        expect(Solution::Folder.folders_for_category(category_id)).to eq(folder)
      end
    end

    context 'when no folder with the given category_id exists' do
      it 'returns nil' do
        expect(Solution::Folder.folders_for_category(999)).to be_nil
      end
    end
  end

  describe '#fetch_translated_drafts_folder' do
    let(:folder) { Solution::Folder.new(name: 'Brouillon EN', account_id: @agent.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
    before do
      allow(I18n).to receive(:available_locales).and_return([:en, :fr])
      allow(I18n).to receive(:t).with('default_folder', default: '', locale: :en).and_return('Brouillon EN')
      allow(I18n).to receive(:t).with('default_folder', default: '', locale: :fr).and_return('Brouillons FR')
    end

    context 'when a matching folder exists' do
      it 'returns the matching folder' do
		allow(Solution::Folder).to receive(:find_by).with(name: 'Brouillon EN', account_id: @agent.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).and_return(folder)
		result = described_class.fetch_translated_drafts_folder
        expect(result).to eq(folder)
      end
    end

    context 'when no matching folder exists' do
      it 'returns nil' do
        result = described_class.fetch_translated_drafts_folder
        expect(result).to be_nil
      end
    end

    context 'when include_deleted is true' do
      it 'searches with_deleted scope' do
        allow(Solution::Folder).to receive(:with_deleted).and_return(Solution::Folder)
        result = described_class.fetch_translated_drafts_folder(include_deleted: true)
        expect(Solution::Folder).to have_received(:with_deleted)
        expect(result).to be_nil
      end
    end
  end

  describe '.drafts_folder' do
    context 'when include_deleted is true and default folder is blank' do
      before do
        allow(I18n).to receive(:t).with('default_folder', locale: Account.current.language).and_return(Faker::Lorem.unique.word)
      end

      it 'falls back to fetch_translated_drafts_folder with include_deleted' do
        allow(described_class).to receive(:fetch_translated_drafts_folder).with(include_deleted: true).and_return(nil)
        result = described_class.drafts_folder(include_deleted: true)
        expect(described_class).to have_received(:fetch_translated_drafts_folder).with(include_deleted: true)
        expect(result).to be_nil
      end
    end
  end

  describe 'get_managing_folders_scope' do
    let(:object) { double('Object') }

    before do
      allow(described_class).to receive(:managing_folder_ids).with(object).and_return(folder_ids)
    end

    context 'when managing_folder_ids returns an empty array' do
      let(:folder_ids) { [] }
      it 'returns an empty string' do
        result = described_class.get_managing_folders_scope(object)
        expect(result).to eq("")
      end
    end

    context 'when managing_folder_ids returns an array of folder IDs' do
      let(:folder_ids) { [1, 2, 3] }
      it 'returns a SQL fragment with the folder IDs' do
        result = described_class.get_managing_folders_scope(object)
        expect(result).to eq(" OR solution_folders.id IN (1,2,3)")
      end
    end
  end

  describe '#descendants_inherit_parent_propery' do
    context 'when parent is present and solution folder hierarchy is allowed' do
      it 'inherits properties from the parent' do
		@agent.make_current
		parent = double('Solution::Folder', id: 101, visibility: 0, category_id: 1, workspace_id: 100)
	    instance = described_class.new(id: 102, ancestry: parent.id)
		allow_any_instance_of(Solution::Folder).to receive(:parent).and_return(parent)
		allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
        instance.safe_send(:descendants_inherit_parent_propery)
        expect(instance.visibility).to eq(parent.visibility)
        expect(instance.category_id).to eq(parent.category_id)
        expect(instance.workspace_id).to eq(parent.workspace_id)
      end

      it 'inherits portal_access_mode from the parent when ITSM multi-portal is enabled' do
        @agent.make_current
        parent = double(
          'Solution::Folder',
          id: 101,
          visibility: 0,
          category_id: 1,
          workspace_id: 100,
          portal_access_mode: 'specific'
        )
        instance = described_class.new(id: 102, ancestry: parent.id)
        allow_any_instance_of(Solution::Folder).to receive(:parent).and_return(parent)
        allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
        allow_any_instance_of(Account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        instance.safe_send(:descendants_inherit_parent_propery)
        expect(instance.portal_access_mode).to eq('specific')
      end

      it 'does not overwrite portal_access_mode from parent when ITSM multi-portal is disabled' do
        @agent.make_current
        parent = double(
          'Solution::Folder',
          id: 101,
          visibility: 0,
          category_id: 1,
          workspace_id: 100,
          portal_access_mode: 'specific'
        )
        instance = described_class.new(id: 102, ancestry: parent.id.to_s, portal_access_mode: 'all')
        allow_any_instance_of(Solution::Folder).to receive(:parent).and_return(parent)
        allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
        allow_any_instance_of(Account).to receive(:esm_multiple_portals_itsm?).and_return(false)
        instance.safe_send(:descendants_inherit_parent_propery)
        expect(instance.portal_access_mode).to eq('all')
      end
    end

    context 'when parent is not present' do
      it 'does not modify any properties' do
        @agent.make_current
		instance = described_class.new(id: 102)
		allow_any_instance_of(Solution::Folder).to receive(:parent).and_return(nil)
		allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
        instance.safe_send(:descendants_inherit_parent_propery)
        expect(instance.visibility).to eq(nil)
        expect(instance.category_id).to eq(nil)
        expect(instance.workspace_id).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      end
    end
  end

  describe 'Soft Delete - Folder' do
    def build_folder_hierarchy(with_subfolder: false, with_article: false)
      cat = create_category(name: unique_solution_category_name('folder_spec'), description: Faker::Lorem.sentence(word_count: 3), is_default: false)
      fld = create_folder(name: Faker::Lorem.sentence(word_count: 2), description: Faker::Lorem.sentence(word_count: 3), visibility: 1, category_id: cat.id)
      sub = with_subfolder ? create_folder(name: Faker::Lorem.sentence(word_count: 2), description: Faker::Lorem.sentence(word_count: 3), visibility: 1, category_id: cat.id, parent_folder_id: fld.id) : nil
      art = with_article ? create_article(title: Faker::Lorem.sentence(word_count: 3), description: Faker::Lorem.sentence(word_count: 3), folder_id: fld.id, user_id: @agent.id, status: '2', art_type: '1') : nil
      { category: cat, folder: fld, sub_folder: sub, article: art }
    end

    shared_examples 'soft delete folder operations' do
      before do
        @account.make_current
        @agent.make_current
        @account.enable_er_solution_soft_delete!
      end

      after { @account.clear_er_solution_soft_delete! }

      # Classification: High | Type: Happy Path | Scenario: soft delete cascades to sub-folders and articles
      # Impact: ensures entire folder hierarchy is moved to trash atomically
      describe '#soft_delete! cascade' do
        it 'soft deletes all articles and sub-folders when folder is soft deleted', testId: %w(61803481 61803454) do
          h = build_folder_hierarchy(with_subfolder: true, with_article: true)
          h[:folder].soft_delete!(@agent)

          expect(@account.folders.only_deleted.find_by(id: h[:folder].id)).to be_present
          expect(@account.folders.only_deleted.find_by(id: h[:sub_folder].id)).to be_present
          expect(@account.solution_articles.only_deleted.find_by(id: h[:article].id)).to be_present
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: deleted metadata is recorded on soft delete
      # Impact: confirms audit trail fields are set for compliance and display in trash view
      describe '#deleted_at and #deleted_by' do
        it 'returns deleted metadata for a soft-deleted folder', testId: %w(61803486 61803459) do
          h = build_folder_hierarchy
          h[:folder].soft_delete!(@agent)
          deleted_folder = @account.folders.only_deleted.find_by(id: h[:folder].id)
          expect(deleted_folder.deleted_at).to be_present
          expect(deleted_folder.deleted_by).to eq(@agent.id)
        end

        # Classification: Medium | Type: Edge Case | Scenario: deleted metadata is nil for non-deleted folder
        # Impact: confirms metadata returns nil when folder is not in deleted state
        it 'returns nil metadata for a non-deleted folder' do
          h = build_folder_hierarchy
          expect(h[:folder].deleted_at).to be_nil
          expect(h[:folder].deleted_by).to be_nil
        end
      end

      # Classification: High | Type: Happy Path | Scenario: restore cascades to parent category and child articles
      # Impact: ensures full hierarchy is recovered from trash atomically
      describe '#restore! cascade' do
        it 'restores parent category, articles, and sub-folders when folder is restored', testId: %w(61803496 61803467) do
          h = build_folder_hierarchy(with_article: true)
          h[:category].soft_delete!(@agent)

          @account.folders.only_deleted.find_by(id: h[:folder].id).restore!

          expect(@account.folders.find_by(id: h[:folder].id)).to be_present
          expect(@account.solution_categories.find_by(id: h[:category].id)).to be_present
          expect(@account.solution_articles.find_by(id: h[:article].id)).to be_present
        end
      end

      # Classification: High | Type: Happy Path | Scenario: permanent delete cascades to all children
      # Impact: ensures entire folder hierarchy is fully purged from the database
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

        it 'permanently deletes articles and sub-folders when folder is permanently deleted', testId: '61803624' do
          h = build_folder_hierarchy(with_article: true)
          h[:folder].soft_delete!(@agent)
          Sidekiq::Testing.inline! do
            @account.folders.only_deleted.find_by(id: h[:folder].id).permanent_delete!
          end

          expect(@account.folders.with_deleted.find_by(id: h[:folder].id)).to be_nil
          expect(@account.solution_articles.with_deleted.find_by(id: h[:article].id)).to be_nil
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: name uniqueness enforced across active and deleted
      # Impact: prevents duplicate folder names across active and trashed records
      describe 'uniqueness validation with soft-deleted records' do
        it 'prevents creating a folder with the same name as a soft-deleted folder', testId: '61803463' do
          h = build_folder_hierarchy
          folder_name = h[:folder].name
          h[:folder].soft_delete!(@agent)

          new_folder = @account.folders.build(name: folder_name, category_id: h[:category].id)
          expect(new_folder).not_to be_valid
          expect(new_folder.errors[:name]).to be_present
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: folder.category resolves deleted category in trash view
      # Impact: ensures category override returns with_deleted result when trash view flag is set
      describe '#category override for trash view' do
        it 'returns category via default association when not in trash view' do
          h = build_folder_hierarchy
          expect(h[:folder].category).to be_present
          expect(h[:folder].category).to be_a(Solution::Category)
        end

        it 'returns deleted category when in trash view' do
          h = build_folder_hierarchy
          h[:category].soft_delete!(@agent)
          deleted_folder = @account.folders.only_deleted.find_by(id: h[:folder].id)
          expect(deleted_folder.category).to be_present
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: clear_deleted_metadata resets audit fields on restore
      # Impact: ensures deleted_by and deleted_at are cleared after successful restore
      describe '#clear_deleted_metadata' do
        it 'clears deleted metadata on restore', testId: %w(61803496 61803467) do
          h = build_folder_hierarchy
          h[:folder].soft_delete!(@agent)
          deleted_folder = @account.folders.only_deleted.find_by(id: h[:folder].id)
          deleted_folder.restore!
          restored = @account.folders.find_by(id: h[:folder].id)
          expect(restored.deleted_at).to be_nil
          expect(restored.deleted_by).to be_nil
        end

        # Classification: Medium | Type: Edge Case | Scenario: clear_deleted_metadata is no-op when additional_data is blank
        # Impact: confirms no error when additional_data is nil during metadata clear
        it 'handles nil additional_data gracefully' do
          h = build_folder_hierarchy
          h[:folder].update_column(:additional_data, nil)
          h[:folder].soft_delete!(@agent)
          deleted_folder = @account.folders.only_deleted.find_by(id: h[:folder].id)
          deleted_folder.restore!
          restored = @account.folders.find_by(id: h[:folder].id)
          expect(restored.deleted_by).to be_nil
        end

        # Classification: Medium | Type: Edge Case | Scenario: clear_deleted_metadata returns early when additional_data blank
        # Impact: validates early return branch when additional_data is nil at restore time
        it 'returns early when additional_data is blank at restore time' do
          h = build_folder_hierarchy
          h[:folder].soft_delete!(@agent)
          deleted_folder = @account.folders.only_deleted.find_by(id: h[:folder].id)
          deleted_folder.update_column(:additional_data, nil)
          deleted_folder.reload
          deleted_folder.restore!
          restored = @account.folders.find_by(id: h[:folder].id)
          expect(restored.deleted_by).to be_nil
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: set_deleted_metadata stores deleter in additional_data
      # Impact: validates folder-specific metadata storage using additional_data hash
      describe '#set_deleted_metadata' do
        it 'stores deleted_by in additional_data', testId: '61803486' do
          h = build_folder_hierarchy
          h[:folder].soft_delete!(@agent)
          deleted_folder = @account.folders.only_deleted.find_by(id: h[:folder].id)
          expect(deleted_folder.additional_data[:deleted_by]).to eq(@agent.id)
        end
      end

      # Classification: High | Type: Happy Path | Scenario: restoring subfolder restores parent folder chain
      # Impact: validates restore_parent_folder_chain traverses ancestry to restore all deleted ancestors
      describe '#restore! restores parent folder chain' do
        it 'restores deleted parent folder when subfolder is restored', testId: '61803507' do
          h = build_folder_hierarchy(with_subfolder: true)
          h[:folder].soft_delete!(@agent)

          deleted_sub = @account.folders.only_deleted.find_by(id: h[:sub_folder].id)
          deleted_sub.restore!

          expect(@account.folders.find_by(id: h[:sub_folder].id)).to be_present
          expect(@account.folders.find_by(id: h[:folder].id)).to be_present
          expect(@account.solution_categories.find_by(id: h[:category].id)).to be_present
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: restore_parent_folder_chain skips non-existent parent
      # Impact: validates safe navigation handles nil parent_folder in ancestry chain
      describe '#restore_parent_folder_chain with missing ancestor' do
        it 'skips nil parent in ancestry chain without error' do
          h = build_folder_hierarchy(with_subfolder: true)
          # Set ancestry to point to a non-existent folder ID
          h[:sub_folder].update_column(:ancestry, '999999')
          h[:sub_folder].reload
          expect { h[:sub_folder].send(:restore_parent_folder_chain) }.not_to raise_error
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: restore_parent_folder_chain is no-op for root folder
      # Impact: validates early return when folder has no ancestry (root folder)
      describe '#restore_parent_folder_chain for root folder' do
        it 'returns nil for root folder with blank ancestry' do
          h = build_folder_hierarchy
          expect(h[:folder].send(:restore_parent_folder_chain)).to be_nil
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: include_deleted_descendants builds ancestry conditions
      # Impact: covers child_ancestry ternary (folder.ancestry.present? ? "#{folder.ancestry}/#{folder.id}" : folder.id.to_s)
      describe '.include_deleted_descendants' do
        it 'uses folder.id when folder has no ancestry (root folder)' do
          h = build_folder_hierarchy
          root = h[:folder]
          expect(root.ancestry).to be_blank
          relation = @account.folders.where(id: root.id)
          result = Solution::Folder.include_deleted_descendants(relation)
          expect(result.where(id: root.id).exists?).to be true
        end

        it 'uses ancestry/id when folder has ancestry (child folder)' do
          h = build_folder_hierarchy(with_subfolder: true)
          child = h[:sub_folder]
          expect(child.ancestry).to be_present
          relation = @account.folders.where(id: child.id)
          result = Solution::Folder.include_deleted_descendants(relation)
          expect(result.where(id: child.id).exists?).to be true
        end

        it 'uses only_deleted scope for descendant query when only_deleted is true' do
          h = build_folder_hierarchy
          root = h[:folder]
          relation = @account.folders.where(id: root.id)
          result = Solution::Folder.include_deleted_descendants(relation, only_deleted: true)
          expect(result).to be_a(ActiveRecord::Relation)
        end

        it 'returns folders unchanged when ancestry_conditions are blank' do
          empty_relation = @account.folders.none
          result = Solution::Folder.include_deleted_descendants(empty_relation)
          expect(result).to eq(empty_relation)
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: restore_parent_folder_chain skips non-deleted parent
      # Impact: validates branch where parent folder exists but is not deleted (already active)
      describe '#restore! subfolder when parent already active' do
        it 'restores subfolder without affecting active parent folder', testId: '61803507' do
          h = build_folder_hierarchy(with_subfolder: true)
          h[:sub_folder].soft_delete!(@agent)

          deleted_sub = @account.folders.only_deleted.find_by(id: h[:sub_folder].id)
          deleted_sub.restore!

          expect(@account.folders.find_by(id: h[:sub_folder].id)).to be_present
          expect(@account.folders.find_by(id: h[:folder].id)).to be_present
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: cascade_restore restores all articles in folder
      # Impact: validates folder restore cascades to all articles and subfolders
      describe '#restore! cascades to articles and subfolders' do
        it 'restores articles and subfolders when folder is restored', testId: '61803497' do
          h = build_folder_hierarchy(with_subfolder: true, with_article: true)
          h[:folder].soft_delete!(@agent)

          deleted_folder = @account.folders.only_deleted.find_by(id: h[:folder].id)
          deleted_folder.restore!

          expect(@account.folders.find_by(id: h[:folder].id)).to be_present
          expect(@account.folders.find_by(id: h[:sub_folder].id)).to be_present
          expect(@account.solution_articles.find_by(id: h[:article].id)).to be_present
        end
      end

      describe 'cascade_restore when category is nil or not deleted' do
        it 'skips category restore when category lookup returns nil' do
          h = build_folder_hierarchy(with_article: true)
          h[:folder].soft_delete!(@agent)
          deleted_folder = @account.folders.only_deleted.find_by(id: h[:folder].id)
          relation_stub = double('relation', find_by: nil)
          allow(Account.current.solution_categories).to receive(:with_deleted).and_return(relation_stub)
          expect { deleted_folder.restore! }.not_to raise_error
          expect(@account.folders.find_by(id: h[:folder].id)).to be_present
        end

        it 'skips category restore when category exists but is not deleted' do
          h = build_folder_hierarchy(with_article: true)
          h[:folder].soft_delete!(@agent)
          expect(@account.solution_categories.find_by(id: h[:category].id)).to be_present
          deleted_folder = @account.folders.only_deleted.find_by(id: h[:folder].id)
          deleted_folder.restore!
          expect(@account.folders.find_by(id: h[:folder].id)).to be_present
          expect(@account.solution_articles.find_by(id: h[:article].id)).to be_present
        end
      end

      describe 'cascade_restore with nil User.current' do
        it 'restores folder and articles with modified_by nil when User.current is nil' do
          h = build_folder_hierarchy(with_article: true)
          h[:folder].soft_delete!(@agent)
          deleted_folder = @account.folders.only_deleted.find_by(id: h[:folder].id)
          saved_user = User.current
          User.reset_current
          begin
            deleted_folder.restore!
            expect(@account.folders.find_by(id: h[:folder].id)).to be_present
            expect(@account.solution_articles.find_by(id: h[:article].id)).to be_present
          ensure
            saved_user&.make_current
          end
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: cascade_permanent_delete removes all children
      # Impact: validates permanent delete cascades to all articles and subfolders recursively
      describe '#permanent_delete! cascade with subfolder' do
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

        it 'permanently deletes subfolder and articles recursively', testId: %w(61803624 61803625) do
          h = build_folder_hierarchy(with_subfolder: true, with_article: true)
          h[:folder].soft_delete!(@agent)
          Sidekiq::Testing.inline! do
            @account.folders.only_deleted.find_by(id: h[:folder].id).permanent_delete!
          end

          expect(@account.folders.with_deleted.find_by(id: h[:folder].id)).to be_nil
          expect(@account.folders.with_deleted.find_by(id: h[:sub_folder].id)).to be_nil
          expect(@account.solution_articles.with_deleted.find_by(id: h[:article].id)).to be_nil
        end
      end

      # Classification: High | Type: Happy Path | Scenario: new_root uses with_deleted to find deleted parent
      # Impact: validates new_root resolves parent folder via with_deleted scope
      describe '#new_root with with_deleted scope' do
        it 'resolves deleted parent folder via with_deleted scope' do
          h = build_folder_hierarchy(with_subfolder: true)
          # Soft-delete parent so default scope excludes it; with_deleted is necessary
          h[:folder].soft_delete!(@agent)
          # Load fresh subfolder from DB to ensure no memoized @_new_root
          sub = @account.folders.with_deleted.find(h[:sub_folder].id)
          sub.instance_variable_set(:@_new_root, nil)
          result = sub.send(:new_root)
          expect(result).to be_present
          expect(result.category_id).to eq(h[:category].id)
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: new_root returns nil when parent does not exist
      # Impact: validates parent_folder&.root nil branch when find_by returns nil
      describe '#new_root with non-existent parent' do
        it 'returns nil when parent_id points to non-existent folder' do
          h = build_folder_hierarchy(with_subfolder: true)
          sub = h[:sub_folder]
          # Set ancestry to a non-existent ID so parent_id returns 999999
          sub.update_column(:ancestry, '999999')
          sub.reload
          sub.instance_variable_set(:@_new_root, nil)
          result = sub.send(:new_root)
          expect(result).to be_nil
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: set_deleted_metadata falls back to User.current
      # Impact: validates || fallback when deleted_by_user is nil in folder metadata
      describe '#set_deleted_metadata with nil user' do
        it 'falls back to User.current when deleted_by_user is nil' do
          h = build_folder_hierarchy
          h[:folder].soft_delete!(nil)
          deleted = @account.folders.only_deleted.find_by(id: h[:folder].id)
          expect(deleted.additional_data[:deleted_by]).to eq(User.current&.id)
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: set_deleted_metadata stores nil when User.current is nil
      # Impact: validates User.current&.id safe navigation else branch in folder metadata
      describe '#set_deleted_metadata with nil User.current' do
        it 'stores nil deleted_by when both user and User.current are nil' do
          h = build_folder_hierarchy
          saved_user = User.current
          User.reset_current
          h[:folder].soft_delete!(nil)
          deleted = @account.folders.only_deleted.find_by(id: h[:folder].id)
          expect(deleted.additional_data[:deleted_by]).to be_nil
        ensure
          saved_user&.make_current
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: deleted_at returns updated_at for deleted folder
      # Impact: validates ternary true branch in deleted_at accessor
      describe '#soft_delete! for empty folder' do
        it 'soft deletes an empty folder with no articles', testId: '61803487' do
          h = build_folder_hierarchy
          h[:folder].soft_delete!(@agent)
          expect(@account.folders.only_deleted.find_by(id: h[:folder].id)).to be_present
        end
      end

      describe '#deleted_at true branch' do
        it 'returns updated_at when folder is deleted', testId: '61803486' do
          h = build_folder_hierarchy
          h[:folder].soft_delete!(@agent)
          deleted = @account.folders.only_deleted.find_by(id: h[:folder].id)
          expect(deleted.deleted_at).to eq(deleted.updated_at)
        end
      end

      describe 'enqueue_update_all_batch_perform_in_slices with scope, includes, and batch_size' do
        it 'passes scope, includes, and batch_size to SidekiqWorker when present' do
          h = build_folder_hierarchy(with_subfolder: true, with_article: true)
          folder = h[:folder]
          enqueue_args = nil
          allow(SidekiqWorker).to receive(:enqueue) do |_worker, args|
            enqueue_args = args
            'dummy-jid'
          end
          allow(ActiveRecord::Base.connection).to receive(:transaction_open?).and_return(false)
          folder.send(:enqueue_update_all_batch_perform_in_slices, 'Solution::Folder', [folder.id], 'restore_folder_metadata', nil,
            scope: :only_deleted, includes: [:group_folder, :managing_group_folder], batch_size: 100, expected_deleted: false)
          expect(enqueue_args[:scope]).to eq(:only_deleted)
          expect(enqueue_args[:includes]).to eq([:group_folder, :managing_group_folder])
          expect(enqueue_args[:batch_size]).to eq(100)
        end
      end

      describe 'resolve_deleted_by_id with non-id object and nil User.current' do
        it 'returns nil when user_or_id does not respond to :id and User.current is nil' do
          h = build_folder_hierarchy
          saved_user = User.current
          User.reset_current
          # Pass a String - it does not respond to :id, so we hit the else branch User.current&.id
          h[:folder].soft_delete!('non-user-object')
          deleted = @account.folders.only_deleted.find_by(id: h[:folder].id)
          expect(deleted.additional_data[:deleted_by]).to be_nil
        ensure
          saved_user&.make_current
        end
      end

      describe 'UpdateAllBatchPerform worker branches' do
        it 'applies includes when worker receives args[:includes]' do
          h = build_folder_hierarchy
          h[:folder].soft_delete!(@agent)
          args = {
            klass_name: 'Solution::Folder',
            ids: [h[:folder].id],
            exec_method_name: 'restore_folder_metadata',
            params: nil,
            scope: :only_deleted,
            includes: [:group_folder, :managing_group_folder]
          }
          expect { UpdateAllBatchPerform.new.perform(args) }.not_to raise_error
        end

        it 'passes params to exec_private_method when params.present? (soft_delete_folder_metadata)' do
          h = build_folder_hierarchy
          h[:folder].soft_delete!(@agent)
          args = {
            klass_name: 'Solution::Folder',
            ids: [h[:folder].id],
            exec_method_name: 'soft_delete_folder_metadata',
            params: [@agent.id],
            scope: :only_deleted
          }
          expect { UpdateAllBatchPerform.new.perform(args) }.not_to raise_error
        end

        it 'calls exec_private_method without params when params blank (restore_folder_metadata)' do
          h = build_folder_hierarchy
          h[:folder].soft_delete!(@agent)
          args = {
            klass_name: 'Solution::Folder',
            ids: [h[:folder].id],
            exec_method_name: 'restore_folder_metadata',
            params: nil,
            scope: :only_deleted
          }
          expect { UpdateAllBatchPerform.new.perform(args) }.not_to raise_error
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: FolderBlueprint support_show renders category, counts
      # Impact: validates folder_blueprint support_show view block execution
      describe 'FolderBlueprint support_show' do
        it 'renders support_show view with category and counts' do
          h = build_folder_hierarchy(with_article: true)
          articles = h[:folder].articles
          result = Solution::FolderBlueprint.render_as_hash(h[:folder], view: :support_show, articles: articles)
          expect(result[:category]).to be_present
          expect(result).to have_key(:subfolders_count)
          expect(result).to have_key(:articles_count)
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: FolderBlueprint support_folders_articles_show renders entities
      # Impact: validates folder_blueprint support_folders_articles_show view
      describe 'FolderBlueprint support_folders_articles_show' do
        it 'renders support_folders_articles_show view with category and entities' do
          h = build_folder_hierarchy
          result = Solution::FolderBlueprint.render_as_hash(h[:folder], view: :support_folders_articles_show, entities: [])
          expect(result[:category]).to be_present
          expect(result).to have_key(:description)
          expect(result).to have_key(:name)
          expect(result).to have_key(:entities)
        end
      end
    end

    context 'in ITSM mode', account_mode: :itsm do
      it_behaves_like 'soft delete folder operations'
    end

    context 'in MSP mode', account_mode: :msp do
      before do
        global_ws = Workspace.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        global_ws&.make_current
      end

      it_behaves_like 'soft delete folder operations'
    end
  end

  describe '#folder_acl_relevant_change?' do
    it 'returns true when visibility was updated' do
      folder = @test_folder
      allow(folder).to receive(:visibility_updated?).and_return(true)
      allow(folder).to receive(:saved_change_to_workspace_id?).and_return(false)
      expect(folder.send(:folder_acl_relevant_change?)).to be true
    end

    it 'returns true when workspace_id changed' do
      folder = @test_folder
      allow(folder).to receive(:visibility_updated?).and_return(false)
      allow(folder).to receive(:saved_change_to_workspace_id?).and_return(true)
      expect(folder.send(:folder_acl_relevant_change?)).to be true
    end

    it 'returns false when neither visibility nor workspace_id changed' do
      folder = @test_folder
      allow(folder).to receive(:visibility_updated?).and_return(false)
      allow(folder).to receive(:saved_change_to_workspace_id?).and_return(false)
      expect(folder.send(:folder_acl_relevant_change?)).to be false
    end
  end

  describe '.accessible_in_portal scope' do
    it 'returns all folders when portal is nil' do
      result = Solution::Folder.accessible_in_portal(nil)
      expect(result.to_sql).not_to include('portal_access_mode')
    end

    it 'filters by portal_access_mode = :all when portal is provided' do
      portal = double('Portal', folder_accesses: double(select: []))
      allow(portal).to receive_message_chain(:folder_accesses, :select).and_return([])
      sql = Solution::Folder.accessible_in_portal(portal).to_sql
      all_mode = Solution::Folder.portal_access_modes[:all]
      expect(sql).to include(all_mode.to_s)
    end

    it 'also includes folders accessible via portal folder_accesses' do
      portal = @account.main_portal
      sql = Solution::Folder.accessible_in_portal(portal).to_sql
      expect(sql).to include('portal_accesses')
    end
  end

  describe '#accessible_in_portal?' do
    context 'when root does NOT have specific_portals_access?' do
      it 'returns true without checking portal_accesses' do
        allow(@test_folder).to receive(:root).and_return(@test_folder)
        allow(@test_folder).to receive(:specific_portals_access?).and_return(false)
        expect(@test_folder).not_to receive(:portal_accesses)
        expect(@test_folder.accessible_in_portal?).to be true
      end
    end

    context 'when root has specific_portals_access?' do
      let(:portal) { @account.main_portal }

      before do
        allow(@test_folder).to receive(:root).and_return(@test_folder)
        allow(@test_folder).to receive(:specific_portals_access?).and_return(true)
        allow(Portal).to receive(:current_or_main).and_return(portal)
      end

      it 'returns true when portal is in portal_accesses' do
        portal_accesses = double('PortalAccesses')
        allow(@test_folder).to receive(:portal_accesses).and_return(portal_accesses)
        allow(portal_accesses).to receive(:exists?).with(portal_id: portal.id).and_return(true)
        expect(@test_folder.accessible_in_portal?).to be true
      end

      it 'returns false when portal is not in portal_accesses' do
        portal_accesses = double('PortalAccesses')
        allow(@test_folder).to receive(:portal_accesses).and_return(portal_accesses)
        allow(portal_accesses).to receive(:exists?).with(portal_id: portal.id).and_return(false)
        expect(@test_folder.accessible_in_portal?).to be false
      end

      it 'resolves the current portal via Portal.current_or_main' do
        portal_accesses = double('PortalAccesses', exists?: false)
        allow(@test_folder).to receive(:portal_accesses).and_return(portal_accesses)
        expect(Portal).to receive(:current_or_main).and_return(portal)
        @test_folder.accessible_in_portal?
      end
    end
  end

  describe 'Solution::FolderBlueprint (ITSM multi-portal fields)' do
    it 'exposes portal_access_mode and portal_ids on folders_entities when flag is on' do
      allow(Account.current).to receive(:esm_multiple_portals_itsm?).and_return(true)
      folder = @test_folder
      hash = Solution::FolderBlueprint.render_as_hash(folder, view: :folders_entities, root: :folder)
      payload = hash[:folder].is_a?(Hash) ? hash[:folder] : hash
      expect(payload.keys.map(&:to_sym)).to include(:portal_access_mode, :portal_ids)
    end
  end
end
