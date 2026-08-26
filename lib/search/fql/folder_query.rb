# frozen_string_literal: true

module Search
  class Fql
    class FolderQuery < GenericQuery
      def initialize(key:, values:)
        @values = values
        @all_ids = nil
        @all_ids = Account.current.folders.ids unless size_within_limit?
        super(key: key, values: @values, all_ids: @all_ids)
      end

      # Call sites (e.g. solution article full-text search) use this name; it matches +build_condition+ on +GenericQuery+.
      alias_method :build_freshquery, :build_condition

      private

      def size_within_limit?
        @values.size * 2 <= Account.current.folders.size
      end
    end
  end
end
