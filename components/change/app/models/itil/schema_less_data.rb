# frozen_string_literal: true

module Itil
  class SchemaLessData < ApplicationRecord
    self.table_name = :itil_schema_less_details
    self.primary_key = :id

    belongs_to_account
    belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id
  end
end
