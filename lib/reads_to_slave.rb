# frozen_string_literal: true

# use this module when you want all actions and <event>_action filters
# to be run on replica
module ReadsToSlave
  extend ActiveSupport::Concern

  private

  def select_shard(&block)
    super { run_on_replica(&block) }
  end
end
