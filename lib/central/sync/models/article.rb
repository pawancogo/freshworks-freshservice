# frozen_string_literal: true

module Central::Sync::Models
  class Article < Base
    attr_reader :status

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'solution_articles',
        updated_at: 'solution_articles'
      },
      in: {
        id: 'solution_articles'
      },
      equals: {
        status: 'solution_articles'
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @status = Solution::Constants::STATUS_KEYS_BY_TOKEN[args[:status].to_sym] if args[:status].present?
    end

    private

    def association
      :solution_articles
    end
  end
end
