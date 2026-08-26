# frozen_string_literal: true

module DynamicUi
  module WidgetConfig
    include DynamicUi::LnbConstants

    # Keys are enum strings (Rails enum converts: lnb: 1 → 'lnb' as key)
    MODULE_MAP = {
      'lnb' => LNB
    }.freeze

    LOOKUP_MAP = {
      'lnb' => { lookup: LNB_LOOKUP, ids: LNB_IDS, child_lookups: LNB_CHILD_LOOKUPS }
    }.freeze

    VALID_IDS_MAP = {
      'lnb' => LNB_VALID_IDS
    }.freeze

    CHILDREN_INHERIT_PINNED = {
      'lnb' => true
    }.freeze

    def self.valid_ids_for(module_type)
      VALID_IDS_MAP[module_type]
    end

    def self.children_inherit_pinned?(module_type)
      CHILDREN_INHERIT_PINNED.fetch(module_type, false)
    end
  end
end
