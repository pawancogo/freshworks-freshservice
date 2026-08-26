# frozen_string_literal: true
module Itil
  class ProbeDataTrend < ApplicationRecord
    self.table_name = 'itil_probe_data_trends'
    self.primary_key = :id

    belongs_to_account
    belongs_to :probe, class_name: 'Itil::Probe'

    validates_presence_of :version
  end
end
