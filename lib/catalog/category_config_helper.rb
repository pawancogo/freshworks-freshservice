# frozen_string_literal: true

module Catalog
  module CategoryConfigHelper
    def catalog_hierarchy_max_level
      BaseRedis.get_key( Itil::RedisKeys::CATALOG_HIERARCHY_LEVEL) || Catalog::Category::CATEGORY_HIERARCHY_MAX_LEVEL
    end
  end
end
