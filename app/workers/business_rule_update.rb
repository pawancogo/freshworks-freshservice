# frozen_string_literal: true

class BusinessRuleUpdate < BaseWorker
  sidekiq_options queue: :scripts, retry: 3

  def perform(params)
    klass = ActiveRecord::Base.const_get(params[:mod])
    obj = klass.find(params[:id])

    obj.biz_rules_check(params[:events].map! { |event| event.to_sym })
  end
end
