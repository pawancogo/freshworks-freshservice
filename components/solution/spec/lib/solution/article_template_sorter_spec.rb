# frozen_string_literal: true

require 'spec_helper'
require_relative '../../helpers/solution/articles_test_helper_methods'

RSpec.describe Solution::ArticleTemplateSorter, type: :unit do
  include SolutionsHelper
  include Solution::ArticlesTestHelperMethods
  include UsersHelper

  before do
    @account.make_current
    @agent.make_current
    @category = create_category
    @folder = create_folder(category_id: @category.id)
  end

  def create_template(title:, created_by:)
    Solution::ArticleTemplate.create!(
      title: title,
      description: 'Template description',
      content: '<p>Template content</p>',
      account_id: account.id,
      created_by_id: created_by.id,
      modified_by_id: created_by.id
    )
  end

  def create_article_for(template)
    create_article(folder_id: @folder.id, status: 2, art_type: 1, template_id: template.id)
  end

  def sorted_ids(sort_by:, dir:, term: nil)
    described_class.new(params: { sort_by: sort_by, dir: dir, term: term }).call.map(&:id)
  end

  it 'sorts by title asc' do
    @template1 = create_template(title: 'Zeta', created_by: @agent)
    @template2 = create_template(title: 'Alpha', created_by: @agent)
    expect(sorted_ids(sort_by: 'title', dir: 'asc')).to eq([@template2.id, @template1.id])
  end

  it 'defaults to created_at desc when sort_by blank' do
    @template1 = create_template(title: 'Older', created_by: @agent)
    @template2 = create_template(title: 'Newer', created_by: @agent)
    @template1.update_column(:created_at, 2.days.ago)
    @template2.update_column(:created_at, 1.day.ago)
    expect(sorted_ids(sort_by: '', dir: 'asc')).to eq([@template2.id, @template1.id])
  end

  it 'sorts by updated_at desc' do
    @template1 = create_template(title: 'Template A', created_by: @agent)
    @template2 = create_template(title: 'Template B', created_by: @agent)
    @template1.update_column(:updated_at, 3.days.ago)
    @template2.update_column(:updated_at, 1.day.ago)
    expect(sorted_ids(sort_by: 'updated_at', dir: 'desc')).to eq([@template2.id, @template1.id])
  end

  it 'defaults direction to desc when dir blank' do
    @template1 = create_template(title: 'Alpha', created_by: @agent)
    @template2 = create_template(title: 'Zeta', created_by: @agent)
    expect(sorted_ids(sort_by: 'title', dir: nil)).to eq([@template2.id, @template1.id])
  end

  it 'supports sort_by as string for updated_at asc' do
    @template1 = create_template(title: 'Template A', created_by: @agent)
    @template2 = create_template(title: 'Template B', created_by: @agent)
    @template1.update_column(:updated_at, 5.days.ago)
    @template2.update_column(:updated_at, 1.day.ago)
    expect(sorted_ids(sort_by: 'updated_at', dir: 'asc')).to eq([@template1.id, @template2.id])
  end

  it 'uses term search when sort_by is missing' do
    @template1 = create_template(title: 'Password Reset', created_by: @agent)
    @template2 = create_template(title: 'Onboarding', created_by: @agent)
    expect(sorted_ids(sort_by: nil, dir: nil, term: 'Password')).to eq([@template1.id])
  end

  it 'sorts by created_by name asc' do
    @template1 = create_template(title: 'Template A', created_by: @agent)
    @template2 = create_template(title: 'Template B', created_by: @agent)
    expect(sorted_ids(sort_by: 'created_by', dir: 'asc')).to eq([@template1.id, @template2.id])
  end

  it 'sorts by usage_count desc' do
    @template1 = create_template(title: 'Template A', created_by: @agent)
    @template2 = create_template(title: 'Template B', created_by: @agent)
    create_article_for(@template1)
    2.times { create_article_for(@template2) }
    expect(sorted_ids(sort_by: 'usage_count', dir: 'desc')).to eq([@template2.id, @template1.id])
  end

  it 'keeps search term filter when sorting by title' do
    @template1 = create_template(title: 'Password Reset', created_by: @agent)
    @template2 = create_template(title: 'Reset', created_by: @agent)
    expect(sorted_ids(sort_by: 'title', dir: 'asc', term: 'Password')).to eq([@template1.id])
  end

  it 'keeps term filter when sorting by usage_count' do
    @template1 = create_template(title: 'VPN Access', created_by: @agent)
    @template2 = create_template(title: 'Access Review', created_by: @agent)
    create_article_for(@template1)
    2.times { create_article_for(@template2) }
    expect(sorted_ids(sort_by: 'usage_count', dir: 'desc', term: 'VPN')).to eq([@template1.id])
  end
end
