# frozen_string_literal: true

module Workload::StatusCategoryConcern
  extend ActiveSupport::Concern

  included do
    def status_category
      return :delayed if delayed?
      self.class::STATUS_CATEGORY_MAPPING[status] || :in_progress
    end

    def delayed?
      return false if planned_end_date.blank? || completed?
      planned_end_date < Time.zone.now
    end

    def completed?
      self.class::RESOLVED_STATUSES.include?(status)
    end
  end
end
