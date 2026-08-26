# frozen_string_literal: true

require 'spec_helper'

describe Support::SearchController do
  include Solution::Constants
  include GroupHelper
  include SolutionsHelper
  include Itil::ItilModuleHelper
  include Itil::RequesterGroupHelper

  setup :activate_authlogic

  # def test_article(folder:, title:, status: :published, type: :permanent)
  #   create_article(title: title,
  #                  folder_id: folder.id, description: 'new test article',
  #                  status: STATUS_KEYS_BY_TOKEN[status],
  #                  art_type: TYPE_KEYS_BY_TOKEN[type])
  # end

  # before_all do
  #   # test category
  #   @test_category = create_category( {name: "Portal Article Search #{Faker::Name.name}", description: "#{Faker::Lorem.sentence(word_count: 3)}"} )
  #   # test category

  #   # test folder
  #   @everyone = create_folder( {name: 'visible to all', description: 'visible to all new folder', visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:everyone], category_id: @test_category.id } )
  #   @logged_users = create_folder( {name: 'visible to logged in users', description: 'visible to logged in users', visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:logged_users], category_id: @test_category.id } )
  #   @agents = create_folder( {name: 'visible to all agents', description: 'visible to all agents', visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:agents], category_id: @test_category.id } )

  #   @agent = add_test_agent(@account)
  #   @agent_group = create_group_with_agents(@account, {agent_list: [@agent.id]})
  #   @agent_group_folder = create_folder( { name: 'visible to agent_group',
  #                                          description: 'visible to agent_group',
  #                                          visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups],
  #                                          category_id: @test_category.id,
  #                                          group_folder_attributes: {
  #                                            group_ids: [@agent_group.id],
  #                                            access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
  #                                         } } )

  #   @requester_group = add_requester_group(@account)
  #   @requester_group_folder = create_folder( { name: 'visible to requester_group',
  #                                              description: 'visible to requester_group',
  #                                              visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:requester_groups],
  #                                              category_id: @test_category.id,
  #                                              group_folder_attributes: {
  #                                                requester_group_ids: [@requester_group.id],
  #                                                access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:requester_groups]
  #                                             } } )

  #   @department = create_itil_department
  #   @department_folder = create_folder( { name: 'visible to departments',
  #                                         description: 'visible to departments',
  #                                         visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:departments],
  #                                         category_id: @test_category.id,
  #                                         group_folder_attributes: {
  #                                           department_ids: [@department.id],
  #                                           access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:departments]
  #                                         } } )
  #   # test folder

  #   # test article
  #   @article_everyone = test_article(folder: @everyone, title: 'visible to all')
  #   @article_logged_users = test_article(folder: @logged_users, title: 'visible to logged_in users')
  #   @article_all_agents = test_article(folder: @agents, title: 'visible to all agents')
  #   @article_agent_group = test_article(folder: @agent_group_folder, title: 'visible to agent group')
  #   @article_requester_group = test_article(folder: @requester_group_folder, title: 'visible to requester group')
  #   @article_department_group = test_article(folder: @department_folder, title: 'visible to department group')
  #   # test article

  #   # test users
  #   @admin_agent = get_admin
  #   @agent_with_department_group = add_test_agent(@account, { group_id: @agent_group.id, department_users_attributes: {department_id: @department.id} } )
  #   @requester_with_department_group = add_new_user(@account, { requester_group_ids: @requester_group.id, department_users_attributes: {department_id: @department.id} })
  #   # test users

  #   @related_articles_keys = %w[id title external_url description]
  # end

  describe '#related_articles' do
    context 'when user is logged out' do
    end
    context 'when user is logged in' do
      context 'when folder visibility set to "everyone"' do
      end
      context 'when folder visibility set to "agents"' do
      end
      context 'when folder visibility set to "agent groups"' do
      end
      context 'when folder visibility set to "department groups"' do
      end
      context 'when folder visibility set to "requester groups"' do
      end
    end
  end
end
