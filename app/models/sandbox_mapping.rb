class SandboxMapping < ApplicationRecord

  self.table_name = 'sandbox_mapping'
  self.primary_key = :id

  belongs_to :sandbox_job, class_name: 'SandboxJob', inverse_of: :sandbox_mapping
end
