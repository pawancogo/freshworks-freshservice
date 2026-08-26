# frozen_string_literal: true

module Ticket
  module ChangeConstants
    include Ticket::ItilCommonConstants
    CHANGE_INDEX_FIELDS = INDEX_FIELDS + %w(filter page per_page change_type offset source)
    CNAME_FIELDS = [change: {}]
    MULTI_CHANGE_DISPLAY_IDS = [item_ids: []]
    CHANGE_UPDATE_FIELDS = UPDATE_FIELDS + CHANGE_INDEX_FIELDS + CNAME_FIELDS + MULTI_CHANGE_DISPLAY_IDS
    CHANGE_TYPE = 'change'
    CHANGE_CAUSE_TYPE = 'change_cause'
    SOURCES = %w[freddy_rca].freeze
  end
end
