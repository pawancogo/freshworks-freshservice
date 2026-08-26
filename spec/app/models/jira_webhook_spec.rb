# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Integrations::JiraWebhook do
  include JiraTestHelper
  include IntegrationsTestHelper
  include Ticket::TicketsTestHelper
  include UsersHelper

  before do
    @agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    jira_app_setup
    local_ticket = create_ticket
    @integrated_resource = FactoryBot.build(:integrated_resource, installed_application_id: @app.id,
                  remote_integratable_id: 'AIS-1234', local_integratable_id: local_ticket.display_id,
                  local_integratable_type: 'Helpdesk::Ticket', account_id: @account.id)
    @integrated_resource.save!
  end

  it 'intialise webhooks for changelog' do
    params = {'webhookEvent' => 'jira:issue_updated', 'timestamp' => Time.now.to_i, 'changelog' => {
        'id' => '10300', 'items' => [
          {'field' => 'resolution', 'fieldtype' => 'jira', 'fieldId' => 'resolution', 'from' => nil, 'fromString' => nil, 'to' => '10000', 'toString' => 'Done'},
          {'field' => 'status', 'fieldtype' => 'jira', 'fieldId' => 'status', 'from' => '10001', 'fromString' => 'Selected for Development', 'to' => '10002', 'toString' => 'Done'}
        ]
      }}
    jira_webhook = Integrations::JiraWebhook.new(params, nil, {})
    expect(jira_webhook.params['updated_entity_type']).to(eq('issue'))
  end

  it 'intialise webhooks for comment' do
    params = {'webhookEvent' => 'jira:issue_updated', 'timestamp' => Time.now.to_i, 'comment' => {}}
    jira_webhook = Integrations::JiraWebhook.new(params, nil, {})
    expect(jira_webhook.params['updated_entity_type']).to(eq('comment'))
  end

  it 'register webhooks' do
    allow_any_instance_of(Integrations::Jira::Api).to receive(:make_rest_call).and_return({status: 200, text: 'registered'})
    jira_webhook = Integrations::JiraWebhook.new(@app, {}, {})
    jira_data = jira_webhook.register_webhooks
    expect(jira_data[:text]).to(eq('registered'));
  end

  it 'delete webhooks' do
    data = [{ 'url' => '/localhost.freshgenie.com/integrations/jira_issue/notify/1',
     'self' => '/localhost.freshgenie.com/integrations/jira_issue/notify/1' }]
    allow_any_instance_of(Integrations::Jira::Api).to receive(:make_rest_call).and_return(
        {status: 200, text: 'deleted', json_data: data}
    )
    jira_webhook = Integrations::JiraWebhook.new(@app, {}, {})
    res_data = jira_webhook.delete_webhooks
    expect(res_data).to(eq(data));
  end

  it 'create webhooks' do
    data = [{ 'url' => '/localhost.freshgenie.com/integrations/jira_issue/notify/1',
     'self' => '/localhost.freshgenie.com/integrations/jira_issue/notify/1' }]
    allow_any_instance_of(Integrations::Jira::Api).to receive(:make_rest_call).and_return(
        {status: 200, text: 'deleted', json_data: data},
        {status: 200, text: 'registered', json_data: data}
    )
    jira_webhook = Integrations::JiraWebhook.new(@app, {}, {})
    res_data = jira_webhook.create_webhooks
    expect(res_data[:text]).to(eq('registered'));
  end

  it 'check whether the notify_values is having add_public_note_in_change when the module is change and request for change feature is present' do
    allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
    allow_any_instance_of(Account).to receive(:features_included?).with(:request_for_change).and_return(true)
    jira_configs = jira_app_configs({ itil_problem_status_sync: 'update_jira_status', itil_change_status_sync: 'update_jira_status', itil_release_status_sync: 'update_jira_status', itil_comment_sync: 'add_comment_in_jira', jira_itil_problem_status_sync: 'update_status_in_problem', jira_itil_change_status_sync: 'update_status_in_change', jira_itil_release_status_sync: 'update_status_in_release', jira_comment_sync_in_problem: 'add_note_in_problem', jira_comment_sync_in_change: 'add_note_in_change', jira_comment_sync_in_release: 'add_note_in_release', fd_status_sync: 'update_jira_status', fd_comment_sync: 'add_comment_in_jira', jira_status_sync: 'update_status_in_fd', jira_comment_sync: 'Persist scope from JIRA', exclude_attachment_sync: '0'})
    jira_app_setup(jira_configs)
    params = { 'timestamp' => Time.now.to_i, 'webhookEvent' => 'comment_created',
      'comment' => {
        'id' => '36950',
        'body' => 'adding comment with prestaging branch in stack',
        'updateAuthor' => { 'displayName' => 'admin admin', 'active' => true },
        'created' => '2024-11-22T11:01:47.502+0530',
        'updated' => '2024-11-22T11:01:47.502+0530',
        'jsdPublic' => true
      }
    }
    jira_webhook = Integrations::JiraWebhook.new(params)
    notify_values = jira_webhook.update_local(@app, @integrated_resource.remote_integratable_id, 'AIS-1234')
    expected_notify_values = %w[add_public_note_in_change add_note_in_release add_note_in_problem add_public_note_in_fd]
    expected_notify_values.each do |value|
      expect(notify_values.include?(value)).to be_truthy, "Expected value #{value} not found in notify_values"
    end
  end

  it 'check whether the notify_value is having private note for when the module is change and request for change is not present' do
    allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
    allow_any_instance_of(Account).to receive(:features_included?).with(:request_for_change).and_return(false)
    jira_configs = jira_app_configs({ itil_problem_status_sync: 'update_jira_status', itil_change_status_sync: 'update_jira_status', itil_release_status_sync: 'update_jira_status', itil_comment_sync: 'add_comment_in_jira', jira_itil_problem_status_sync: 'update_status_in_problem', jira_itil_change_status_sync: 'update_status_in_change', jira_itil_release_status_sync: 'update_status_in_release', jira_comment_sync_in_change: 'add_note_in_change', jira_comment_sync_in_release: 'add_note_in_release', fd_status_sync: 'update_jira_status', fd_comment_sync: 'add_comment_in_jira', jira_status_sync: 'update_status_in_fd', jira_comment_sync: 'Persist scope from JIRA', exclude_attachment_sync: '0'})
    jira_app_setup(jira_configs)
    params = { 'timestamp' => Time.now.to_i, 'webhookEvent' => 'comment_created',
      'comment' => {
        'id' => '36950',
        'body' => 'adding comment with prestaging branch in stack',
        'updateAuthor' => { 'displayName' => 'admin admin', 'active' => true },
        'created' => '2024-11-22T11:01:47.502+0530',
        'updated' => '2024-11-22T11:01:47.502+0530',
        'jsdPublic' => true
      }
    }
    jira_webhook = Integrations::JiraWebhook.new(params)
    notify_values = jira_webhook.update_local(@app, @integrated_resource.remote_integratable_id, 'AIS-1234')
    expected_notify_values = %w[add_note_in_change add_note_in_release add_public_note_in_fd]
    expected_notify_values.each do |value|
      expect(notify_values.include?(value)).to be_truthy, "Expected value #{value} not found in notify_values"
    end
    expect(notify_values.include?('add_note_in_problem')).to be_falsey
  end

  it 'should not have pcr related values in notify_values if the account is not having itil_modules feature' do
    allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
    allow_any_instance_of(Account).to receive(:features_included?).with(:itil_modules).and_return(false)
    jira_configs = jira_app_configs({ itil_problem_status_sync: 'update_jira_status', itil_change_status_sync: 'update_jira_status', itil_release_status_sync: 'update_jira_status', itil_comment_sync: 'add_comment_in_jira', jira_itil_problem_status_sync: 'update_status_in_problem', jira_itil_change_status_sync: 'update_status_in_change', jira_itil_release_status_sync: 'update_status_in_release', jira_comment_sync_in_change: 'add_note_in_change', jira_comment_sync_in_release: 'add_note_in_release', fd_status_sync: 'update_jira_status', fd_comment_sync: 'add_comment_in_jira', jira_status_sync: 'update_status_in_fd', jira_comment_sync: 'Persist scope from JIRA', exclude_attachment_sync: '0'})
    jira_app_setup(jira_configs)
    params = { 'timestamp' => Time.now.to_i, 'webhookEvent' => 'comment_created',
      'comment' => {
        'id' => '36950',
        'body' => 'adding comment with prestaging branch in stack',
        'updateAuthor' => { 'displayName' => 'admin admin', 'active' => true },
        'created' => '2024-11-22T11:01:47.502+0530',
        'updated' => '2024-11-22T11:01:47.502+0530',
        'jsdPublic' => true
      }
    }
    jira_webhook = Integrations::JiraWebhook.new(params)
    notify_values = jira_webhook.update_local(@app, @integrated_resource.remote_integratable_id, 'AIS-1234')
    unexpected_notify_values = %w[add_note_in_change add_note_in_release add_note_in_problem]
    unexpected_notify_values.each do |value|
      expect(notify_values.include?(value)).to be_falsey, "Unexpected value #{value} found in notify_values"
    end
    expect(notify_values.include?('add_public_note_in_fd')).to be_truthy
  end

  it 'should have add_status_as_public_note if the jira status sync is set to add_status_as_public_note' do
    allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
    allow_any_instance_of(Account).to receive(:features_included?).with(:request_for_change).and_return(true)
    jira_configs = jira_app_configs({ itil_problem_status_sync: 'update_jira_status', itil_change_status_sync: 'update_jira_status', itil_release_status_sync: 'update_jira_status', itil_comment_sync: 'add_comment_in_jira', jira_itil_problem_status_sync: 'add_status_as_note_in_problem', jira_itil_change_status_sync: 'add_status_as_note_in_change', jira_itil_release_status_sync: 'add_status_as_note_in_release', jira_comment_sync_in_problem: 'add_note_in_problem', jira_comment_sync_in_change: 'add_note_in_change', jira_comment_sync_in_release: 'add_note_in_release', fd_status_sync: 'update_jira_status', fd_comment_sync: 'add_comment_in_jira', jira_status_sync: 'add_status_as_public_note_in_fd', jira_comment_sync: 'Persist scope from JIRA', exclude_attachment_sync: '0'})
    jira_app_setup(jira_configs)
    params = {'webhookEvent' => 'jira:issue_updated', 'timestamp' => Time.now.to_i, 'changelog' => {
      'id' => '10300', 'items' => [
        {'field' => 'resolution', 'fieldtype' => 'jira', 'fieldId' => 'resolution', 'from' => nil, 'fromString' => nil, 'to' => '10000', 'toString' => 'Done'},
        {'field' => 'status', 'fieldtype' => 'jira', 'fieldId' => 'status', 'from' => '10001', 'fromString' => 'Selected for Development', 'to' => '10002', 'toString' => 'Done'}
      ]
    }}
    jira_webhook = Integrations::JiraWebhook.new(params)
    notify_values = jira_webhook.update_local(@app, @integrated_resource.remote_integratable_id, 'AIS-1234')
    expected_notify_values = %w[add_status_as_public_note_in_fd add_status_as_note_in_problem add_status_as_public_note_in_change add_status_as_note_in_release]
    expected_notify_values.each do |value|
      expect(notify_values.include?(value)).to be_truthy, "Expected value #{value} not found in notify_values"
    end
    expect(notify_values.include?('add_status_as_note_in_change')).to be_falsey
  end

  it 'should have add_status_as_note_in_change if the jira status sync is set to add_status_as_private_note' do
    allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
    allow_any_instance_of(Account).to receive(:features_included?).with(:request_for_change).and_return(true)
    jira_configs = jira_app_configs({ itil_problem_status_sync: 'update_jira_status', itil_change_status_sync: 'update_jira_status', itil_release_status_sync: 'update_jira_status', itil_comment_sync: 'add_comment_in_jira', jira_itil_problem_status_sync: 'add_status_as_note_in_problem', jira_itil_change_status_sync: 'add_status_as_note_in_change', jira_itil_release_status_sync: 'add_status_as_note_in_release', jira_comment_sync_in_problem: 'add_note_in_problem', jira_comment_sync_in_change: 'add_note_in_change', jira_comment_sync_in_release: 'add_note_in_release', fd_status_sync: 'update_jira_status', fd_comment_sync: 'add_comment_in_jira', jira_status_sync: 'add_status_as_private_note_in_fd', jira_comment_sync: 'Persist scope from JIRA', exclude_attachment_sync: '0'})
    jira_app_setup(jira_configs)
    params = {'webhookEvent' => 'jira:issue_updated', 'timestamp' => Time.now.to_i, 'changelog' => {
      'id' => '10300', 'items' => [
        {'field' => 'resolution', 'fieldtype' => 'jira', 'fieldId' => 'resolution', 'from' => nil, 'fromString' => nil, 'to' => '10000', 'toString' => 'Done'},
        {'field' => 'status', 'fieldtype' => 'jira', 'fieldId' => 'status', 'from' => '10001', 'fromString' => 'Selected for Development', 'to' => '10002', 'toString' => 'Done'}
      ]
    }}
    jira_webhook = Integrations::JiraWebhook.new(params)
    notify_values = jira_webhook.update_local(@app, @integrated_resource.remote_integratable_id, 'AIS-1234')
    expected_notify_values = %w[add_status_as_private_note_in_fd add_status_as_note_in_problem add_status_as_note_in_change add_status_as_note_in_release]
    expected_notify_values.each do |value|
      expect(notify_values.include?(value)).to be_truthy, "Expected value #{value} not found in notify_values"
    end
    expect(notify_values.include?('add_status_as_public_note_in_change')).to be_falsey
  end

  it 'should not have add_status_as_note_in_change if the config value is nil' do
    allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
    allow_any_instance_of(Account).to receive(:features_included?).with(:request_for_change).and_return(true)
    jira_configs = jira_app_configs({ itil_problem_status_sync: 'update_jira_status', itil_change_status_sync: 'update_jira_status', itil_release_status_sync: 'update_jira_status', itil_comment_sync: 'add_comment_in_jira', jira_itil_problem_status_sync: 'add_status_as_note_in_problem',
    jira_itil_release_status_sync: 'add_status_as_note_in_release', jira_comment_sync_in_problem: 'add_note_in_problem', jira_comment_sync_in_change: 'add_note_in_change', jira_comment_sync_in_release: 'add_note_in_release', fd_status_sync: 'update_jira_status', fd_comment_sync: 'add_comment_in_jira', jira_status_sync: 'add_status_as_private_note_in_fd', jira_comment_sync: 'Persist scope from JIRA', exclude_attachment_sync: '0'})
    jira_app_setup(jira_configs)
    params = {'webhookEvent' => 'jira:issue_updated', 'timestamp' => Time.now.to_i, 'changelog' => {
      'id' => '10300', 'items' => [
        {'field' => 'resolution', 'fieldtype' => 'jira', 'fieldId' => 'resolution', 'from' => nil, 'fromString' => nil, 'to' => '10000', 'toString' => 'Done'},
        {'field' => 'status', 'fieldtype' => 'jira', 'fieldId' => 'status', 'from' => '10001', 'fromString' => 'Selected for Development', 'to' => '10002', 'toString' => 'Done'}
      ]
    }}
    jira_webhook = Integrations::JiraWebhook.new(params)
    notify_values = jira_webhook.update_local(@app, @integrated_resource.remote_integratable_id, 'AIS-1234')
    expected_notify_values = %w[add_status_as_private_note_in_fd add_status_as_note_in_problem add_status_as_note_in_release]
    expected_notify_values.each do |value|
      expect(notify_values.include?(value)).to be_truthy, "Expected value #{value} not found in notify_values"
    end
    expect(notify_values.include?('add_status_as_public_note_in_change')).to be_falsey
    expect(notify_values.include?('add_status_as_note_in_change')).to be_falsey
  end

  it 'should not have pcr related status to comment sync values if the itil_modules is not present' do
    allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
    allow_any_instance_of(Account).to receive(:features_included?).with(:itil_modules).and_return(false)
    jira_configs = jira_app_configs({ itil_problem_status_sync: 'update_jira_status', itil_change_status_sync: 'update_jira_status', itil_release_status_sync: 'update_jira_status', itil_comment_sync: 'add_comment_in_jira', jira_itil_problem_status_sync: 'add_status_as_note_in_problem', jira_itil_change_status_sync: 'add_status_as_note_in_change', jira_itil_release_status_sync: 'add_status_as_note_in_release', jira_comment_sync_in_problem: 'add_note_in_problem', jira_comment_sync_in_change: 'add_note_in_change', jira_comment_sync_in_release: 'add_note_in_release', fd_status_sync: 'update_jira_status', fd_comment_sync: 'add_comment_in_jira', jira_status_sync: 'add_status_as_public_note_in_fd', jira_comment_sync: 'Persist scope from JIRA', exclude_attachment_sync: '0'})
    jira_app_setup(jira_configs)
    params = {'webhookEvent' => 'jira:issue_updated', 'timestamp' => Time.now.to_i, 'changelog' => {
      'id' => '10300', 'items' => [
        {'field' => 'resolution', 'fieldtype' => 'jira', 'fieldId' => 'resolution', 'from' => nil, 'fromString' => nil, 'to' => '10000', 'toString' => 'Done'},
        {'field' => 'status', 'fieldtype' => 'jira', 'fieldId' => 'status', 'from' => '10001', 'fromString' => 'Selected for Development', 'to' => '10002', 'toString' => 'Done'}
      ]
    }}
    jira_webhook = Integrations::JiraWebhook.new(params)
    notify_values = jira_webhook.update_local(@app, @integrated_resource.remote_integratable_id, 'AIS-1234')
    unexpected_notify_values = %w[add_status_as_note_in_problem add_status_as_public_note_in_change add_status_as_note_in_release add_status_as_note_in_change]
    unexpected_notify_values.each do |value|
      expect(notify_values.include?(value)).to be_falsey, "Unexpected value #{value} found in notify_values"
    end
    expect(notify_values.include?('add_status_as_public_note_in_fd')).to be_truthy
  end

  it 'should not have jira_status_sync value if the jira status sync is not set' do
    allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
    allow_any_instance_of(Account).to receive(:features_included?).with(:request_for_change).and_return(true)
    jira_configs = jira_app_configs({ itil_problem_status_sync: 'update_jira_status', itil_change_status_sync: 'update_jira_status', itil_release_status_sync: 'update_jira_status', itil_comment_sync: 'add_comment_in_jira', jira_itil_problem_status_sync: 'add_status_as_note_in_problem', jira_itil_change_status_sync: 'add_status_as_note_in_change', jira_itil_release_status_sync: 'add_status_as_note_in_release', jira_comment_sync_in_problem: 'add_note_in_problem', jira_comment_sync_in_change: 'add_note_in_change', jira_comment_sync_in_release: 'add_note_in_release', fd_status_sync: 'update_jira_status', fd_comment_sync: 'add_comment_in_jira', jira_comment_sync: 'Persist scope from JIRA', exclude_attachment_sync: '0'})
    jira_app_setup(jira_configs)
    params = {'webhookEvent' => 'jira:issue_updated', 'timestamp' => Time.now.to_i, 'changelog' => {
      'id' => '10300', 'items' => [
        {'field' => 'resolution', 'fieldtype' => 'jira', 'fieldId' => 'resolution', 'from' => nil, 'fromString' => nil, 'to' => '10000', 'toString' => 'Done'},
        {'field' => 'status', 'fieldtype' => 'jira', 'fieldId' => 'status', 'from' => '10001', 'fromString' => 'Selected for Development', 'to' => '10002', 'toString' => 'Done'}
      ]
    }}
    jira_webhook = Integrations::JiraWebhook.new(params)
    notify_values = jira_webhook.update_local(@app, @integrated_resource.remote_integratable_id, 'AIS-1234')
    expected_notify_values = %w[add_status_as_note_in_problem add_status_as_note_in_change add_status_as_note_in_release]
    expected_notify_values.each do |value|
      expect(notify_values.include?(value)).to be_truthy, "Expected value #{value} not found in notify_values"
    end
  end

  def jira_app_setup(configs = jira_app_configs)
    uninstall_app('jira')
    install_app('jira', configs)
  end
end
