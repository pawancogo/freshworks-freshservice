# frozen_string_literal: true
class Cmdb::ApplicationInsight < ApplicationRecord
  self.table_name = 'cmdb_application_insights'
  self.primary_key = :id
  belongs_to_account
  belongs_to :application, class_name: 'Cmdb::Application'

  include Software::ApplicationInsightConcern

  # NOTE
  # callbacks needs to be considered in feature data drop, if added here.
  # For now data drop is just a mysql DELETE operation. It won't consider callbacks.
end
