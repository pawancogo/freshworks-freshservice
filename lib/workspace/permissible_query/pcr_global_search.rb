# frozen_string_literal: true
class Workspace
  module PermissibleQuery
    class PcrGlobalSearch < Workspace::PermissibleQuery::Base
      def initialize(user, mod, privilege)
        super(user, mod, privilege)
      end

      def self.build(user, mod, privilege)
        new(user, mod, privilege).build
      end

      private

      def workspaces_groups_by_scope
        @user.privileged_workspaces_groups_by_scope(@module_name, @privilege)
      end

      def initialize_query
        @query = nil
      end

      def accumulate_query(cond)
        @query ? @query.f_or(cond) : (@query = cond)
      end

      def returnable_query
        @query || Search::Fql.create_from_query('')
      end

      def account_condition(ws_ids)
        ws_fql(ws_ids).parenthesize
      end

      def group_condition(ws_ids, gp_ids)
        group_responder_fql(gp_ids).parenthesize.f_and(ws_fql(ws_ids)).parenthesize
      end

      def assigned_condition(ws_ids)
        responder_fql.f_and(ws_fql(ws_ids)).parenthesize
      end

      def group_responder_fql(gp_ids)
        gp_ids = gp_ids.reject { |element| element == 0 }
        gq = Search::Fql::GroupQuery.new(key: 'group_id', values: gp_ids).build_condition
        gq = Search::Fql.create_from_query(gq)
        gq.f_or(responder_fql.f_and(Search::Fql.new('group_id', 0)).parenthesize)
      end

      def responder_fql
        Search::Fql.new('owner_id', @user.id)
      end

      def ws_fql(ws_ids)
        Search::Fql.new('workspace_id', ws_ids)
      end
    end
  end
end
