# frozen_string_literal: true
module Cmdb
  module AssetPricingHelper
    include Asset::Cache::CiType
    include Cmdb::CmdbConstants

    def assets_usage_pricing_v2
      total_assets = Account.current.itil_subscription.asset_limit
      total_managed_assets = managed_assets_by_pricing_v2
      {purchased: total_assets, total_used: total_managed_assets}
    end

    def assets_usage_pricing_v1
      return {} unless Account.current.itam_old_cx_pricing_ui?
      total_assets = Account.current.itil_subscription.asset_limit
      assets_discovered_by_fs = mngd_assets_discovered_by_fs
      assets_discovered_by_other_sources = mngd_assets_added_by_other_src
      {purchased: total_assets, discovered_by_fs: assets_discovered_by_fs, discovered_other_sources: assets_discovered_by_other_sources, total_used: assets_discovered_by_fs + assets_discovered_by_other_sources}
    end

    def mngd_assets_discovered_by_fs
      return 0 if Account.current.itam_advanced? # calculation logic to find customers on advanced itam with pricing v1
      Account.current.config_items.active.joins(source_mappings: :config_item_source).where(source_condition).uniq.count
    end

    def mngd_assets_added_by_other_src
      @s3_subtree_ids = Cmdb::CiType.aws_s3_bucket.subtree_ids
      if Account.current.itam_advanced?
        adv_non_s3_and_fs_asset_cnt + (adv_s3_and_non_fs_asset_cnt / 10.to_f)
      else
        basic_non_s3_and_fs_assets_cnt + (basic_s3_and_fs_assets_cnt / 10.to_f)
      end
    end

    def managed_assets_by_pricing_v2
      @s3_subtree_ids = Cmdb::CiType.aws_s3_bucket.subtree_ids
      if Account.current.itam_advanced?
        non_s3_asset_count + (s3_asset_count / 10.to_f)
      else
        count_without_s3 = Account.current.config_items.active.where('cmdb_config_items.ci_type_id NOT IN (?)', @s3_subtree_ids).count
        s3_count = Account.current.config_items.active.where('cmdb_config_items.ci_type_id IN  (?)', @s3_subtree_ids).count / 10.to_f
        count_without_s3 + s3_count
      end
    end

    def source_condition
      # existing assets condition by pricing v1
      ['cmdb_config_items.roots_ref_id = ? AND cmdb_config_items.is_discovery_enabled = ? AND cmdb_config_items.ci_type_id NOT IN (?) AND itil_field_choices.value IN (?)', CI_TYPES[:hardware], true, excluded_ci_type_cache(Account.current.id), Cmdb::CmdbHelper::MANAGED_ASSET_AUTHORS_LABEL]
    end

    def non_s3_asset_count
      sql = ActiveRecord::Base.send(:sanitize_sql_array, ['select A.id from cmdb_config_items A where A.account_id = ? and A.deleted = 0 and A.disabled = 0 and A.ci_type_id NOT IN (?) AND NOT EXISTS (select 1 from cmdb_source_mappings B join itil_field_choices C on C.account_id = B.account_id and C.field_type = ? and C.choice_id = B.source_id and C.value = ? where B.account_id = ? and B.item_type = ? and B.item_id = A.id);',
                                                          Account.current.id, @s3_subtree_ids, Itil::FieldChoice::FIELD_TYPE[:cmdb_config_item_source], Cmdb::CmdbHelper::DEVICE42_AUTHOR_LABEL, Account.current.id, Cmdb::SourceMapping::ITEM_TYPES[:config_item]])
      ActiveRecord::Base.connection.execute(sql).count
    end

    def s3_asset_count
      sql = ActiveRecord::Base.send(:sanitize_sql_array, ['select A.id from cmdb_config_items A where A.account_id = ? and A.deleted = 0 and A.disabled = 0 and A.ci_type_id IN (?) AND NOT EXISTS (select 1 from cmdb_source_mappings B join itil_field_choices C on C.account_id = B.account_id and C.field_type = ? and C.choice_id = B.source_id and C.value = ? where B.account_id = ? and B.item_type = ? and B.item_id = A.id);',
                                                          Account.current.id, @s3_subtree_ids, Itil::FieldChoice::FIELD_TYPE[:cmdb_config_item_source], Cmdb::CmdbHelper::DEVICE42_AUTHOR_LABEL, Account.current.id, Cmdb::SourceMapping::ITEM_TYPES[:config_item]])
      ActiveRecord::Base.connection.execute(sql).count
    end

    def adv_non_s3_and_fs_asset_cnt
      sql = ActiveRecord::Base.send(:sanitize_sql_array, ['select A.id from cmdb_config_items A where A.account_id = ? and A.deleted = 0 and A.disabled = 0 and A.ci_type_id NOT IN (?) AND NOT EXISTS (select 1 from cmdb_source_mappings B join itil_field_choices C on C.account_id = B.account_id and C.field_type = ? and C.choice_id = B.source_id and C.value IN (?) where B.account_id = ? and B.item_type = ? and B.item_id = A.id);',
                                                          Account.current.id, @s3_subtree_ids, Itil::FieldChoice::FIELD_TYPE[:cmdb_config_item_source], Cmdb::CmdbHelper::D42_AND_MANAGED_ASSET_AUTHORS_LABEL, Account.current.id, Cmdb::SourceMapping::ITEM_TYPES[:config_item]])
      ActiveRecord::Base.connection.execute(sql).count
    end

    def adv_s3_and_non_fs_asset_cnt
      sql = ActiveRecord::Base.send(:sanitize_sql_array, ['select A.id from cmdb_config_items A where A.account_id = ? and A.deleted = 0 and A.disabled = 0 and A.ci_type_id IN (?) AND NOT EXISTS (select 1 from cmdb_source_mappings B join itil_field_choices C on C.account_id = B.account_id and C.field_type = ? and C.choice_id = B.source_id and C.value IN (?) where B.account_id = ? and B.item_type = ? and B.item_id = A.id);',
                                                          Account.current.id, @s3_subtree_ids, Itil::FieldChoice::FIELD_TYPE[:cmdb_config_item_source], Cmdb::CmdbHelper::D42_AND_MANAGED_ASSET_AUTHORS_LABEL, Account.current.id, Cmdb::SourceMapping::ITEM_TYPES[:config_item]])
      ActiveRecord::Base.connection.execute(sql).count
    end

    def basic_non_s3_and_fs_assets_cnt
      sql = ActiveRecord::Base.send(:sanitize_sql_array, ['select A.id from cmdb_config_items A where A.account_id = ? and A.deleted = 0 and A.disabled = 0 and A.ci_type_id NOT IN (?) AND NOT EXISTS (select 1 from cmdb_source_mappings B join itil_field_choices C on C.account_id = B.account_id and C.field_type = ? and C.choice_id = B.source_id and C.value IN (?) where B.account_id = ? and B.item_type = ? and B.item_id = A.id);',
                                                          Account.current.id, @s3_subtree_ids, Itil::FieldChoice::FIELD_TYPE[:cmdb_config_item_source], Cmdb::CmdbHelper::MANAGED_ASSET_AUTHORS_LABEL, Account.current.id, Cmdb::SourceMapping::ITEM_TYPES[:config_item]])
      ActiveRecord::Base.connection.execute(sql).count
    end

    def basic_s3_and_fs_assets_cnt
      sql = ActiveRecord::Base.send(:sanitize_sql_array, ['select A.id from cmdb_config_items A where A.account_id = ? and A.deleted = 0 and A.disabled = 0 and A.ci_type_id IN (?) AND NOT EXISTS (select 1 from cmdb_source_mappings B join itil_field_choices C on C.account_id = B.account_id and C.field_type = ? and C.choice_id = B.source_id and C.value IN (?) where B.account_id = ? and B.item_type = ? and B.item_id = A.id);',
                                                          Account.current.id, @s3_subtree_ids, Itil::FieldChoice::FIELD_TYPE[:cmdb_config_item_source], Cmdb::CmdbHelper::MANAGED_ASSET_AUTHORS_LABEL, Account.current.id, Cmdb::SourceMapping::ITEM_TYPES[:config_item]])
      ActiveRecord::Base.connection.execute(sql).count
    end
  end
end
