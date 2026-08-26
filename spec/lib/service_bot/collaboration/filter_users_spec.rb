# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::Collaboration::FilterUsers do
  setup :activate_authlogic

  before { @agent.make_current }
  before_all do
    @agent.make_current
  end

  SEARCH_TERM = 'ar'

  PARAMS = { tool: ServiceBot::Collaboration::Constants::SLACK_TOOL, search_term: SEARCH_TERM }.with_indifferent_access

  QUERY_PARAMS = { realms: ServiceBot::Collaboration::Constants::SLACK_TOOL, search_term: SEARCH_TERM }

  BODY = {
    api_version: '1.0', data: { items: [{ id: '4010878632', email: 'jack.sharma@test.com', realms:
      { slack: { first_name: 'Jack', last_name: 'Sharma', display_name: 'Jack Sharma',
                 profile_image_url: 'https://avatars.slack-edge.com/2023-05-10/5244234345334_61439a1079419a60e407_48.jpg', status: '0',
                 role: '2', deleted: false, realm_user_id: 'U089MKGJK0D', version: '1' } } }], current_page: 1, has_more: false } }.with_indifferent_access

  it 'calls the search user parent api on channels' do
    stub_request(:get, ServiceBot::Collaboration::Constants::FILTER_USERS).with(query: QUERY_PARAMS).to_return(body: BODY.to_json, status: 200, headers: { content_type: 'application/json' })

    response = ServiceBot::Collaboration::FilterUsers.new(PARAMS).call
    expect(response.status).to eq(200)
    expect(response.body).to eq(BODY)
  end
end
