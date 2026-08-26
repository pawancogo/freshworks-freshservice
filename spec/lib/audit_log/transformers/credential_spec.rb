# frozen_string_literal: true

require 'spec_helper'
load 'support/audit_log/workspace_helper.rb'

describe AuditLog::Transformers::Credential do
  let(:klass) { AuditLog::Transformers::Credential }

  SAMPLE_CACHED_RESPONSE = { installed_apps: { 'aws_ec2_-_orch' => { 'id' => '134', 'app_id' => '133', 'version_id' => '11341', 'display_name' => 'AWS EC2 - Orch' }, 'zoom_-_orch' => { 'id' => '134', 'app_id' => '133', 'version_id' => '11342', 'display_name' => 'Zoom - Orch' }, 'slack_-_orch' => { 'id' => '134', 'app_id' => '133', 'version_id' => '11343', 'display_name' => 'Slack - Orch' } } }

  context "#Credential Audit" do

    before(:each) do
      allow_any_instance_of(AuditLog::Transformers::Credential).to receive(:load_orchestration_apps).and_return(SAMPLE_CACHED_RESPONSE)
    end

    describe '#Credential create event case' do

      it "should create credential - API Authentication" do
        hypertrail_response = { actor: { name:'Support', id: 1, type: 0 }, timestamp:1730102127849, object: { created_by:1, name:'api auth', credential_type: 1, id: 19, last_updated_by:1, created_at: '2024-10-28T13:25:27+05:30', type: 'credential', updated_at: '2024-10-28T13:25:27+05:30', workspace_display_id: 2}, account_id: '71234560', content: { properties: { created_by:1, name:'api auth', credential_type: 1, id: 19, last_updated_by:1, created_at: '2024-10-28T13:25:27+05:30', type: 'credential', updated_at: '2024-10-28T13:25:27+05:30', workspace_display_id: 2}, type: 'credential', changes: {created_by: [nil, 1], name: [nil, 'api auth'], credential_type: [nil, 1], id: [nil, 19], account_id: [nil, 71234560], last_updated_by: [nil, 1], created_at: [nil, '2024-10-28T13:25:27+05:30'], api_name: [nil, 'api_auth'], updated_at: [nil, '2024-10-28T13:25:27+05:30'], active: [0, 1]}, system_changes: []}, action: 'credential_create'}
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        created_by_user_name = Account.current.users.find_by(id: hypertrail_response[:object][:created_by]).name
        expect(transformed_object.first).to eq(I18n.t('audit_log.credential.create.name', name: hypertrail_response[:object][:name], user_name: created_by_user_name ))
      end

      it "should create credential - API Authentication active case" do
        hypertrail_response = { actor: { name:'Support', id: 1, type: 0 }, timestamp:1730102127849, object: { created_by:1, name:'api auth', credential_type: 1, id: 19, last_updated_by:1, created_at: '2024-10-28T13:25:27+05:30', type: 'credential', updated_at: '2024-10-28T13:25:27+05:30', workspace_display_id: 2}, account_id: '71234560', content: { properties: { created_by:1, name:'api auth', credential_type: 1, id: 19, last_updated_by:1, created_at: '2024-10-28T13:25:27+05:30', type: 'credential', updated_at: '2024-10-28T13:25:27+05:30', workspace_display_id: 2}, type: 'credential', changes: {created_by: [nil, 1], name: [nil, 'api auth'], credential_type: [nil, 1], id: [nil, 19], account_id: [nil, 71234560], last_updated_by: [nil, 1], created_at: [nil, '2024-10-28T13:25:27+05:30'], api_name: [nil, 'api_auth'], updated_at: [nil, '2024-10-28T13:25:27+05:30'], active: [false, true]}, system_changes: []}, action: 'credential_create'}
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        created_by_user_name = Account.current.users.find_by(id: hypertrail_response[:object][:created_by]).name
        expect(transformed_object.first).to eq(I18n.t('audit_log.credential.create.name', name: hypertrail_response[:object][:name], user_name: created_by_user_name ))
      end

      it "should create credential - API Authentication active case 1" do
        hypertrail_response = { actor: { name:'Support', id: 1, type: 0 }, timestamp:1730102127849, object: { created_by:1, name:'api auth', credential_type: 1, id: 19, last_updated_by:1, created_at: '2024-10-28T13:25:27+05:30', type: 'credential', updated_at: '2024-10-28T13:25:27+05:30', workspace_display_id: 2}, account_id: '71234560', content: { properties: { created_by:1, name:'api auth', credential_type: 1, id: 19, last_updated_by:1, created_at: '2024-10-28T13:25:27+05:30', type: 'credential', updated_at: '2024-10-28T13:25:27+05:30', workspace_display_id: 2}, type: 'credential', changes: {created_by: [nil, 1], name: [nil, 'api auth'], credential_type: [nil, 1], id: [nil, 19], account_id: [nil, 71234560], last_updated_by: [nil, 1], created_at: [nil, '2024-10-28T13:25:27+05:30'], api_name: [nil, 'api_auth'], updated_at: [nil, '2024-10-28T13:25:27+05:30'], active: [true, false]}, system_changes: []}, action: 'credential_create'}
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        created_by_user_name = Account.current.users.find_by(id: hypertrail_response[:object][:created_by]).name
        expect(transformed_object.first).to eq(I18n.t('audit_log.credential.create.name', name: hypertrail_response[:object][:name], user_name: created_by_user_name ))
      end

      it "should create credential - Basic Authentication" do
        hypertrail_response = { actor: { name:'Support', id: 1, type: 0 }, timestamp:1730102127849, object:{created_by:1, name:'basic auth', credential_type:2, id: 19, last_updated_by:1, created_at: '2024-10-28T13:25:27+05:30', type: 'credential', updated_at: '2024-10-28T13:25:27+05:30', workspace_display_id: 2}, account_id: '71234560', content: { properties:{created_by:1, name:'basic auth', credential_type:2, id: 19, last_updated_by:1, created_at: '2024-10-28T13:25:27+05:30', type: 'credential', updated_at: '2024-10-28T13:25:27+05:30', workspace_display_id: 2}, type: 'credential', changes: {created_by: [nil, 1], name: [nil, 'basic auth'], credential_type: [nil, 2], id: [nil, 19], account_id: [nil, 71234560], last_updated_by: [nil, 1], created_at: [nil, '2024-10-28T13:25:27+05:30'], api_name: [nil, 'basic_auth'], updated_at: [nil, '2024-10-28T13:25:27+05:30'], active: [0, 1]}, system_changes: []}, action: 'credential_create'}
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        created_by_user_name = Account.current.users.find_by(id: hypertrail_response[:object][:created_by]).name
        expect(transformed_object.first).to eq(I18n.t('audit_log.credential.create.name', name: hypertrail_response[:object][:name], user_name: created_by_user_name ))
      end

      it "should create credential - No auth" do
        hypertrail_response = { actor: { name:'Support', id: 1, type: 0 }, timestamp:1730102127849, object: { created_by:1, name:'no auth', credential_type: 3, id: 19, last_updated_by:1, created_at: '2024-10-28T13:25:27+05:30', type: 'credential', updated_at: '2024-10-28T13:25:27+05:30', workspace_display_id: 2}, account_id: '71234560', content: { properties: { created_by:1, name:'no auth', credential_type: 3, id: 19, last_updated_by:1, created_at: '2024-10-28T13:25:27+05:30', type: 'credential', updated_at: '2024-10-28T13:25:27+05:30', workspace_display_id: 2}, type: 'credential', changes: {created_by: [nil, 1], name: [nil, 'no auth'], credential_type: [nil, 3], id: [nil, 19], account_id: [nil, 71234560], last_updated_by: [nil, 1], created_at: [nil, '2024-10-28T13:25:27+05:30'], api_name: [nil, 'no_auth'], updated_at: [nil, '2024-10-28T13:25:27+05:30'], active: [0, 1]}, system_changes: []}, action: 'credential_create'}
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        created_by_user_name = Account.current.users.find_by(id: hypertrail_response[:object][:created_by]).name
        expect(transformed_object.first).to eq(I18n.t('audit_log.credential.create.name', name: hypertrail_response[:object][:name], user_name: created_by_user_name ))
      end

      it "should create credential - Oauth2.0" do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730136407752, object: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, account_id: '71234560', content: { properties: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, type: 'credential', changes: { created_by: [nil, 1], name: [nil, 'zoom oauth'], credential_type: [nil, 4], id: [nil, 20], account_id: [nil, 71234560], last_updated_by: [nil, 1], created_at: [nil, '2024-10-28T22:56:47+05:30'], api_name: [nil, 'zoom_app'], updated_at: [nil, '2024-10-28T22:56:47+05:30'], active: [0, 1], scope: [nil, 'zoomapp:user:read'], request_type: [nil, 2], grant_type: [nil, 2], app_name: [nil, 'zoom_-_orch']  }, system_changes: [] }, action: 'credential_create' }
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        created_by_user_name = Account.current.users.find_by(id: hypertrail_response[:object][:created_by]).name
        expect(transformed_object.first).to eq(I18n.t('audit_log.credential.create.name', name: hypertrail_response[:object][:name], user_name: created_by_user_name ))
      end

      it "should create credential - Oauth2.0 - without scope and app name" do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730136407752, object: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, account_id: '71234560', content: {  properties: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, type: 'credential', changes: { created_by: [nil, 1], name: [nil, 'zoom oauth'], credential_type: [nil, 4], id: [nil, 20], account_id: [nil, 71234560], last_updated_by: [nil, 1], created_at: [nil, '2024-10-28T22:56:47+05:30'], api_name: [nil, 'zoom_app'], updated_at: [nil, '2024-10-28T22:56:47+05:30'], active: [0, 1], scope: [nil, ''], request_type: [nil, 2], grant_type: [nil, 2], app_name: [nil, '']  }, system_changes: [] }, action: 'credential_create' }
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        created_by_user_name = Account.current.users.find_by(id: hypertrail_response[:object][:created_by]).name
        expect(transformed_object.first).to eq(I18n.t('audit_log.credential.create.name', name: hypertrail_response[:object][:name], user_name: created_by_user_name ))
      end

      it "should create credential - Oauth2.0 - without scope and app name case 1" do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730136407752, object: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, account_id: '71234560', content: {  properties: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, type: 'credential', changes: { created_by: [nil, 1], name: [nil, 'zoom oauth'], credential_type: [nil, 4], id: [nil, 20], account_id: [nil, 71234560], last_updated_by: [nil, 1], created_at: [nil, '2024-10-28T22:56:47+05:30'], api_name: [nil, 'zoom_app'], updated_at: [nil, '2024-10-28T22:56:47+05:30'], active: [0, 1], scope: [nil, ''], request_type: [nil, 2], grant_type: [nil, 2], app_name: [nil, '...']  }, system_changes: [] }, action: 'credential_create' }
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        expect(transformed_object).not_to be_nil
      end

      it "should create credential - Personal Access Token" do
        hypertrail_response = { actor: { name:'Support', id: 1, type: 0 }, timestamp:1730102127849, object: { created_by:1, name:'personal access token', credential_type: 5, id: 19, last_updated_by:1, created_at: '2024-10-28T13:25:27+05:30', type: 'credential', updated_at: '2024-10-28T13:25:27+05:30', workspace_display_id: 2}, account_id: '71234560', content: { properties: { created_by:1, name:'personal access token', credential_type: 5, id: 19, last_updated_by:1, created_at: '2024-10-28T13:25:27+05:30', type: 'credential', updated_at: '2024-10-28T13:25:27+05:30', workspace_display_id: 2}, type: 'credential', changes: {created_by: [nil, 1], name: [nil, 'personal access token'], credential_type: [nil, 5], id: [nil, 19], account_id: [nil, 71234560], last_updated_by: [nil, 1], created_at: [nil, '2024-10-28T13:25:27+05:30'], api_name: [nil, 'personal_access_token'], updated_at: [nil, '2024-10-28T13:25:27+05:30'], active: [0, 1]}, system_changes: []}, action: 'credential_create'}
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        created_by_user_name = Account.current.users.find_by(id: hypertrail_response[:object][:created_by]).name
        expect(transformed_object.first).to eq(I18n.t('audit_log.credential.create.name', name: hypertrail_response[:object][:name], user_name: created_by_user_name ))
      end
    end

    describe '#Credential update event case' do
      it 'should update credential name' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0}, timestamp: 1730115477206, object: { created_by: 1, name: 'basic authe', credential_type: 2, workspace_display_id: 2, id: 19, last_updated_by: 1, created_at: '2024-10-28T17:04:20+05:30', type: 'credential', updated_at: '2024-10-28T17:07:57+05:30' }, account_id: '71234560', content: { properties: { created_by: 1, name: 'basic authe', credential_type: 2, workspace_display_id: 2, id: 19, last_updated_by: 1, created_at: '2024-10-28T17:04:20+05:30', type: 'credential', updated_at: '2024-10-28T17:07:57+05:30' }, type: 'credential', changes: { name: ['basic authen', 'basic authe'], active: [1, 1], updated_at: ['2024-10-28T17:04:20+05:30', '2024-10-28T17:07:57+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        updated_by_user_name = Account.current.users.find_by(id: hypertrail_response[:object][:last_updated_by]).name
        expect(transformed_object.first).to eq(I18n.t('audit_log.credential.update.name',  old_name: hypertrail_response[:content][:changes][:name].first, new_name: hypertrail_response[:content][:changes][:name].last, user_name: updated_by_user_name ))
      end

      it 'should update credential deactivated' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730116430336, object: { created_by: 1, name: 'basic authe', credential_type: 2, workspace_display_id: 2, id: 19, last_updated_by: 1, created_at: '2024-10-28T17:04:20+05:30', type: 'credential', updated_at: '2024-10-28T17:23:50+05:30' }, account_id: '71234560', content: { properties: { created_by: 1, name: 'basic authe', credential_type: 2, workspace_display_id: 2, id: 19, last_updated_by: 1, created_at: '2024-10-28T17:04:20+05:30', type: 'credential', updated_at: '2024-10-28T17:23:50+05:30' }, type: 'credential', changes: { active: [1, 0], updated_at: ['2024-10-28T17:07:57+05:30', '2024-10-28T17:23:50+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        updated_by_user_name = Account.current.users.find_by(id: hypertrail_response[:object][:last_updated_by]).name
        expect(transformed_object.first).to eq(I18n.t('audit_log.credential.update.deactivated',  name: hypertrail_response[:object][:name], user_name: updated_by_user_name ))
      end

      it 'should update credential activated' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730116430336, object: { created_by: 1, name: 'basic authe', credential_type: 2, workspace_display_id: 2, id: 19, last_updated_by: 1, created_at: '2024-10-28T17:04:20+05:30', type: 'credential', updated_at: '2024-10-28T17:23:50+05:30' }, account_id: '71234560', content: { properties: { created_by: 1, name: 'basic authe', credential_type: 2, workspace_display_id: 2, id: 19, last_updated_by: 1, created_at: '2024-10-28T17:04:20+05:30', type: 'credential', updated_at: '2024-10-28T17:23:50+05:30' }, type: 'credential', changes: { active: [0, 1], updated_at: ['2024-10-28T17:07:57+05:30', '2024-10-28T17:23:50+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        updated_by_user_name = Account.current.users.find_by(id: hypertrail_response[:object][:last_updated_by]).name
        expect(transformed_object.first).to eq(I18n.t('audit_log.credential.update.activated',  name: hypertrail_response[:object][:name], user_name: updated_by_user_name ))
      end

      it 'should update credential type' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730116430336, object: { created_by: 1, name: 'basic authe', credential_type: 2, workspace_display_id: 2, id: 19, last_updated_by: 1, created_at: '2024-10-28T17:04:20+05:30', type: 'credential', updated_at: '2024-10-28T17:23:50+05:30' }, account_id: '71234560', content: { properties: { created_by: 1, name: 'basic authe', credential_type: 2, workspace_display_id: 2, id: 19, last_updated_by: 1, created_at: '2024-10-28T17:04:20+05:30', type: 'credential', updated_at: '2024-10-28T17:23:50+05:30' }, type: 'credential', changes: { credential_type: [1, 2], updated_at: ['2024-10-28T17:07:57+05:30', '2024-10-28T17:23:50+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        expect(transformed_object.first).to eq(I18n.t('audit_log.credential.update.credential_type',  old_value: Itil::CredentialsConstants::TYPES[hypertrail_response[:content][:changes][:credential_type].first], new_value: Itil::CredentialsConstants::TYPES[hypertrail_response[:content][:changes][:credential_type].last] ))
      end

      it 'should update credential scope' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730136407752, object: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, account_id: '71234560', content: { properties: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, type: 'credential', changes: { scope: ['zoomapp:inmeeting', 'zoomapp:user:read'], updated_at: [nil, '2024-10-28T22:56:47+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        expect(transformed_object.first).to eq(I18n.t('audit_log.credential.update.scopes',  old_value: hypertrail_response[:content][:changes][:scope].first, new_value: hypertrail_response[:content][:changes][:scope].last ))
      end

      it 'should not show credential scope if value is same' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730136407752, object: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, account_id: '71234560', content: { properties: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, type: 'credential', changes: { scope: ['zoomapp:inmeeting', 'zoomapp:inmeeting'], updated_at: [nil, '2024-10-28T22:56:47+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform
        expect(transformed_object).to(be_nil)
      end

      it 'should return none if credential scope is blank' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730136407752, object: { created_by: 1, name: 'zoom oauth', scope: '', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, account_id: '71234560', content: { properties: { created_by: 1, name: 'zoom oauth', scope: '', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, type: 'credential', changes: { scope: ['zoomapp:inmeeting', ''], updated_at: [nil, '2024-10-28T22:56:47+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        expect(transformed_object.first).to eq(I18n.t('audit_log.credential.update.scopes',  old_value: hypertrail_response[:content][:changes][:scope].first, new_value: I18n.t("activities.none") ))
      end

      it 'should return none if credential scope is blank for old_name' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730136407752, object: { created_by: 1, name: 'zoom oauth', scope: '', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, account_id: '71234560', content: { properties: { created_by: 1, name: 'zoom oauth', scope: '', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, type: 'credential', changes: { scope: ['', 'zoomapp:inmeeting'], updated_at: [nil, '2024-10-28T22:56:47+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        expect(transformed_object.first).to eq(I18n.t('audit_log.credential.update.scopes',  new_value: hypertrail_response[:content][:changes][:scope].last, old_value: I18n.t("activities.none") ))
      end

      it 'should update credential request_type' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730136407752, object: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, account_id: '71234560', content: { properties: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, type: 'credential', changes: { request_type: [1, 2], updated_at: [nil, '2024-10-28T22:56:47+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        expect(transformed_object.first).to eq(I18n.t('audit_log.credential.update.request_type',  old_value: I18n.t("js_translations.credentials.#{Itil::CredentialsConstants::REQUEST_TYPE.dig(hypertrail_response[:content][:changes][:request_type].first)}"), new_value: I18n.t("js_translations.credentials.#{Itil::CredentialsConstants::REQUEST_TYPE.dig(hypertrail_response[:content][:changes][:request_type].last)}") ))
      end

      it 'should not show credential request_type if value is same' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730136407752, object: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, account_id: '71234560', content: { properties: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, type: 'credential', changes: { request_type: [1, 1], updated_at: [nil, '2024-10-28T22:56:47+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform
        expect(transformed_object).to(be_nil)
      end

      it 'should show credential request_type as none if null' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730136407752, object: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, account_id: '71234560', content: { properties: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, type: 'credential', changes: { request_type: [nil, 1], updated_at: [nil, '2024-10-28T22:56:47+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform
        expect(transformed_object).not_to be_nil
      end

      it 'should show credential request_type as none if null case_1' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730136407752, object: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, account_id: '71234560', content: { properties: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, type: 'credential', changes: { request_type: [1, nil], updated_at: [nil, '2024-10-28T22:56:47+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform
        expect(transformed_object).not_to be_nil
      end

      it 'should update credential grant_type' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730136407752, object: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:2 }, account_id: '71234560', content: { properties: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:2 }, type: 'credential', changes: { grant_type: [1, 2], updated_at: [nil, '2024-10-28T22:56:47+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        expect(transformed_object.first).to eq(I18n.t('audit_log.credential.update.grant_type',  old_value: I18n.t("js_translations.credentials.#{Itil::CredentialsConstants::GRANT_TYPE.dig(hypertrail_response[:content][:changes][:grant_type].first)}"), new_value: I18n.t("js_translations.credentials.#{Itil::CredentialsConstants::GRANT_TYPE.dig(hypertrail_response[:content][:changes][:grant_type].last)}") ))
      end

      it 'should not show credential grant_type if value is same' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730136407752, object: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:2 }, account_id: '71234560', content: { properties: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:2 }, type: 'credential', changes: { grant_type: [1, 1], updated_at: [nil, '2024-10-28T22:56:47+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform
        expect(transformed_object).to(be_nil)
      end

      it 'should show credential grant_type as none if null' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730136407752, object: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:2 }, account_id: '71234560', content: { properties: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:2 }, type: 'credential', changes: { grant_type: [nil, 1], updated_at: [nil, '2024-10-28T22:56:47+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform
        expect(transformed_object).not_to be_nil
      end

      it 'should show credential grant_type as none if null case_1' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730136407752, object: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:2 }, account_id: '71234560', content: { properties: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:2 }, type: 'credential', changes: { grant_type: [1, nil], updated_at: [nil, '2024-10-28T22:56:47+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform
        expect(transformed_object).not_to be_nil
      end

      it 'should update credential app_name' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730136407752, object: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:2 }, account_id: '71234560', content: { properties: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:2 }, type: 'credential', changes: { app_name: %w[zoom_-_orch slack_-_orch], updated_at: [nil, '2024-10-28T22:56:47+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        expect(transformed_object.first).not_to be_nil
      end

      it 'should not show credential app_name if value is same' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730136407752, object: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:2 }, account_id: '71234560', content: { properties: { created_by: 1, name: 'zoom oauth', scope: 'zoomapp:inmeeting', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:2 }, type: 'credential', changes: { app_name: %w[zoom_-_orch zoom_-_orch], updated_at: [nil, '2024-10-28T22:56:47+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform
        expect(transformed_object).to(be_nil)
      end

      it 'should return none if credential app_name is blank' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730136407752, object: { created_by: 1, name: 'zoom oauth', scope: '', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, account_id: '71234560', content: { properties: { created_by: 1, name: 'zoom oauth', scope: '', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, type: 'credential', changes: { app_name: ['zoom_-_orch', ''], updated_at: [nil, '2024-10-28T22:56:47+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        expect(transformed_object.first).not_to be_nil
      end

      it 'should return none if credential app_name is blank case with dots' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730136407752, object: { created_by: 1, name: 'zoom oauth', scope: '', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, account_id: '71234560', content: { properties: { created_by: 1, name: 'zoom oauth', scope: '', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, type: 'credential', changes: { app_name: ['zoom_-_orch', '...'], updated_at: [nil, '2024-10-28T22:56:47+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        expect(transformed_object.first).not_to be_nil
      end

      it 'should return none if credential app_name is blank case with dots case 2' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730136407752, object: { created_by: 1, name: 'zoom oauth', scope: '', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, account_id: '71234560', content: { properties: { created_by: 1, name: 'zoom oauth', scope: '', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, type: 'credential', changes: { app_name: ['...', 'zoom_-_orch'], updated_at: [nil, '2024-10-28T22:56:47+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        expect(transformed_object.first).not_to be_nil
      end

      it 'should return none if credential app_name is blank in old_name' do
        hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730136407752, object: { created_by: 1, name: 'zoom oauth', scope: '', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, account_id: '71234560', content: { properties: { created_by: 1, name: 'zoom oauth', scope: '', request_type: 2, credential_type: 4, workspace_display_id: 2, id: 20, last_updated_by: 1, created_at: '2024-10-28T22:56:47+05:30', type: 'credential', updated_at: '2024-10-28T22:56:47+05:30', grant_type:1 }, type: 'credential', changes: { app_name: ['', 'zoom_-_orch'], updated_at: [nil, '2024-10-28T22:56:47+05:30'] }, system_changes: [] }, action: 'credential_update' }
        transformed_object = klass.new(hypertrail_response).transform[:changes]
        expect(transformed_object.first).not_to be_nil
      end
    end

    it 'delete event' do
      hypertrail_response = { actor: { name: 'Support', id: 1, type: 0 }, timestamp: 1730116657719, object: { created_by: 1, name: 'basic authe', credential_type: 2, workspace_display_id: 2, id: 19, last_updated_by: 1, created_at: '2024-10-28T17:04:20+05:30', type: 'credential', updated_at: '2024-10-28T17:23:50+05:30' }, account_id: '71234560', content: { properties: { created_by: 1, name: 'basic authe', credential_type: 2, workspace_display_id: 2, id: 19, last_updated_by: 1, created_at: '2024-10-28T17:04:20+05:30', type: 'credential', updated_at: '2024-10-28T17:23:50+05:30' }, type: 'credential', changes: {}, system_changes: []}, action: 'credential_destroy' }
      transformed_object = klass.new(hypertrail_response).transform[:changes]
      expect(transformed_object.first).to eq(I18n.t('audit_log.credential.destroy.name',  name: hypertrail_response[:object][:name] ))
    end
  end
end
