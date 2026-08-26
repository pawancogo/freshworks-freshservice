# frozen_string_literal: true

module Dashboard
  module AccountAssociation
    extend ActiveSupport::Concern

    included do
      has_many :dashboards, class_name: 'Dashboard::Board'
      has_many :dashboard_widgets, class_name: 'Dashboard::Widget'
      has_many :team_dashboards, -> { where(is_shared: true) }, class_name: 'Dashboard::Board'
    end
  end
end
