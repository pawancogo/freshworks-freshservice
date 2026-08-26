# frozen_string_literal: true
unless Rails.env.production?
  module DataPopulator
    class DepartmentPopulator < BasePopulator
      sidekiq_options queue: :data_populator
    end
  end
end
