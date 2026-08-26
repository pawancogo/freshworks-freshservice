# frozen_string_literal: true
module Itil
  class ScanAgentDataTrend < ApplicationRecord
    self.table_name = 'itil_scan_agent_data_trends'
    self.primary_key = :id

    belongs_to_account
    belongs_to :scan_agents, class_name: 'Itil::ScanAgent'

    validates_presence_of :version
  end
end
