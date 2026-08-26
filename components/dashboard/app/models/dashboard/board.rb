# frozen_string_literal: true

class Dashboard::Board < ApplicationRecord
  self.table_name = 'dashboards'

  xss_sanitize only: [:name], html_amp_sanitize: [:name]

  attr_accessor :visibility

  belongs_to_account

  belongs_to :user, class_name: 'User'

  has_many :widgets, class_name: 'Dashboard::Widget', dependent: :destroy, foreign_key: 'dashboard_id'

  belongs_to :updated_by_user, class_name: 'User', foreign_key: 'updated_by'

  accepts_nested_attributes_for :widgets, allow_destroy: true

  has_one :accessible, class_name: 'Admin::UserAccess', as: 'accessible', dependent: :destroy

  accepts_nested_attributes_for :accessible, update_only: true

  before_save :record_updated_by, if: :is_shared

  before_create :validate_dashboard_count, if: :is_shared

  # the statement -- touch: true -- in widget.rb -> belongs_to :dashboard, class_name: 'Dashboard::Board', touch: true
  # Causes N+1 query as it updates dashboard updated_at column after every widget is created/updated/destroyed
  # Going with the below mentioned approach ensures that N+1 query is resolved.
  # Side Affects - This statement is executed whenever dashboard is saved and update_at is changed even if no widgets were involved.
  after_save -> { touch }

  def record_updated_by
    self.updated_by = User.current&.id
  end

  Dashboard::Constants::WIDGET_MODULE_NAMES.each do |module_name|
    define_method "#{module_name}_widgets" do
      widgets.send("#{module_name}s").to_a
    end
  end

  def translated_name
    return name if is_shared
    I18n.t('js_translations.agent_dashboard.team_dashboard.list.default')
  end

  def validate_dashboard_count
    return unless User.current.agent.shared_dashboards.count >= Dashboard::Constants::SHARED_DASHBOARD_MAX_COUNT
    errors.add(:base, I18n.t('js_translations.agent_dashboard.team_dashboard.dashboard_limit.create'))
    throw(:abort)
  end
end
