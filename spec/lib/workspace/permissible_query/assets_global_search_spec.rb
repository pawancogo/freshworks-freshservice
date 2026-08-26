# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Workspace::PermissibleQuery::AssetsGlobalSearch do
  let(:user) { add_new_user(@account) }
  let(:assets_global_search) { described_class.new(user) }

  describe ".build" do
    it "creates a new instance of AssetsGlobalSearch and executes workspaces_groups_by_scope" do
      expect(described_class).to receive(:new).with(user, nil).and_return(assets_global_search)
      expect(assets_global_search).to receive(:workspaces_groups_by_scope)
      described_class.build(user, nil)
    end
  end

  describe "#workspaces_groups_by_scope" do
    let(:workspace_id) { [1, 2, 3] }
    let(:workspaces) { { scope1: { ws: [1, 2, 3] }, scope2: { ws: [2, 3, 4] } } }

    before do
      allow(user).to receive(:privileged_workspaces_groups_by_scope).with("asset", :view_ci).and_return(workspaces)
      assets_global_search.instance_variable_set(:@workspace_id, workspace_id)
    end

    it "returns the filtered workspaces based on workspace_id" do
      expect(assets_global_search.send(:workspaces_groups_by_scope)).to eq({ scope1: { ws: [1, 2, 3] }, scope2: { ws: [2, 3] } })
    end

    it "does not modify the original workspaces if workspace_id is not present" do
      assets_global_search.instance_variable_set(:@workspace_id, nil)
      expect(assets_global_search.send(:workspaces_groups_by_scope)).to eq(workspaces)
    end

    it "calls privileged_workspaces_groups_by_scope with correct arguments" do
      allow(user).to receive(:privileged_workspaces_groups_by_scope).with("asset", :view_ci).and_return(workspaces)
      assets_global_search.send(:workspaces_groups_by_scope)
      expect(user).to have_received(:privileged_workspaces_groups_by_scope).with("asset", :view_ci)
    end

  end
end
