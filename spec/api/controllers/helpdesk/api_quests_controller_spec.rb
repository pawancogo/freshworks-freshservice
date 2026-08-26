# frozen_string_literal: true
# rubocop:disable Cop/CopDisableFinder, Rails/HttpPositionalArguments

require 'spec_helper'
require Rails.root.join('spec/support/helpdesk/api_quests_helper.rb')

RSpec.describe Helpdesk::ApiQuestsController, type: :controller, v2_controller: true do
  include ApiQuestsHelper

  PER_PAGE = 30
  MIN_PER_PAGE = 1
  PAGE_NUMBER = 1
  CUSTOM_PER_PAGE = 2
  CUSTOM_PAGE_NUMBER = 2

  before do
    setup
    setup_spec
  end

  def setup_spec
    @account.reload
    @account.add_feature(:gamification)
    @account.add_feature(:gamification_enable)
    @agent.make_current
    build_user_achieved_quest
    build_quest
  end

  it 'test_index' do
    primary_workspace = Workspace.primary_workspace.make_current
    test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_problems view_tickets view_releases])
    ws_info = {
      workspace_info: [
        { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] },
        { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
      ]
    }
    agent = add_test_esm_agent(@account, ws_info)
    log_in(agent)
    get :index, controller_params(per_page: CUSTOM_PER_PAGE, page: CUSTOM_PAGE_NUMBER, workspace_id: Workspace.primary_workspace.display_id)
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    items = all_quests.paginate(per_page: CUSTOM_PER_PAGE, page: CUSTOM_PAGE_NUMBER)
    expect(JSON.parse(response.body)).to match_json_expression(Helpdesk::QuestBlueprint.render_as_json(items, view: :private_api_index, root: :quests, meta: ListMetaBuilder.new(items)))
  end

  it 'test_index_with_unachieved_filter' do
    count = [unachieved_quest.length, PER_PAGE].min
    get :index, controller_params(filter: 'unachieved', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    items = unachieved_quest.paginate(per_page: count, page: PAGE_NUMBER)
    expect(JSON.parse(response.body)).to match_json_expression(Helpdesk::QuestBlueprint.render_as_json(items, view: :private_api_index, root: :quests, meta: ListMetaBuilder.new(items)))
  end

  it 'test_index_with_invalid_filter' do
    get :index, controller_params(filter: Faker::Lorem.characters(number: 12), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('filter', 'Invalid filter value')])
  end

  it 'test_index_without_gamification_feature' do
    @account.remove_feature(:gamification)
    @account.remove_feature(:gamification_enable)
    get :index, controller_params
    expect(response).to have_http_status(403)
    expect(JSON.parse(response.body)).to match_json_expression(request_error_pattern('require_feature', feature: 'Gamification,Gamification Enable'))
  end
end
