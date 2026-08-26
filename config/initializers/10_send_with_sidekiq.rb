# frozen_string_literal: true

module Sidekiq
  module MessageSending
    def send_with_sidekiq(method, *args)
      return if Account.current.spam_email?
      
      LoadBalancedSidekiqWorker.enqueue(EmailDelivery, sk_job_params(method, args))
    end

    def send_later_with_sidekiq(method, delay, *args)
      return if Account.current.spam_email?
      
      LoadBalancedSidekiqWorker.enqueue_at(delay, EmailDelivery, sk_job_params(method, args))
    end

    private

    def sk_job_params(method, args)
      { performable:  Sidekiq::Performable.enqueue(self, method.to_sym, args) }
    end
  end                               
end

ActionMailer::Base.extend(Sidekiq::MessageSending)