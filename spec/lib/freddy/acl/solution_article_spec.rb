# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Freddy::Acl::SolutionArticle do
  include SolutionsHelper

  it 'returns max 10 articles user has access to' do
    allow_any_instance_of(Account).to receive(:servicebot_hybrid_intent_enhancement?).and_return(true)
    user = add_new_user(@account, { active: true })
    response = Freddy::Acl::SolutionArticle.new(
      params: payload(
        module_type: 'solution_articles',
        user_id: user.id.to_s,
        ids: create_articles(size: 11)
      )
    ).call
    expect(response['solution_articles'].count).to eq(10)
  end

  it 'filters out private articles when mee_channel_sa_intent_disabled is true and scope is GROUP' do
    allow(Account.current).to receive(:mee_channel_sa_intent_disabled?).and_return(true)
    user = add_new_user(@account, { active: true })
    public_article = new_article(visibility: 1)
    private_article = new_article(visibility: 3)

    params = payload(
      module_type: 'solution_articles',
      user_id: user.id,
      ids: [public_article.id, private_article.id],
      scope: 'GROUP'
    )

    response = Freddy::Acl::SolutionArticle.new(params: params).call
    article_titles = response['solution_articles'].map { |a| a[:title] }

    expect(article_titles).to include('sample')
    expect(article_titles).not_to include('private')
  end

  it 'handles case when no ids or solution_article_ids are present' do
    allow(Account.current).to receive(:mee_channel_sa_intent_disabled?).and_return(false)
    user = add_new_user(@account, { active: true })

    3.times { new_article(visibility: :anyone) }

    params = payload(
      module_type: 'solution_articles',
      user_id: user.id
      )

    response = Freddy::Acl::SolutionArticle.new(params: params).call

    expect(response['solution_articles']).not_to be_empty
    expect(response['solution_articles'].size).to be <= 10
  end

  private

  def payload(module_type: nil, ids: nil, user_id: nil, solution_article_ids: nil, service_item_ids: nil, scope: nil)
    {
      'ids': ids,
      'module': module_type,
      'user_id': user_id,
      'solution_article_ids': solution_article_ids,
      'service_item_ids': service_item_ids,
      'scope': scope
    }.with_indifferent_access
  end

  def create_articles(size: 3)
    Array.new(size) { new_article.id }
  end

  def new_article(visibility: :anyone)
    create_article(
      folder_id: create_folder(
        category_id: create_category.id,
        visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[visibility]
      ).id,
      status: 2,
      title: (visibility == :private) ? 'private' : 'sample',
      description: 'sample'
    )
  end
end
