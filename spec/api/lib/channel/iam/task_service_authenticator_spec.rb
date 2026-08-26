# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Channel::Iam::TaskServiceAuthenticator, type: :service do
  let(:authenticator) { described_class.new(url, request_method) }
  let(:url) { 'http://example.com/api/test' }
  let(:request_method) { :post }
  let(:current_user) { instance_double(User, id: 123, get_user_type: 'agent', name: 'Test User') }
  let(:current_account) { instance_double(Account, id: 456, freshid_account_id: 'fid-456', full_domain: 'test.example.com', organisation: organisation) }
  let(:organisation) { instance_double(Organisation, id: 1, org_uid: 'org-123') }
  let(:current_workspace) { instance_double(Workspace, display_id: 2) }

  before do
    allow(authenticator).to receive(:current_user).and_return(current_user)
    allow(authenticator).to receive(:current_account).and_return(current_account)
    allow(authenticator).to receive(:current_workspace).and_return(current_workspace)
    allow(authenticator).to receive(:privileges).and_return({ view_checklist_template: 0 })
    allow(current_user).to receive(:privileged_workspaces_cache).and_return([2])
    allow(current_user).to receive(:agent?).and_return(true)
    allow(AuthHelper).to receive(:get_iam_service_secret).with('task_service').and_return('secret-key')
    allow(AuthHelper).to receive(:token_expiry_time).and_return(3600)
    Thread.current[:http_user_agent] = 'TestAgent/1.0'
  end

  describe '.path_feature_mapping' do
    it 'returns frozen hash with default mapping' do
      mapping = described_class.path_feature_mapping
      expect(mapping).to eq({ 'default' => [] })
      expect(mapping).to be_frozen
    end

    it 'memoizes the result' do
      first_call = described_class.path_feature_mapping
      second_call = described_class.path_feature_mapping
      expect(first_call.object_id).to eq(second_call.object_id)
    end
  end

  describe '#build_headers' do
    before do
      allow(authenticator).to receive(:construct_privileges).and_return({ view_checklist_template: [2] })
      allow(JWT).to receive(:encode).and_return('jwt-token')
    end

    it 'includes http_user_agent from thread' do
      headers = authenticator.build_headers
      expect(headers['http_user_agent']).to eq('TestAgent/1.0')
    end

    it 'includes authorization header with Bearer token' do
      headers = authenticator.build_headers
      expect(headers['authorization']).to eq('Bearer jwt-token')
    end

    context 'when http_user_agent is nil' do
      before do
        Thread.current[:http_user_agent] = nil
      end

      it 'converts nil to empty string' do
        headers = authenticator.build_headers
        expect(headers['http_user_agent']).to eq('')
      end
    end
  end

  describe '#build_iam_jwt' do
    let(:payload_hash) do
      {
        type: :agent,
        privileges: { view_checklist_template: [2] },
        org_id: 1,
        org_uid: 'org-123',
        user_name: 'Test User'
      }
    end

    before do
      allow(authenticator).to receive(:payload).and_return(payload_hash)
      allow(JWT).to receive(:encode).and_return('encoded-token')
    end

    it 'encodes JWT with payload and secret' do
      expect(JWT).to receive(:encode).with(
        payload_hash,
        'secret-key'
      )
      authenticator.send(:build_iam_jwt)
    end

    it 'uses task_service secret from AuthHelper' do
      expect(AuthHelper).to receive(:get_iam_service_secret).with('task_service')
      authenticator.send(:build_iam_jwt)
    end

    it 'returns encoded token' do
      result = authenticator.send(:build_iam_jwt)
      expect(result).to eq('encoded-token')
    end
  end

  describe '#payload' do
    let(:base_payload_hash) do
      {
        iss: 'fs-iam-service',
        iat: Time.now.to_i,
        exp: (Time.now.to_i + 3600),
        user_id: '123',
        product: 'freshservice',
        account_id: '456',
        freshid_account_id: 'fid-456',
        account_domain: 'test.example.com',
        org_id: 1,
        type: 'agent',
        org_user_id: ''
      }
    end

    before do
      allow(authenticator).to receive(:construct_privileges).and_return({ view_checklist_template: [2] })
      allow_any_instance_of(Channel::Iam::BaseAuthenticator).to receive(:payload) do
        base_payload_hash.dup
      end
    end

    it 'includes user type from current_user' do
      payload = authenticator.send(:payload)
      expect(payload[:type]).to eq('agent')
    end

    it 'merges with base payload' do
      payload = authenticator.send(:payload)
      expect(payload[:account_id]).to eq('456')
      expect(payload[:user_id]).to eq('123')
    end

    it 'includes freshid_account_id from base payload' do
      payload = authenticator.send(:payload)
      expect(payload[:freshid_account_id]).to eq('fid-456')
    end

    context 'when Current.original_user is present' do
      before do
        base_with_original = base_payload_hash.dup
        base_with_original[:original_user_id] = '777'
        allow_any_instance_of(Channel::Iam::BaseAuthenticator).to receive(:payload) do
          base_with_original.dup
        end
      end

      it 'includes original_user_id from base payload' do
        payload = authenticator.send(:payload)
        expect(payload[:original_user_id]).to eq('777')
      end
    end
  end

  describe '#construct_privileges' do
    let(:privileges_config) do
      {
        view_checklist_template: 0,
        create_checklist_template: 1
      }
    end

    before do
      allow(authenticator).to receive(:privileges).and_return(privileges_config)
      allow(current_user).to receive(:privileged_workspaces_cache).with(:view_checklist_template).and_return([2])
      allow(current_user).to receive(:privileged_workspaces_cache).with(:create_checklist_template).and_return([2, 3])
    end

    it 'constructs privileges hash with workspace IDs' do
      result = authenticator.send(:construct_privileges)
      expect(result).to eq({
        view_checklist_template: [2],
        create_checklist_template: [2, 3]
      })
    end

    it 'converts privilege keys to symbols' do
      result = authenticator.send(:construct_privileges)
      expect(result.keys).to all(be_a(Symbol))
    end

    it 'calls privileged_workspaces_cache for each privilege' do
      expect(current_user).to receive(:privileged_workspaces_cache).with(:view_checklist_template)
      expect(current_user).to receive(:privileged_workspaces_cache).with(:create_checklist_template)
      authenticator.send(:construct_privileges)
    end
  end

  describe '#privileges' do
    before do
      # Undo top-level stub so #privileges returns TASK_PRIVILEGES (YAML is read at class load, not per call).
      allow(authenticator).to receive(:privileges).and_call_original
    end

    it 'matches privileges from config/task_service_privileges.yml' do
      file_privileges = YAML.load_file(Rails.root.join('config/task_service_privileges.yml'))[:privileges]
      expect(authenticator.send(:privileges)).to eq(file_privileges)
      expect(authenticator.send(:privileges)).to be(described_class::TASK_PRIVILEGES)
    end

    it 'returns privileges from YAML' do
      result = authenticator.send(:privileges)
      expect(result).to be_a(Hash)
      expect(result).to have_key(:view_checklist_template)
      expect(result[:view_checklist_template]).to eq(0)
    end

    it 'memoizes the result' do
      first_call = authenticator.send(:privileges)
      second_call = authenticator.send(:privileges)
      expect(first_call.object_id).to eq(second_call.object_id)
    end

    it 'returns all privileges from the YAML file' do
      result = authenticator.send(:privileges)
      expected_keys = [:view_checklist_template, :create_checklist_template, :edit_checklist_template,
                       :delete_checklist_template, :manage_checklist_template_mappings, :manage_checklist]
      expect(result.keys).to match_array(expected_keys)
    end
  end
end
