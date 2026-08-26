# frozen_string_literal: true

require 'rspec'

RSpec.describe WorkspaceService::WorkspacesService do
  context 'when transform payload' do
    it "transform payload to rails required db format" do
      params = { name: "name", description: "description", state: "active", template_type: "it", primary: false, action: "create" }
      service = WorkspaceService::WorkspacesService.new
      actual_hash = service.transform_params(params, "create")
      expected_hash = { name: "name", description: "description", state: "active", template_type: "it", primary: false, action: "create", workspace_strategy_attributes: { strategy_type: 1, meta_data: {} } }
      expect(actual_hash).to eql(expected_hash)
    end

    it "transform payload to rails required db format" do
      params = { name: "<script>name", description: "<script>description</script>", state: "active", template_type: "it", primary: false, action: "create" }
      service = WorkspaceService::WorkspacesService.new
      before_transform_params = service.transform_before_validation(params, "create")
      actual_hash = service.transform_params(before_transform_params, "create")
      expected_hash = { name: "name", description: "description", state: "active", template_type: "it", primary: false, action: "create", workspace_strategy_attributes: { strategy_type: 1, meta_data: {} } }
      expect(actual_hash).to eql(expected_hash)
    end

    it "name and description are not present" do
      params = { state: "active", template_type: "it", primary: false, action: "create" }
      service = WorkspaceService::WorkspacesService.new
      actual_hash = service.transform_params(params, "create")
      expected_hash = { state: "active", template_type: "it", primary: false, action: "create", workspace_strategy_attributes: { strategy_type: 1, meta_data: {} } }
      expect(actual_hash).to eql(expected_hash)
    end

    it "when params empty" do
      params = { action: "create" }
      service = WorkspaceService::WorkspacesService.new
      actual_hash = service.transform_params(params, "create")
      expected_hash = { action: "create", workspace_strategy_attributes: { strategy_type: 1, meta_data: {} } }
      expect(actual_hash).to eql(expected_hash)
    end

    it "should return empty for update case" do
      params = { name: "name", description: "description", state: "active", template_type: "it", primary: false, action: "update" }
      service = WorkspaceService::WorkspacesService.new
      actual_hash = service.transform_params(params, "update")
      expected_hash = { name: "name", description: "description", state: "active", template_type: "it", primary: false, action: "update" }
      expect(actual_hash).to eql(expected_hash)
    end

    it "should return empty for update case" do
      params = { action: "update" }
      service = WorkspaceService::WorkspacesService.new
      actual_hash = service.transform_params(params, "update")
      expected_hash = { action: "update" }
      expect(actual_hash).to eql(expected_hash)
    end
  end

  describe '#associate_workspace_admins' do
    let(:workspace) { @account.workspaces.first.make_current }
    it 'associates admin to workspace' do
      test_user = add_test_agent(@account, role: (@account.roles.find_by(name: 'Admin')&.id)).make_current
      params = { user_ids: ([test_user.id]) }
      service = WorkspaceService::WorkspacesService.new
      service.associate_workspace_admins(workspace, params)
      test_user.reload
      expect(test_user.roles).not_to be_empty
    end

    it 'does not proceed when ws_admin_user_ids is blank' do
      params = { user_ids: [] }
      current_user = instance_double(User, id: nil)
      allow(User).to receive(:current).and_return(current_user)
      service = WorkspaceService::WorkspacesService.new
      expect(service.associate_workspace_admins(workspace, params)).to be_nil
    end

    it 'associates admin to workspace with duplicate user id' do
      test_user = add_test_agent(@account, role: (@account.roles.find_by(name: 'Admin')&.id)).make_current
      params = { user_ids: ([test_user.id, test_user.id]) }
      service = WorkspaceService::WorkspacesService.new
      service.associate_workspace_admins(workspace, params)
      test_user.reload
      expect(test_user.roles).not_to be_empty
    end

  end
end
