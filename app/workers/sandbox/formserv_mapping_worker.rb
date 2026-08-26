# frozen_string_literal: true
module Sandbox
  class FormservMappingWorker < BaseWorker
    sidekiq_options queue: :im_sandbox, retry: 0

    def perform(args)
      model_name = args[:model_name].constantize
      query_hsh = args[:query_hsh]
      query_hsh.merge!({account_id: Account.current.id}) unless query_hsh.key?(:account_id)
      record = args[:query_model].constantize.find_by(query_hsh)
      fields_before_update = args[:fields_before_update]
      fields_after_update = args[:fields_after_update]

      Sandbox::MarkFormservFieldChanges.new(model_name.name.underscore, record, fields_before_update, fields_after_update).perform
    end
  end
end
