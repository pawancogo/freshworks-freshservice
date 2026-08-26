module Integrations
  class RuleActionHandler

    def slack_trigger act_on, act_hash
      if act_hash.present?
        triggered_event = act_hash.delete(:triggered_event)
        act_hash.delete(:external_attr)
        options = {
          :act_hash => act_hash,
          :act_on_id => act_on.id,
          :act_on_class => act_on.class.name,
          :triggered_event => triggered_event,
          :operation_event => "execute_rule".freeze,
          :operation_name => "slack".freeze
        }
        #Integrations::IntegrationsWorker.perform_async(options)
        SidekiqWorker.enqueue(Integrations::OperationsHandlerWorker::SlackWorker,options)
      end
    end
  end
end