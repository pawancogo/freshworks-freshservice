require 'spec_helper'
load 'support/audit_log/group_helper.rb'

describe AuditLog::Transformers::Group do
  include GroupHelper
  include WorkspacesHelper

  let(:groups_proxy) { get_groups_proxy }
  let(:klass) { AuditLog::Transformers::Group }
  let(:dummy_agent) { add_agent_to_account(@account, {
        first_name: Faker::Name.first_name,
        last_name: Faker::Name.last_name,
        email: Faker::Internet.email,
        active: 1}) }


  context "#transform_description" do
    it "transforms creation" do
      hypertrail_response = mock_group_response(groups_proxy, 'create')
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        (transformed.size).should be_eql(2)
        expect(transformed[0]).to include('Set Agent group name')
        expect(transformed[1]).to include('Set Agent group business function')
      end
    end

    it "transforms deletion" do
      hypertrail_response = mock_group_response(groups_proxy, 'delete')
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eql(1)
        expect(transformed.first).to include('Deleted')
      end
    end

    it "transforms destroy" do
      hypertrail_response = mock_group_response(groups_proxy, 'destroy')
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to include('Deleted')
      end
    end

    it "transforms 'name' change" do
      hypertrail_response = mock_group_response(groups_proxy, 'update', { update: 'name_change' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to include('Modified Agent group name')
      end
    end

    it "transforms 'leader agent' association" do
      hypertrail_response = mock_group_response(groups_proxy, 'update', { update: 'leader_agent_association', associated_object: dummy_agent })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        (transformed.size).should be_eql(2)
        expect(transformed.first).to include("Added <strong>#{dummy_agent.email}</strong> as group leader")
      end
    end

    it "transforms 'leader agent with group details' association" do
      hypertrail_response = mock_group_response(groups_proxy, 'update', { update: 'leader_agent_association', associated_object: dummy_agent })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        (transformed.size).should be_eql(2)
        expect(transformed.first).to include("Added <strong>#{dummy_agent.email}</strong> as group leader")
        expect(transformed.second).to eq("Added agent <strong>#{dummy_agent.name}(#{dummy_agent.email})</strong> to <strong>#{groups_proxy.first[1].name}</strong> group")
      end
    end

    it "transforms 'leader agent with group details member to observer' modification" do
      hypertrail_response = mock_group_response(groups_proxy, 'update', { update: 'agent_group_modification', associated_object: dummy_agent })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        (transformed.size).should be_eql(2)
        expect(transformed.first).to eq("Converted agent <strong>#{dummy_agent.name}</strong> from <strong>Member</strong> to <strong>Observer</strong> of <strong>#{groups_proxy.first[1].name}</strong> group")
        expect(transformed.second).to include("Added <strong>#{dummy_agent.email}</strong> as group leader")
      end
    end

    it "transforms 'leader agent with group details observer to member' modification" do
      hypertrail_response = mock_group_response(groups_proxy, 'update', { update: 'agent_group_modification_reverse', associated_object: dummy_agent })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        (transformed.size).should be_eql(2)
        expect(transformed.first).to eq("Converted agent <strong>#{dummy_agent.name}</strong> from <strong>Observer</strong> to <strong>Member</strong> of <strong>#{groups_proxy.first[1].name}</strong> group")
        expect(transformed.second).to include("Added <strong>#{dummy_agent.email}</strong> as group leader")
      end
    end

    it "transforms 'leader agent' disassociation" do
      hypertrail_response = mock_group_response(groups_proxy, 'update', { update: 'leader_agent_disassociation', associated_object: dummy_agent })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        (transformed.size).should be_eql(2)
        expect(transformed.first).to include("Revoked group leader access from <strong>#{dummy_agent.email}</strong>")
      end
    end

    it "transforms 'leader agent with group details' disassociation" do
      hypertrail_response = mock_group_response(groups_proxy, 'update', { update: 'leader_agent_disassociation', associated_object: dummy_agent })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        (transformed.size).should be_eql(2)
        expect(transformed.first).to include("Revoked group leader access from <strong>#{dummy_agent.email}</strong>")
        expect(transformed.second).to eq("Removed agent <strong>#{dummy_agent.name}(#{dummy_agent.email})</strong> from <strong>#{groups_proxy.first[1].name}</strong> group")
      end
    end

    it "transforms grant leader permission" do
      hypertrail_response = mock_group_response(groups_proxy, 'update', { update: 'grant_leader_permission', associated_object: dummy_agent })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        (transformed.size).should be_eql(2)
        expect(transformed.second).to include("Added <strong>#{dummy_agent.email}</strong> as group leader")
      end
    end

    it "transforms revoke leader permission" do
      hypertrail_response = mock_group_response(groups_proxy, 'update', { update: 'revoke_leader_permission', associated_object: dummy_agent })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        (transformed.size).should be_eql(2)
        expect(transformed.second).to include("Revoked group leader access from <strong>#{dummy_agent.email}</strong>")
      end
    end

    it "transform 'approvals' requested" do
      allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)
      hypertrail_response = mock_group_response(groups_proxy, 'destroy', { update: 'disable_approval_requested' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to eql(I18n.t('audit_log.group.description.disable_restriction_requested', approver_name: 'Support afdsa', approver_email: 'sample@freshservice.com'))
      end
    end

    it "transform 'approvals' approved" do
      allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)
      hypertrail_response = mock_group_response(groups_proxy, 'destroy', { update: 'disable_approval_approved' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to eql(I18n.t('audit_log.group.description.disable_restriction_approved_rejected', approval_action: 'approved', approver_name: 'Support afdsa', approver_email: 'sample@freshservice.com'))
      end
    end

    it "transform 'approvals' withdrawn" do
      allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)
      hypertrail_response = mock_group_response(groups_proxy, 'destroy', { update: 'disable_approval_withdrawn' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to eql(I18n.t('audit_log.group.description.disable_restriction_withdrawn', approver_name: 'Support afdsa', approver_email: 'sample@freshservice.com'))
      end
    end

    it "should not transform approvals when secret groups feature is not present" do
      begin
        allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(false)
        hypertrail_response = mock_group_response(groups_proxy, 'destroy', { update: 'disable_approval_requested' })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform
          transformed.should be_nil
        end
      ensure
        allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)
      end
    end
  end

  context "ESM #transform_description" do
    it 'ESM transforms creation' do
      @account.make_current

      hypertrail_response = mock_group_response(groups_proxy, 'create', { workspace_data: { 'name': 'Legal Team', 'logo_id': 7, 'workspace_logo': nil, workspace_id: @account.workspaces.primary_workspace.display_id } })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:workspace]
        transformed.should_not be_nil
        transformed[:workspace_id].should be_eql(@account.workspaces.primary_workspace.display_id)
      end

    end

    it 'ESM transforms creation without logo_id and logo' do
      @account.make_current

      hypertrail_response = mock_group_response(groups_proxy, 'create', { workspace_data: { 'name': 'Legal Team', 'logo_id': nil, 'workspace_logo': nil, workspace_id: @account.workspaces.primary_workspace.display_id } })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:workspace]
        transformed.should_not be_nil
        transformed[:workspace_id].should be_eql(@account.workspaces.primary_workspace.display_id)
      end

    end

    it 'ESM transforms creation with logo and without logo_id' do
      @account.make_current

      hypertrail_response = mock_group_response(groups_proxy, 'create', { workspace_data: { 'name': 'Legal Team', 'logo_id': nil, 'workspace_logo': 'text_logo_url', workspace_id: @account.workspaces.primary_workspace.display_id } })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:workspace]
        transformed.should_not be_nil
        transformed[:workspace_id].should be_eql(@account.workspaces.primary_workspace.display_id)
      end

    end
  end
end
