module Admin::Dispatcher

  class TicketWorker < BaseWorker

    sidekiq_options queue: :dispatcher

    def perform args
      dispatchr = Helpdesk::Dispatcher.new(args)
      dispatchr.execute
    end
  end

  class ItilBaseWorker < BaseWorker
  	sidekiq_options queue: :dispatcher

  	attr_accessor :account

  	def perform args
      newrelic_begin_rescue(args) {
        self.account = Account.current
        doer = self.account.users.find(args[:doer_id])
        evaluate_on = module_scoper.find(args[:module_id])
        rules_matched = check_rules(evaluate_on, doer)
        evaluate_on.save if rules_matched
      }
    end
    
    def check_rules(evaluate_on, doer)
      rules_matched = false
      cascade_dispatcher = self.account.features_included?(:cascade_dispatchr)
      
      rules_scoper.each do |vr|
        is_a_match = vr.pass_through(evaluate_on,nil,doer)
        rules_matched = true if is_a_match
        next if cascade_dispatcher
        return rules_matched if rules_matched
      end
      rules_matched
    end
  end

  class ChangeWorker < ItilBaseWorker
    def module_scoper
      self.account.itil_changes
    end

    def rules_scoper
      self.account.change_va_rules
    end
  end

end