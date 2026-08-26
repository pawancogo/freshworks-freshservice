  class Helpdesk::Dispatcher

    def self.enqueue(args)
      unless Account.current.spam_email?
        newrelic_begin_rescue(args) {
          SidekiqWorker.enqueue(Admin::Dispatcher::TicketWorker, args)
        }
      end
    end

    def initialize params
      @account    = Account.current
      @user       = params[:user_id].blank? ? nil : @account.all_users.find(params[:user_id])
      @ticket     = @account.tickets.find(params[:ticket_id])
      @is_webhook = params[:is_webhook]
    end

    def execute
      Time.use_zone(@account.time_zone) {
        rules_matched = execute_rules unless @is_webhook
        @ticket.autoreply unless @account.workflow_feature_enabled?
        @ticket.save if rules_matched
      }
      Helpdesk::MlTicketFieldSuggester.enqueue(@ticket) if @account.features_included?(:ml_tfs)
    rescue => e
      NewRelic::Agent.notice_error(e)
      raise e
    end

    private

    def execute_rules
      evaluate_on = @ticket
      rules_matched = false
      cascade_dispatcher = @account.features_included?(:cascade_dispatchr)

      @account.va_rules.each do |vr|
        is_a_match = vr.pass_through(@ticket,nil,@user)
        rules_matched = true if is_a_match
        next if cascade_dispatcher
        return rules_matched if rules_matched
      end
      rules_matched
    end

end