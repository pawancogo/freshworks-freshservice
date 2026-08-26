# frozen_string_literal: false
require 'spec_helper'

RSpec.describe Itil::Permissions, type: :helper do
  include WorkspaceHelper
  include UsersTestHelper

  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  context 'Solution Article ES Params' do
    it 'should return freshquery containing workspace_id when user can view all solutions' do
      allow_any_instance_of(User).to receive(:can_view_all_solutions?).and_return(true)

      allow_any_instance_of(RSpec::ExampleGroups::ItilPermissions::SolutionArticleESParams).to receive(:params).and_return({workspace_id: 2})
      es_params = {}
      es_params.merge!(merge_solution_article_es_params(false))
      expect(es_params[:freshquery]).to eq("workspace_id:1,2")
      expect(es_params[:restricted_user]).to be_nil
      expect(es_params[:article_folder_group_ids]).to be_nil

      allow_any_instance_of(RSpec::ExampleGroups::ItilPermissions::SolutionArticleESParams).to receive(:params).and_return({})
      es_params = {}
      es_params.merge!(merge_solution_article_es_params(false))
      expect(es_params[:freshquery]).to eq("workspace_id:1,#{@primary_workspace.display_id}")
      expect(es_params[:restricted_user]).to be_nil

      allow_any_instance_of(RSpec::ExampleGroups::ItilPermissions::SolutionArticleESParams).to receive(:params).and_return({workspace_id: 2, language: Account.current.language})
      es_params = {}
      es_params.merge!(merge_solution_article_es_params(true))
      expect(es_params[:freshquery]).to eq("workspace_id:1,2 AND language:null")
      expect(es_params[:restricted_user]).to be_nil
    end

    context 'when workspace preview is enabled' do
      before(:each) do
        @draft_workspace = create_workspaces(name: 'Draft Workspace', state: 'draft')
        @primary_workspace = Workspace.primary_workspace
        draft_ws_info = {
          workspace_info: [
            { workspace_id: @draft_workspace.display_id, observer_of: [], member_of: [], roles:[] }
          ]
        }
        primary_ws_info = {
          workspace_info: [
            { workspace_id: @primary_workspace.display_id, observer_of: [], member_of: [], roles:[] }
          ]
        }
        @agent_added_to_draft = add_test_esm_agent(@account, draft_ws_info)
        @agent = add_test_esm_agent(@account, primary_ws_info)
      end
      context 'when user is not added to the draft workspace' do
        it 'returns freshquery without containing draft workspace id' do
          allow_any_instance_of(User).to receive(:can_view_all_solutions?).and_return(true)
          allow(User).to receive(:current).and_return(@agent)
          es_params = {}
          es_params.merge!(merge_solution_article_es_params(false))
          workspace_query = "workspace_id:1,#{@primary_workspace.display_id}"
          expect(es_params[:freshquery]).to eq(workspace_query)
        end
      end

      context ' when user is added to the draft workspace' do
        it 'returns freshquery containing draft workspace id' do
          allow_any_instance_of(User).to receive(:can_view_all_solutions?).and_return(true)
          allow(User).to receive(:current).and_return(@agent_added_to_draft)
          es_params = {}
          es_params.merge!(merge_solution_article_es_params(false))
          workspace_query = "workspace_id:1,#{@primary_workspace.display_id},#{@draft_workspace.display_id}"
          expect(es_params[:freshquery]).to eq(workspace_query)
          expect(es_params[:restricted_user]).to be_nil
        end
      end
    end

    context 'when workspace preview is not enabled' do
      it 'returns freshquery without workspace id' do
        allow_any_instance_of(User).to receive(:can_view_all_solutions?).and_return(true)
        allow_any_instance_of(RSpec::ExampleGroups::ItilPermissions::SolutionArticleESParams).to receive(:params).and_return({})
        es_params = {}
        es_params.merge!(merge_solution_article_es_params(false))
        expect(es_params[:freshquery]).to eq("workspace_id:1,#{@primary_workspace.display_id}")
      end
    end
  end
end
