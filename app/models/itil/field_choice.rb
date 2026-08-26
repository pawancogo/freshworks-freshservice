# frozen_string_literal: true
class Itil::FieldChoice < ApplicationRecord
  #Intended to be an abstract class
  
  include Itil::RestrictIfDefault

  self.primary_key = :id
  self.table_name = 'itil_field_choices'
  default_scope -> { order(:position) }
  
  belongs_to_account
  
  xss_sanitize only: [:value], plain_sanitizer: [:value]

  acts_as_list scope: [:account_id,:field_type]

  alias_attribute :is_default, :default
  alias_attribute :name, :value
  
  
  FIELD_TYPE = {
    ticket_source: 1,
    cmdb_application_source: 2,
    cmdb_application_user_source: 3,
    cmdb_config_item_source: 4
  }.freeze
  
end