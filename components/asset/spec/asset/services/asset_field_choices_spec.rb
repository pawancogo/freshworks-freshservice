# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Asset::Services::AssetFieldChoices do
  include WorkspaceHelper

  context '#asset_values' do

    it 'should provide choices for Workspace' do
      primary_ws = Workspace.primary_workspace
      it_ws = create_workspaces({template_type: Workspace::TEMPLATE_TYPE[:it]})
      primary_ws.make_current
      allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({view_ci: [primary_ws.display_id, it_ws.display_id]})
      workspace_choices = Asset::Services::AssetFieldChoices.new('workspace_choices').call
      expect(workspace_choices.size).to eq(2)
      expect(workspace_choices[0][1]).to eq(primary_ws.name)
      expect(workspace_choices[1][1]).to eq(it_ws.name)
      it_ws.destroy
    end

    it 'should return choices for sources field' do
      allow_any_instance_of(Account).to receive(:gcp_cloud_discovery?).and_return(true)
      response = Asset::Services::AssetFieldChoices.new('asset_sources').call
      Cmdb::ConfigItemSource.all.each do |cmdb_source|
        expect(response.find { |source| source[0] == cmdb_source.value }).not_to be_nil
      end
    end

    it 'should return choices for sources field in workflow' do
      response = Asset::Services::AssetFieldChoices.new('wf_asset_sources').call
      Cmdb::ConfigItemSource.all.each do |cmdb_source|
        expect(response.find { |source| source[0] == cmdb_source.id }).not_to be_nil
      end
    end
  end
end
