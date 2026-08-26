# frozen_string_literal: true

module Catalog
  class CategoryHierarchyMover
    include ::CatalogConcerns::CategoryHierarchicalInfo
    include Cache::Memcache::Catalog::Category

    def initialize(params)
      @category_id = params[:current_category]
      @new_category_id = params[:new_category]
      @workspace_id = params[:workspace_id]
      @current_user_id = params[:current_user_id]
    end

    def perform
      hiearchy_move
    end

    def hiearchy_move
      begin
        # load data
        init_context
        current_category = load_current_category
        previous_parent = current_category.parent
        new_parent = load_new_parent if @new_category_id
        # perform move
        move_category_to_new_parent(previous_parent, current_category, new_parent)

        # post move activities
        post_move_activities(previous_parent, current_category, new_parent)
        true
      rescue => e
        NewRelic::Agent.notice_error(e, account_id: Account.current.id)
        false
      ensure
        remove_redis_key
      end
    end

    def init_context
      init_workspace_context
      load_current_user
    end

    def init_workspace_context
      @current_workspace = Account.current.workspaces_from_cache_by_display_ids[@workspace_id]
      @current_workspace.make_current
    end

    def load_current_user
      Account.current.users.find_by(id: @current_user_id).make_current
    end

    def load_current_category
      @current_workspace.catalog_categories.find_by(id: @category_id)
    end

    def load_new_parent
      @current_workspace.catalog_categories.find_by(id: @new_category_id)
    end

    def build_ancestry_path(new_parent)
      if new_parent.nil?
        nil
      elsif new_parent.ancestry.present?
        "#{new_parent.ancestry}/#{new_parent.id}"
      else
        new_parent.id.to_s
      end
    end

    def move_category_to_new_parent(previous_parent, current_category, new_parent)
      new_ancestry = build_ancestry_path(new_parent)
      new_depth = new_parent ? new_parent.depth + 1 : 0
      ActiveRecord::Base.transaction do
        update_global_position(current_category)
        if previous_parent && !previous_parent.children.where.not(id: current_category.id).exists?
          (previous_parent.category_hierarchy || previous_parent.build_category_hierarchy)
            .update(has_sub_category: false)
        end
        execute_ancestry_update(current_category, current_category.ancestry, current_category.id.to_s, new_ancestry, new_depth)
        (new_parent.category_hierarchy || new_parent.build_category_hierarchy).update(has_sub_category: true) if new_parent
      end
    end

    # sample query execution
    # 74 is parent of 72 & moving under 75
    # input param to function category: 74's model object, old_ancestry = nil, old_category_id='74', new_ancestry = '75', new_depth = 1 (75's depth +1)
    # UPDATE catalog_categories c1 JOIN (SELECT id, CASE WHEN id = 74 THEN 75 WHEN ancestry = '74' THEN '75/74'
    # WHEN ancestry LIKE '74/%' THEN REPLACE(ancestry, '74', '75/74') ELSE ancestry END as new_ancestry, CASE
    # WHEN id = 74 THEN 1 WHEN ancestry = '74' THEN 2 WHEN ancestry LIKE '74/%' THEN ancestry_depth + 1
    # ELSE ancestry_depth END as new_depth FROM catalog_categories WHERE (id = 74 OR ancestry = '74' OR ancestry LIKE '74/%') AND account_id = 1
    # AND workspace_id = 2) c2 ON c1.id = c2.id SET c1.ancestry = c2.new_ancestry, c1.ancestry_depth = c2.new_depth, c1.updated_by = NULL,
    # c1.updated_at = '2025-08-02 09:18:37.099042';

    def execute_ancestry_update(category, old_ancestry, old_category_id, new_ancestry, new_depth)
      # Build the old and new paths for replacements
      old_path = old_ancestry.present? ? "#{old_ancestry}/#{old_category_id}" : old_category_id
      new_path = new_ancestry.present? ? "#{new_ancestry}/#{old_category_id}" : old_category_id

      # Calculate depth difference for descendants

      # This SQL updates ancestry and depth for:
      # 1. The category itself
      # 2. Its direct children (ancestry = old_category_id)
      # 3. Its descendants (ancestry LIKE 'old_path/%')

      old_depth = category.depth
      depth_difference = new_depth - old_depth
      sql = <<-SQL.squish
        UPDATE catalog_categories c1
        JOIN (
          SELECT
            id,
            account_id,
            workspace_id,
            CASE
              WHEN id = ? THEN ?
              WHEN ancestry = ? THEN ?
              WHEN ancestry LIKE ? THEN REPLACE(ancestry, ?, ?)
              ELSE ancestry
            END as new_ancestry,

            CASE
              WHEN id = ? THEN ?
              WHEN ancestry = ? THEN ?
              WHEN ancestry LIKE ? THEN ancestry_depth + ?
              ELSE ancestry_depth
            END as new_depth

          FROM catalog_categories
          WHERE
            (id = ? OR ancestry = ? OR ancestry LIKE ?)
            AND account_id = ?
            AND workspace_id = ?
        )  c2 ON c1.id = c2.id
        AND c1.account_id = c2.account_id
        AND c1.workspace_id = c2.workspace_id
        SET
          c1.ancestry = c2.new_ancestry,
          c1.ancestry_depth = c2.new_depth,
          c1.updated_by = ?,
          c1.updated_at = ?
        WHERE
          c1.account_id = ?
            AND c1.workspace_id = ?
      SQL

      result = ActiveRecord::Base.connection.execute(
        ActiveRecord::Base.sanitize_sql_array([
          sql,
          # Ancestry calculations
          category.id, new_ancestry,           # Main category
          old_category_id, new_path,           # Direct children
          "#{old_path}%", old_path, new_path, # Descendants

          # Depth calculations
          category.id, new_depth,              # Main category
          old_category_id, new_depth + 1,      # Direct children
          "#{old_path}%", depth_difference,   # Descendants

          # WHERE conditions for subquery
          category.id, old_category_id, "#{old_path}%",
          Account.current.id, @current_workspace.display_id,

          # Audit fields
          ::User.current&.id, Time.current.to_fs(:db),

          # WHERE conditions for mainquery
          Account.current.id, @current_workspace.display_id
        ])
      )

      result.affected_rows if result.present?
    end

    def post_move_activities(previous_parent, current_category, new_parent)
      clear_catalog_hierarchy_cache
      push_to_iris(current_category)
      push_to_central(previous_parent, current_category, new_parent)
    end

    def push_to_iris(current_category)
      ServiceObjects::Catalog::PushCategoryToIris.new(current_category: current_category).call
    end

    def push_to_central(previous_parent, current_category, new_parent)
      SidekiqWorker.enqueue(
        ::Catalog::CategoryMovePushtoCentralWorker,
        previous_parent: previous_parent&.id,
        category: current_category.id,
        new_parent: new_parent&.id,
        account: current_category.account_id,
        workspace_id: current_category.workspace_id,
        current_user_id: ::User.current&.id,
        client_ip: Thread.current[:client_ip]
      )
    end

    def remove_redis_key
      BaseRedis.remove_key(redis_key)
    end

    def redis_key
      ::Itil::RedisKeys::CATALOG_CATEGORY_MOVE % {account_id: Account.current.id, workspace_id: Workspace.current.id}
    end

    def update_global_position(current_category)
      current_category.update(global_position: 0)
    end
  end
end
