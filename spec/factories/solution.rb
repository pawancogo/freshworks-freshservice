# frozen_string_literal: true
FactoryBot.define do
  factory :solution_categories, class: Solution::Category do
    name { "TestingSolutionCategory" }
    description { "Test for Solution Categories" }
    is_default { true }
  end

  factory :solution_folders, class: Solution::Folder do
    name { "TestingSolutionCategoryFolder" }
    description { "Test for Solution Categories Folders" }
    visibility { 1 }
  end

  factory :solution_articles, class: Solution::Article do
    title { "TestingSolutionCategoryFolder" }
    description { "test article" }
    folder_id { 1 }
    status { 2 }
    art_type { 1 }
  end

  factory :solution_article_versions, class: Solution::ArticleVersion do
    title { "TestingSolutionArticleVersion" }
    description { "test article" }
    status { 2 }
  end

  factory :solution_article_template, class: Solution::ArticleTemplate do
    title { "TestingSolutionArticleTemplate" }
    description { "test article template" }
    content { "<p>Template content</p>" }
    account_id { Account.current.id }
    created_by { User.current }
    modified_by { User.current }
  end
end
