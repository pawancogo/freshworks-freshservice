# frozen_string_literal: true
module Software::ApplicationInsightConstants
  DEFAULT_FIELDS = %w(reviewed usage_type)
  INDEX_FIELDS = %w(k version format type).freeze
  INDEX_LIMIT = 200
  INSIGHT_TYPES = {
    compliances: 'compliances',
    usage: 'usage',
    operational: 'operational'
  }
end
