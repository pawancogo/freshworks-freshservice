class SandboxMapperData < ActiveRecord::Base
  not_sharded
  self.table_name = 'sandbox_mapper_data'

  belongs_to :sandbox_job, class_name: 'SandboxJob', inverse_of: :sandbox_mapper_data
end
