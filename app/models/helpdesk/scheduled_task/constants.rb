class Helpdesk::ScheduledTask
  module Constants
    extend ActiveSupport::Concern
    CONSECUTIVE_FAILUERS_LIMIT = 7

    CRON_FREQUENCY_IN_HOURS = 1.hour
    
    FREQUENCY_NAME_TO_TOKEN = { :hourly   => 0,
                                :daily    => 1,
                                :weekly   => 2,
                                :monthly  => 3
                              }
    FREQUENCY_TOKEN_TO_NAME = FREQUENCY_NAME_TO_TOKEN.invert

    FREQUENCY_UNIT = { :hourly   => 1.hour,
                       :daily    => 1.day,
                       :weekly   => 7.day,
                       :monthly  => 1
                     }
    
    STATUS_NAME_TO_TOKEN = { :available    => 0,
                             :enqueued     => 1,
                             :in_progress  => 2,
                             :disabled     => 3,
                             :expired      => 4
                            }
    STATUS_TOKEN_TO_NAME = STATUS_NAME_TO_TOKEN.invert

    SCHEDULABLE_ALIAS = { 
      'Helpdesk::ReportFilter' => :scheduled_report, 
      'Itil::CustomReport' => :itil_scheduled_report,
      'Reports::BuildNoActivity' => :build_no_activity,
      'Reports::ItilBuildNoActivity' => :itil_build_no_activity
    }

    SCHEDULABLE_WORKER = {
      itil_scheduled_report: ::Reports::ItilScheduledReports,
      build_no_activity: ::Reports::BuildNoActivity,
      itil_build_no_activity: ::Reports::ItilBuildNoActivity
    }

    INACTIVE_STATUS = [ STATUS_NAME_TO_TOKEN[:disabled], STATUS_NAME_TO_TOKEN[:expired] ]
    
    ACCOUNT_INDEPENDENT_TASKS = [ :build_no_activity, :itil_build_no_activity ]
  end
end