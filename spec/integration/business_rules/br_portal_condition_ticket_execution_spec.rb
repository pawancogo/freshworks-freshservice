# frozen_string_literal: true

require_relative '../../integration_spec_helper'

# Server-side ticket business rules strip portal conditions (see BusinessRules::Executor::Base#remove_portal_conditions)
# and evaluate remaining ticket conditions. Portal is still honored in the agent UI executor.

RSpec.describe 'Ticket business rules — portal condition with other conditions (server execution)', type: :request do
  include PortalApiHelpers
  include BusinessRuleHelper
  include Integration::Core::TicketApiHelper

  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:api_headers) do
    {
      'Authorization' => generate_authorization_header(user),
      'Content-Type' => 'application/json'
    }
  end

  before do
    setup_portal_assumptions
    setup_multiple_portals_account
    make_account_current do
      enable_feature(:business_rules)
      Workspace.primary_workspace.make_current
    end
  end

  after do
    make_account_current do
      Account.current.business_rules.destroy_all
    end
  end

  def main_portal_id
    make_account_current { Account.current.main_portal_from_cache.id }
  end

  def mandate_description_rule!(condition_data)
    create_business_rule(
      name: "Portal mix #{SecureRandom.hex(4)}",
      workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
      rule_data: {
        condition_data: condition_data,
        action_data: { action: [{ name: ['description_html'], property: 'mandate' }] }
      }
    )
  end

  it 'with ALL: after stripping portal, remaining conditions still gate mandate (portal + status)', testID: 'TC-61822985' do
    mandate_description_rule!(
      all: [
        { 'name' => 'portal', 'operator' => 'is', 'value' => main_portal_id.to_s, 'evaluate_on' => 'system' },
        { 'name' => 'status', 'operator' => 'is', 'value' => '2', 'evaluate_on' => 'ticket' }
      ]
    )

    create_ticket(
      subject: "BR portal+status #{SecureRandom.hex(4)}",
      description: nil,
      email: user.email,
      status: 2,
      priority: 1,
      headers: api_headers
    )
    expect(response).to have_http_status(:bad_request)

    create_ticket(
      subject: "BR portal+status skip #{SecureRandom.hex(4)}",
      description: nil,
      email: user.email,
      status: 3,
      priority: 1,
      headers: api_headers
    )
    expect(response).to have_http_status(:created)
  end

  it 'with ANY: after stripping portal, remaining conditions still gate mandate (portal + priority)', testID: 'TC-61822985' do
    mandate_description_rule!(
      any: [
        { 'name' => 'portal', 'operator' => 'is', 'value' => main_portal_id.to_s, 'evaluate_on' => 'system' },
        { 'name' => 'priority', 'operator' => 'is', 'value' => '4', 'evaluate_on' => 'ticket' }
      ]
    )

    create_ticket(
      subject: "BR portal any pri #{SecureRandom.hex(4)}",
      description: nil,
      email: user.email,
      status: 2,
      priority: 4,
      headers: api_headers
    )
    expect(response).to have_http_status(:bad_request)

    create_ticket(
      subject: "BR portal any pri skip #{SecureRandom.hex(4)}",
      description: nil,
      email: user.email,
      status: 2,
      priority: 1,
      headers: api_headers
    )
    expect(response).to have_http_status(:created)
  end
end
