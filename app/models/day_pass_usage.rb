class DayPassUsage < ApplicationRecord
  self.primary_key = :id
  serialize :usage_info, Hash
  
  include ::UtilityConcerns::CentralService

  attr_accessor :available_passes
  belongs_to_account
  belongs_to :user
  central_publishable central_target: :day_pass_usage, blueprint: DayPassUsageBlueprint, on: [:create]

  scope :on_the_day, lambda { |start_time| 
    where(granted_on: start_time)
  }

  def self.start_time
    Time.zone.now.beginning_of_day
  end

  def collect_properties_v2(options = {})
    @actor = Enrichment::Actor.new({id: user.id, name: user.name})
    super(options)
  end
end
