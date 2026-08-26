# frozen_string_literal: true
require 'spec_helper'

describe Collaboration::Account do

  before(:each) do
    @account.features.collaboration.create
    @account.clear_account_features_cache
    @account.reload
  end

  it 'should not enqueue collab_agent_update_queue when response is 200 and feature is enabled' do
    allow_any_instance_of(Account).to receive(:deprecated_team_huddle?).and_return(true)
    allow_any_instance_of(RestClient::Request).to receive(:execute).and_return({})
    allow_any_instance_of(Hash).to receive(:code).and_return(200)
    allow_any_instance_of(Hash).to receive(:body).and_return("{}")
    expect_any_instance_of(Collaboration::Account).not_to receive(:sync_agents_to_collab)
    Collaboration::Account.new.pre_collab_enable
  end

  it 'should enqueue collab_agent_update_queue when response is 200 and feature is not enabled' do
    allow_any_instance_of(Account).to receive(:deprecated_team_huddle?).and_return(false)
    allow_any_instance_of(RestClient::Request).to receive(:execute).and_return({})
    allow_any_instance_of(Hash).to receive(:code).and_return(200)
    allow_any_instance_of(Hash).to receive(:body).and_return("{}")
    expect_any_instance_of(Collaboration::Account).to receive(:sync_agents_to_collab)
    Collaboration::Account.new.pre_collab_enable
  end

  it 'should not enqueue collab_agent_update_queue when response is 201 and feature is enabled' do
    allow_any_instance_of(Account).to receive(:deprecated_team_huddle?).and_return(true)
    allow_any_instance_of(RestClient::Request).to receive(:execute).and_return({})
    allow_any_instance_of(Hash).to receive(:code).and_return(201)
    allow_any_instance_of(Hash).to receive(:body).and_return("{}")
    expect_any_instance_of(Collaboration::Account).not_to receive(:sync_agents_to_collab)
    Collaboration::Account.new.pre_collab_enable
  end

  it 'should enqueue collab_agent_update_queue when response is 201 and feature is not enabled' do
    allow_any_instance_of(Account).to receive(:deprecated_team_huddle?).and_return(false)
    allow_any_instance_of(RestClient::Request).to receive(:execute).and_return({})
    allow_any_instance_of(Hash).to receive(:code).and_return(201)
    allow_any_instance_of(Hash).to receive(:body).and_return("{}")
    expect_any_instance_of(Collaboration::Account).to receive(:sync_agents_to_collab)
    Collaboration::Account.new.pre_collab_enable
  end

end
