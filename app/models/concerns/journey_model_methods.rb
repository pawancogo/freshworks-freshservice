# frozen_string_literal: true

module JourneyModelMethods
  extend ActiveSupport::Concern

  included do
    # Override Tableless: extract IDs from query args and build records via model-specific build method.
    # Enables polymorphic association (e.g. ModuleMapping#secondary_requestable) via find_by_sql -> _load_from_sql.
    def self._query_by_sql(*args)
      first_arg = get_first_arg(args)
      ids = extract_ids_from_arg(first_arg)
      return [] unless respond_to?(:build, true)

      send(:build, ids.presence) || []
    end

    def self._load_from_sql(rows, &block)
      rows
    end
  end

  module ClassMethods
    def get_first_arg(args)
      first = args&.first
      return nil unless first.respond_to?(:ast)
      first.ast&.cores&.first&.wheres&.first&.right
    end

    def where(condition)
      ids = extract_ids_from_condition(condition)
      return [] if ids.blank?

      ids = Array(ids)
      send(:build, ids)
    end

    def extract_ids_from_arg(first_arg)
      return [] if first_arg.blank?

      if first_arg.is_a?(Array)
        first_arg.map(&:value)
      elsif first_arg.is_a?(Arel::Nodes::Equality)
        [first_arg.right.value_before_type_cast]
      elsif first_arg.is_a?(Arel::Nodes::HomogeneousIn)
        first_arg.values
      elsif first_arg.respond_to?(:value_before_type_cast) && first_arg.value_before_type_cast&.present?
        [first_arg.value_before_type_cast]
      else
        []
      end
    end

    # Override in JourneyRequestActivity to support display_id
    def extract_ids_from_condition(condition)
      condition[:id]
    end
  end

  def method_missing(method, *args, &block)
    Rails.logger.error("Method missing called for #{self.class.name}##{method} #{args.inspect}")
  end
end
