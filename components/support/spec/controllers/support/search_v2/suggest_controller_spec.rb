# frozen_string_literal: true
require 'spec_helper'

describe Support::SearchV2::SuggestController do
  include SolutionsHelper
  include Itil::ItilModuleHelper

  setup :activate_authlogic

  before_all do
    Sidekiq::Testing.inline! do
      @test_category = create_category( {name: "#{Faker::Lorem.characters(number: 30)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", is_default: false} )
      @department = create_itil_department
      test_folder = create_folder( {name: "#{Faker::Lorem.characters(number: 30)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", visibility: 4,
      category_id: @test_category.id, group_folder_attributes: { department_ids: "#{@department.id}", access_type: 4 }} )
      @test_article = create_article( {title: "#{Faker::Lorem.words(number: 1).join}", description: "#{Faker::Lorem.sentence(word_count: 3)}", folder_id: test_folder.id,
      user_id: @agent.id, status: '2', art_type: '1' } )
    end
    agent_priv = Role.find_by(name: 'IT Agent')
    @sd_agent = add_agent(@account, { ticket_permission: 3, role_ids: ["#{agent_priv.id}"] })
  end

  describe 'global search' do
  end
end
