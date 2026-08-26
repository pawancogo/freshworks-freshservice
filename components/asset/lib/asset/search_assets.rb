# frozen_string_literal: true
class Asset::SearchAssets
  include Cmdb::CmdbHelper

  AUTOCOMPLETE_SEARCH_PARAMS = %w(ci_type_id q qf ids_to_exclude usage_type trashed page per_page sort_order)

  # rubocop:disable Metrics/AbcSize
  def initialize(current_account, current_user, args)
    @current_account = current_account
    @current_user = current_user
    @ci_type_id = args[:ci_type_id]
    @user_id = args[:user_id]
    @q = Search::Utils.extract_term(args[:q], Search::Utils.exact_match?(args[:q])) if args[:q].present?
    @qf = es_index_vs_colname(args[:qf])
    @ids_to_exclude = args[:ids_to_exclude]
    @usage_type = args[:usage_type].to_i if args[:usage_type].present?
    @trashed = args[:trashed].present? ? true : false
    @page = args[:page].present? ? args[:page].to_i : ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page]
    @per_page = args[:per_page].present? ? args[:per_page].to_i : ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]
    @sort_order = args[:sort_order] || ApiConstants::ORDER_TYPE[0]
    @associations = args[:associations]
  end
  # rubocop:enable Metrics/AbcSize

  def autocomplete_search
    load_ci_type
    if q.present?
      # need to optimize loading unnecessary associations
      @items = Cmdb::ConfigItem.search_ci(current_account, @ci_type, page, search_params, true, @user_id, per_page, associations)
      @total_matches = @items.total_entries
    else
      assets_sql
    end

    [ @items, @total_matches ]
  end

  private

  attr_reader :current_account, :current_user, :ci_type_id, :q, :qf, :ids_to_exclude, :usage_type, :page, :per_page, :sort_order, :trashed, :associations, :user_id

  def scoper
    current_account.config_items
  end

  def load_ci_type
    return unless ci_type_id.present?
    @ci_type = Cmdb::CiType.find_from_cache({id: ci_type_id})
  end

  def assets_sql
    if trashed
      @items = scoper.permissible(current_user).where(conditions).order(:id)
    else
      @items = scoper.permissible(current_user).active.where(conditions).order(:id)
    end
    @total_matches = @items.count
  end

  # rubocop:disable Metrics/AbcSize
  def conditions
    conditions = [ String.new ]
    if usage_type.present?
      conditions[0] << 'cmdb_config_items.usage_type = ?'
      conditions << usage_type
    end
    if @ci_type.present?
      conditions[0] << ' AND ' if conditions[0].present?
      conditions[0] << 'cmdb_config_items.ci_type_id in (?)'
      conditions << @ci_type.visible_subtree_ids
    end
    if trashed
      conditions[0] << ' AND ' if conditions[0].present?
      conditions[0] << '(cmdb_config_items.deleted = ? OR cmdb_config_items.disabled = ?)'
      conditions << trashed
      conditions << trashed
    end
    if ids_to_exclude.present?
      conditions[0] << ' AND ' if conditions[0].present?
      conditions[0] << 'cmdb_config_items.display_id NOT IN (?)'
      conditions << assets_to_be_excluded
    end
    conditions
  end
  # rubocop:enable Metrics/AbcSize

  def search_params
    {
      sSearch: q,
      usage_type: usage_type,
      search_trash: trashed,
      iSortCol_0:  qf,
      sSortDir_0: sort_order,
      ids_to_exclude: ids_to_exclude
    }
  end

  def assets_to_be_excluded
    asset_display_ids = []
    if ids_to_exclude.is_a?(Array)
      ids_to_exclude.each do |id|
        asset_display_ids << id.to_i
      end
    else
      asset_display_ids << ids_to_exclude.to_i
    end
    asset_display_ids
  end
end
