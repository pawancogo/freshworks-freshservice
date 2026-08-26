module SolutionsHelper

  # Unique names avoid flaky RecordNotUnique on index_sol_ctg_on_acc_and_ws_and_name when combining
  # before_all-shared rows, soft-deleted rows (still indexed), and repeated Faker sentences.
  def unique_solution_category_name(prefix = 'category')
    "#{prefix}-#{SecureRandom.hex(8)}"
  end

  def create_category(params = {})
    test_category = FactoryBot.build(:solution_categories, name: params[:name] || Faker::Lorem.characters(number: 30),
              description: params[:description] || Faker::Lorem.sentence(word_count: 3), is_default: params[:is_default] || false)
    test_category.workspace_id = params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    test_category.account_id = @account.id
    test_category.save(validate: false)
    test_category
  end

  def create_folder(params = {})
    test_folder = FactoryBot.build(:solution_folders, 
      name: params[:name] || Faker::Name.name,
      description: params[:description] || Faker::Lorem.sentence(word_count: 3),
      visibility: params[:visibility] || Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone],
      category_id: params[:category_id], parent_id: params[:parent_id] || nil
    )
    test_folder.is_default = params[:is_default] || false
    test_folder.workspace_id = params[:workspace_id] if params[:workspace_id]
    test_folder.approval_settings = params[:approval_settings]
    test_folder.account_id = @account.id
    test_folder.ancestry = params[:parent_folder_id]&.to_s
    test_folder.applicable_to_workspace_ids = params[:applicable_to_workspace_ids] if params[:applicable_to_workspace_ids]
    test_folder.save(validate: false)
    test_folder.update(group_folder_attributes: params[:group_folder_attributes]) if params[:group_folder_attributes]
    test_folder.update(managing_group_folder_attributes: params[:managing_group_folder_attributes]) if params[:managing_group_folder_attributes]
    test_folder
  end

  def create_article(params = {})
    test_article = FactoryBot.build(:solution_articles, :title => params[:title] || Faker::Lorem.characters(number: 30),
                                     :description => params[:description] || Faker::Lorem.sentence(word_count: 3),
                                     :folder_id => params[:folder_id], :status => params[:status],
                                     :art_type => params[:art_type])
    test_article.account_id = @account.id
    test_article.workspace_id = params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    if params[:attachments]
      test_article.attachments.build(:content => params[:attachments][:resource], 
                                    :description => params[:attachments][:description], 
                                    :account_id => test_article.account_id)
    end
    test_article.user_id = params[:user_id] || @agent.id
    test_article.language = params[:language]
    test_article.parent_id = params[:parent_id]
    test_article.source = params[:source] || 1
    test_article.template_id = params[:template_id] if params[:template_id] && test_article.respond_to?(:template_id=)
    test_article.save(validate: false)
    test_article
  end

  def create_article_version(params = {})
  test_article_version = FactoryBot.build(:solution_article_versions, title: params[:article].title || Faker::Lorem.characters(number: 30),
                                     description: params[:article].description || Faker::Lorem.sentence(word_count: 3),
                                     article_id: params[:article].id, status: params[:status],
                                     created_by: params[:agent], updated_by: params[:agent],
                                     additional_data: params[:additional_data])
  test_article_version.account_id = @account.id
  test_article_version.save(validate: false)
  test_article_version
  end

  def quick_create_article
    create_article(status: 2, folder_id: create_folder(category_id: create_category.id).id, art_type: 1, source: 1)
  end

  def create_child_article(params = {})
    parent_article = create_article(params)
    create_article(status: 2, folder_id: parent_article.folder_id, language: 'fr', parent_id: parent_article.id)
  end

  def solutions_incremented? article_size
    @account.reload
    @account.solution_articles.size.should eql article_size+1
  end

  def create_solution_article
    solution_category = create_category( {:name => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :is_default => false} )
    solution_folder = create_folder( {:name => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :visibility => 1,
      :category_id => solution_category.id } )
    solution_article = create_article({:title => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :folder_id => solution_folder.id,
      :user_id => @agent.id, :status => "2", :art_type => "1" })
    solution_article
  end

  def create_soft_deleted_article(user: @agent, deleted_by: @user || @agent)
    category = create_category(name: unique_solution_category_name('soft_deleted_article'), description: Faker::Lorem.sentence(word_count: 3), is_default: false)
    folder = create_folder(name: Faker::Lorem.sentence(word_count: 2), description: Faker::Lorem.sentence(word_count: 3), visibility: 1, category_id: category.id)
    article = create_article(title: Faker::Lorem.sentence(word_count: 3), description: Faker::Lorem.sentence(word_count: 3), folder_id: folder.id, user_id: user.id, status: '2', art_type: '1')
    article.soft_delete!(deleted_by)
    article
  end

  def create_helpdesk_tag_uses(article_id)
    tag = FactoryBot.build(:tag)
    tag.save!
    tag_uses = FactoryBot.build(:tag_uses)
    tag_uses.tag_id = tag.id
    tag_uses.taggable_type = "Solution::Article"
    tag_uses.taggable_id = article_id
    tag_uses.save!
    tag_uses
  end

  def create_approval_for_article(article)
    approval = article.approvals.build
    approval.user_id = article.user_id
    approval.member_id = article.folder.approval_settings[:approver_ids][0]
    approval.approval_status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
    approval.approval_type = article.folder.approval_settings[:approval_type]
    article.approval_status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
    article.save(validate: false)
  end

  def enable_approvals_feature
    @account.reset_feature_from_cache_variable
    @account.features.solution_approvals.create
  end

  def disable_approvals_feature
    @account.features.solution_approvals.destroy
    @account.reset_feature_from_cache_variable
  end

  def enable_kbase_multilingual_feature
    add_supported_languages
    @account.reset_feature_from_cache_variable
    @account.features.kbase_multilingual.create
  end

  def disable_kbase_multilingual_feature
    remove_supported_languages
    @account.features.kbase_multilingual.destroy
    @account.reset_feature_from_cache_variable
  end

  def add_supported_languages
    supported_languages = %w(fr es)
    @account.account_additional_settings[:supported_languages] = supported_languages
    @account.account_additional_settings.save(validate: false)
  end

  def remove_supported_languages
    @account.account_additional_settings[:supported_languages] = nil
    @account.account_additional_settings.save(validate: false)
  end

  def delete_all_solutions
    Solution::Article.delete_all
    Solution::Folder.delete_all
    Solution::Category.delete_all
  end
end
