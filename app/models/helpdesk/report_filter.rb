class Helpdesk::ReportFilter < ApplicationRecord
  self.table_name =  "report_filters"
  self.primary_key = :id

  belongs_to_account

  belongs_to :user

  serialize :data_hash

  scope :by_report_type, lambda { |report_type|
    where(report_type: report_type)
  }

  xss_sanitize only: [:filter_name], plain_sanitizer: [:fiter_name]
end
