class Cmdb::Filters::DefaultAssetFilter
  include Asset::Filters::Constants
  
  attr_accessor :id, :name, :conditions

  def initialize(args={})
    args.each do |name, value|
      send("#{name}=", value)
    end
  end

  def self.find(filter_id)
    filters = cloud_compute_enabled ? DEFAULT_ASSET_FILTERS_BY_ID_NEW : DEFAULT_ASSET_FILTERS_BY_ID
    return nil unless filters.key?(filter_id)
    new(filters[filter_id])
  end

  def self.find_by_name(filter_name)
    filters = cloud_compute_enabled ? DEFAULT_ASSET_FILTERS_BY_NAME_NEW : DEFAULT_ASSET_FILTERS_BY_NAME
    return nil unless filters.key?(filter_name)
    new(filters[filter_name])
  end

  def self.find_by(filter_name:)
    find_by_name(filter_name)
  end

  def self.all_assets
    find_by_name("all_assets")
  end

  def self.cloud_compute_enabled
    Account.current.advanced_cloud_hierarchy_migration? && !Account.current.itam_cloud_compute_old?
  end

  def current_user_view
    Cmdb::Filters::AssetPersonalisedColumnsView.where("filter_id=? AND user_id=? AND filter_type_id=?",self.id, User.current.id, Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:default_asset_filter]).first
  end
end
