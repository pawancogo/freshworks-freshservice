# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Search::ArticleQueryBuilder do
  include SolutionsHelper
  include RolesHelper

  describe '#related_articles' do
    it 'return freshquery with matching folder visibility , category and workspace' do
      lang_query = ' (language:null)'
      query_builder = Search::ArticleQueryBuilder.new
      visibilities_fquery = "( ( folder_visibility:1 ) OR ( folder_visibility:7 AND ( group_folder_workspace_ids:2 ) )"
      categroy_fquery = "( folder_category_id:1 )"
      workspace_fquery = " workspace_id:2,1,20 "

      allow(query_builder).to receive(:article_visibilities).and_return( visibilities_fquery)
      allow(query_builder).to receive(:article_categories).and_return(categroy_fquery)
      param_query = "#{lang_query} AND (#{visibilities_fquery}) AND #{categroy_fquery} "
      expected_result = "#{lang_query} AND #{visibilities_fquery} AND #{categroy_fquery} AND #{workspace_fquery} "
      allow(Search::Fql).to receive(:with_non_arch_ws_cond).with(param_query, restrict_to_portal: false).and_return(expected_result)
      expect(query_builder.related_articles).to eq(expected_result)
    end

    context 'when account mode is ITSM' do
      let!(:category) { create_category }

    end

    context 'when account mode is MSP', account_mode: :msp do
      let!(:category) { create_category }

      it 'returns the correct freshquery for article categories' do
        lang_query = ' (language:null)'
        query_builder = Search::ArticleQueryBuilder.new
        visibilities_fquery = "( ( folder_visibility:1 ) OR ( folder_visibility:7 AND ( group_folder_workspace_ids:2 ) )"
        category_fquery = "( #{Search::Utils.build_freshquery({ folder_category_id: @account.solution_categories.ids })} )"
        workspace_fquery = " workspace_id:2,1"

        allow(query_builder).to receive(:article_visibilities).and_return(visibilities_fquery)
        param_query = "#{lang_query} AND (#{visibilities_fquery}) AND #{category_fquery} "
        expected_result = "#{lang_query} AND #{visibilities_fquery} AND #{category_fquery} AND #{workspace_fquery} "
        allow(Search::Fql).to receive(:with_non_arch_ws_cond).with(param_query, restrict_to_portal: false).and_return(expected_result)
        expect(query_builder.related_articles).to eq(expected_result)
      end

      context 'when user is a contact' do
        let(:contact) { add_new_user(@account, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }

        before do
          allow(User).to receive(:current).and_return(contact)
        end

        it 'returns the correct freshquery for article categories' do
          _all_clients_folder = create_folder(category_id: category.id, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
          _primary_client_folder = create_folder(category_id: category.id, applicable_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
          lang_query = ' (language:null)'
          query_builder = Search::ArticleQueryBuilder.new
          applicable_to_workspace_fquery = "applicable_to_workspace_ids: 2,1"
          visibilities_fquery = "( folder_visibility:1 OR folder_visibility:2   AND (#{applicable_to_workspace_fquery}))"
          category_fquery = "( #{Search::Utils.build_freshquery({ folder_category_id: @account.solution_categories.ids })} )"
          workspace_fquery = " workspace_id:2,1"
          param_query = "#{lang_query} AND (#{visibilities_fquery}) AND #{category_fquery} "
          expected_result = "#{lang_query} AND #{visibilities_fquery} AND #{category_fquery} AND #{workspace_fquery} "
          allow(Search::Fql).to receive(:with_non_arch_ws_cond).with(param_query, restrict_to_portal: false).and_return(expected_result)
          expect(query_builder.related_articles).to eq(expected_result)
        end
      end

      context 'when user is an agent' do
        before do
          allow(User).to receive(:current).and_return(@agent)
        end

        it 'returns the correct freshquery for article categories' do
          _all_clients_folder = create_folder(category_id: category.id, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
          _primary_client_folder = create_folder(category_id: category.id, applicable_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
          lang_query = ' (language:null)'
          query_builder = Search::ArticleQueryBuilder.new
          applicable_to_workspace_fquery = "applicable_to_workspace_ids: 2,1,3"
          visibilities_fquery = "( folder_visibility:1 OR folder_visibility:2 OR folder_visibility:3 OR folder_visibility:4 OR folder_visibility:6 OR folder_visibility:5  AND (#{applicable_to_workspace_fquery}) )"
          category_fquery = "( #{Search::Utils.build_freshquery({ folder_category_id: @account.solution_categories.ids })} )"
          param_query = "#{lang_query} AND (#{visibilities_fquery}) AND #{category_fquery} "
          expected_result = "#{lang_query} AND #{visibilities_fquery} AND #{category_fquery}"
          allow(Search::Fql).to receive(:with_non_arch_ws_cond).with(param_query, restrict_to_portal: false).and_return(expected_result)
          expect(query_builder.related_articles).to eq(expected_result)
        end

        context 'when msp_client_acl flag is enabled', account_mode: :msp do
          let(:agent_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:view_solutions]) }

          before(:each) do
            allow(User).to receive(:current).and_return(agent)
            allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
          end

          context 'when agent has access to specific workspace' do
            let(:agent) { add_test_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }] }) }

            it 'resolves applicable_to_workspace_ids for agent workspace filtering' do
              vis = Search::ArticleQueryBuilder.new.send(:article_visibilities)
              expect(vis).to include("applicable_to_workspace_ids: #{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID},#{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}")
            end
          end

          context 'when agent has access to all clients' do
            let(:agent) { add_test_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }] }) }

            it 'resolves applicable_to_workspace_ids for agent workspace filtering' do
              vis = Search::ArticleQueryBuilder.new.send(:article_visibilities)
              expect(vis).to include("applicable_to_workspace_ids: #{@account.workspaces_from_cache.map(&:display_id).join(',')}")
            end
          end
        end
      end
    end
  end

  describe '#article_visibilities' do
    let(:query_builder) { Search::ArticleQueryBuilder.new }

    context 'when current_user is nil' do
      before { allow(User).to receive(:current).and_return(nil) }

      it 'returns anyone visibility query' do
        expect(query_builder.send(:article_visibilities)).to eq('folder_visibility:1')  # assuming :anyone => 1
      end
    end

    context 'when current_user is an agent who can view all solutions' do
      let(:user) do
        double(
          agent?: true,
          can_view_all_solutions?: true,
          workspaces: [],
          agent_group_ids: [],
          workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
        )
      end

      before { allow(User).to receive(:current).and_return(user) }

      it 'includes agent visibility and group visibility' do
        result = query_builder.send(:article_visibilities)
        expect(result).to include('folder_visibility:')
        expect(result).to include('OR')
      end
    end

    context 'when current_user is a normal user' do
      let(:user) do
        double(
          agent?: false,
          department_ids: [1],
          requester_group_ids: [2],
          workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
        )
      end

      before { allow(User).to receive(:current).and_return(user) }

      it 'includes user visibility with department and requester group queries' do
        result = query_builder.send(:article_visibilities)
        expect(result).to include('folder_visibility:')
        expect(result).to include('OR')
      end
    end
  end
end
