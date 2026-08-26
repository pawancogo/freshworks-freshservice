# frozen_string_literal: true

module Support
  module V2
    module PostIncidentReports
      class FilteredPirs
        def initialize(filter_type:, pir_ids: nil, order_clause: nil, page_params: nil)
          @filter_type = filter_type
          @pir_ids = pir_ids
          @order_clause = order_clause
          @page_params = page_params
        end

        def call
          set_filtered_workspace_ids(apply_restrictions: true)
          scope
        end

        def scoper
          # For shared PIRs, don't apply restricted_workspace_ids_to_exclude filter
          # Shared PIRs should be accessible regardless of workspace restrictions
          apply_restrictions = @filter_type != :shared_with_me
          set_filtered_workspace_ids(apply_restrictions: apply_restrictions)
          shared_pirs
        end

        def all_itil_workspace_ids
          @all_itil_workspace_ids ||= Account.current.workspaces_from_cache
                                               .filter_map { |ws| ws.display_id if ws.it_like_template? }
        end

        def manage_tickets_privilege_in_workspace?(workspace_id)
          manage_tickets_workspace_ids.include?(workspace_id)
        end

        private

        def set_filtered_workspace_ids(apply_restrictions:)
          if apply_restrictions
            @filtered_workspace_ids = workspace_ids - restricted_workspace_ids_to_exclude
          else
            @filtered_workspace_ids = workspace_ids
          end
        end

        def workspace_ids
          @workspace_ids ||= case @filter_type
                            when :privileged
                              privileged_workspace_ids
                            when :shared_with_me
                              shared_with_me_workspace_ids
                            else
                              []
          end
        end

        def privileged_workspace_ids
          (accessible_workspace_ids & manage_tickets_workspace_ids)
        end

        def accessible_workspace_ids
          (all_itil_workspace_ids & fetch_accessible_workspace_ids)
        end

        def fetch_accessible_workspace_ids
          Workspace.fetch_accessible_workspace_ids.map(&:to_i)
        end

        def shared_with_me_workspace_ids
          return [] if @pir_ids.blank?
          return [] unless Account.current

          begin
            # Get workspace IDs from shared PIRs (query directly to avoid association issues)
            # For shared PIRs, return all workspace IDs without accessible check
            Helpdesk::PostIncidentReport
              .where(id: @pir_ids)
              .pluck(:workspace_id)
              .map(&:to_i)
              .uniq
          rescue => e
            Rails.logger.error("Error in shared_with_me_workspace_ids: #{e.message}\n#{e.backtrace.join("\n")}")
            []
          end
        end

        def manage_tickets_workspace_ids
          (User.current.privileged_workspace_from_cache[:manage_tickets] || []).map(&:to_i)
        end

        def restricted_workspace_ids_to_exclude
          return [] unless Account.current.secret_groups_enabled?
          return [] if unaccessible_group_ids.blank?

          # Get workspace IDs that have at least one accessible PIR (no group or group not in unaccessible_group_ids)
          workspace_ids_with_accessible_pirs = Account.current.post_incident_reports
                                                              .joins(:ticket)
                                                              .where(workspace_id: workspace_ids)
                                                              .where('helpdesk_tickets.group_id IS NULL OR helpdesk_tickets.group_id NOT IN (?)', unaccessible_group_ids)
                                                              .distinct
                                                              .pluck(:workspace_id)

          # Return workspace IDs that don't have any accessible PIRs
          workspace_ids - workspace_ids_with_accessible_pirs
        end

        def unaccessible_group_ids
          @unaccessible_group_ids ||= User.current.unaccessible_group_ids_for_user_or_agent
        end

        def scope
          @scope ||= paginate_scope
        end

        def paginate_scope
          page = (@page_params && @page_params[:page]) || 1
          per_page = (@page_params && @page_params[:per_page]) || 10
          order_scope.paginate(page: page, per_page: per_page)
        end

        def order_scope
          return shared_pirs if @order_clause.blank?

          shared_pirs.order(Arel.sql(@order_clause))
        end

        def shared_pirs
          return workspace_scope if @filter_type == :privileged
          return ticket_scope.where(id: []) if @pir_ids.blank?

          # For shared PIRs, don't filter by workspace_id - just check if PIR is in shared list
          # Shared PIRs should be accessible regardless of workspace restrictions
          ticket_scope.where(id: @pir_ids)
        end

        def workspace_scope
          return ticket_scope.where(id: []) if @filtered_workspace_ids.blank?
          ticket_scope.where(workspace_id: @filtered_workspace_ids)
        end

        def ticket_scope
          return Helpdesk::PostIncidentReport.none unless Account.current
          begin
            pir_scope.joins(:ticket)
          rescue ActiveRecord::StatementInvalid, ActiveRecord::ConfigurationError, ActiveRecord::AssociationNotFoundError => e
            Rails.logger.error("Error in ticket_scope: #{e.message}\n#{e.backtrace.join("\n")}")
            Helpdesk::PostIncidentReport.none
          end
        end

        def pir_scope
          return Helpdesk::PostIncidentReport.none unless Account.current
          Account.current.post_incident_reports
        end
      end
    end
  end
end
