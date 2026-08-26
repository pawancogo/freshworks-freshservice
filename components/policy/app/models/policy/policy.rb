# frozen_string_literal: true

module Policy
  class Policy < ApplicationRecord
    include ::Policy::Concerns::BasePolicy

    # This class is kept minimal - it's primarily for associations
  end
end
