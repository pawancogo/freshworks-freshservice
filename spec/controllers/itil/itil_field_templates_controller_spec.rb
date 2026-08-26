require 'spec_helper'

describe Itil::FieldTemplatesController do 
  setup :activate_authlogic
  include WorkspaceHelper

  before(:each) do
    log_in(@agent)
  end

  it "hide ticket type" do
    $redis_others.set((Itil::RedisKeys::SHOW_TICKET_TYPE % {account_id: @account.id}), true)
    put :hide_ticket_type
    $redis_others.get((Itil::RedisKeys::SHOW_TICKET_TYPE % {account_id: @account.id})).should be_eql(nil)
    Helpdesk::TicketField.find_by(field_type: "default_ticket_type", account_id: @account.id).visible_in_portal.should be_eql(false)
  end

  it 'when custom field time entries is enabled' do
    get :index
    expect(response).to be_successful
    response.should render_template "itil/field_templates/index"
  end

  it 'when task custom field feature is enabled' do
    get :index
    expect(response).to be_successful
    expect(response.body).to match('Ticket Fields')
    expect(response.body).to match('Problem Fields')
    expect(response.body).to match('Change Fields')
    expect(response.body).to match('Release Fields')
  end

  it 'validate_path cases' do
    request.env["PATH_INFO"] = "/ws/#{Workspace.current.display_id}/admin/templates/form_fields"
    get :index
    assert_response(302)
  end
end
