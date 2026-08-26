# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  view_solutions do
    resource :"solution/articles_v2", only: [:show, :index, :increment_insert_count, :unhelpful_articles, :search, :meta, :filter], visible_to: [:business_agent]
    resource :"solution/folders_v2", only: [:index, :show, :autocomplete, :parent_path, :sub_folders, :meta], visible_to: [:business_agent]
    resource :"solution/categories_v2", only: [:show, :index], visible_to: [:business_agent]
    resource :"solution/approval", only: [:update, :index], visible_to: [:business_agent]
    resource :"solution/entity", only: [:index], visible_to: [:business_agent]
    resource :"solution/article_template", only: [:index, :show, :search], visible_to: [:business_agent]
    resource :"solution/trash", only: [:meta], visible_to: [:business_agent]
  end

  publish_solution do
    resource :"solution/articles_v2", only: [:create], visible_to: [:business_agent]
    resource :"solution/articles_v2", only: [:update, :reorder, :bulk_update_user_id, :bulk_update_status, :bulk_update_folder_id, :send_for_approval, :outdate_child_articles, :clone], owned_by:
                                  { scoper: :solution_articles }, visible_to: [:business_agent]
    resource :"solution/approval", only: [:approve_and_publish], owned_by: { scoper: :solution_articles }, visible_to: [:business_agent]
    resource :"solution/inline_image", only: [:create], owned_by: { scoper: :solution_articles }, visible_to: [:business_agent]
    resource :'solution/cue', only: [:search_articles], visible_to: [:business_agent]
    resource :"solution/article_version", only: [:index, :show, :update, :restore], visible_to: [:business_agent]
  end

  solution_article_generator do
    resource :"solution/articles_v2", only: [:generate], visible_to: [:business_agent]
    resource :"gen_ai", only: [:rts_message], visible_to: [:business_agent]
  end

  ai_solution_article_generator do
    resource :"solution/articles_v2", only: [:generate], visible_to: [:business_agent]
    resource :"gen_ai", only: [:rts_message], visible_to: [:business_agent]
  end

  delete_solution do
    resource :"solution/articles_v2", only: [:destroy, :reset_ratings, :bulk_delete, :permanent_delete, :restore, :bulk_restore], owned_by: { scoper: :solution_articles }, visible_to: [:business_agent]
  end

  manage_solutions do
    resource :"solution/config", only: [:update, :index], visible_to: [:business_agent]
    resource :"solution/categories_v2", only: [:create, :destroy, :update, :reorder, :permanent_delete, :restore], visible_to: [:business_agent]
    resource :"solution/folders_v2", only: [:create, :update, :destroy, :reorder, :parent_path, :sub_folders, :permanent_delete, :restore], visible_to: [:business_agent]
  end

  view_manage_knowledge_cues do
    resource :'solution/cue', visible_to: [:business_agent]
  end

  publish_article_template do
    resource :"solution/article_template", only: [:create, :update], visible_to: [:business_agent]
  end

  delete_article_template do
    resource :"solution/article_template", only: [:destroy, :bulk_delete], visible_to: [:business_agent]
  end
end
