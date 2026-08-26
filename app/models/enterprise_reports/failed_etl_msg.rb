module EnterpriseReports
  class FailedEtlMsg < ApplicationRecord
    self.table_name = "failed_etl_msgs"
    self.primary_key = :id
    
    FAILURE_TYPE = {
      :redis       => 1,
      :sqs         => 2,
      :time_delay  => 3
    }
  end
end