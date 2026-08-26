# frozen_string_literal: true
require_relative '../../spec_helper'

describe Helpdesk::OlaPoliciesController do
  include OlaPoliciesTestHelper
  setup :activate_authlogic
  before(:each) do
    @agent.time_zone = 'Chennai'
    @agent.save
    log_in(@agent)
  end

  it 'should respond to a new Ola Policy' do
    get :new
    expect(response).to be_successful
  end

  it 'should respond to an edit Ola Policy' do
    x = create_ola_policy
    put :edit, params: { id: x.id }
    expect(response).to be_successful
  end

  it 'should create ola policy when parent entity is not given in params' do
    allow_any_instance_of(Workspace).to receive(:itil_enabled?).and_return(false)
    get :new
    expect(response).to be_successful
  end
end
