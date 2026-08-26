# frozen_string_literal: true
module CloudSync
  class Metadata
    include ActiveModel::Validations

    attr_reader :origin, :category, :sub_category, :action, :started_at, :trace_id, :transaction_id,
                :account_id, :payload_type, :job_id, :page_index, :config_id, :app_id, :payload_id,
                :asset_type, :fs_domain, :tenant_id, :provider_ref_id, :is_sync_status_enabled

    def initialize(metadata)
      initialize_attributes(metadata)
    end

    def valid?
      validator = ::CloudSync::Validation.new(@metadata)
      return true if validator.valid?
      Rails.logger.error("Metadata invalid for transaction id #{@transaction_id}:::: error #{validator.errors.errors}")
      false
    end

    private

    def initialize_attributes(metadata)
      @metadata = metadata
      @origin = metadata[:origin]
      @category = metadata[:category]
      @sub_category = metadata[:sub_category]
      @action = metadata[:action]
      @started_at = metadata[:started_at]
      @trace_id = metadata[:trace_id]
      @transaction_id = metadata[:transaction_id]
      @account_id = metadata[:account_id]
      @payload_type = metadata[:payload_type]
      @job_id = metadata[:job_id]
      @page_index = metadata[:page_index]
      @fs_domain = metadata[:fs_domain]
      @tenant_id = metadata[:tenant_id]
      @config_id = metadata[:config_id]
      @app_id = metadata[:app_id]
      @payload_id = metadata[:payload_id]
      @provider_ref_id = metadata[:provider_ref_id]
      @is_sync_status_enabled = metadata[:is_sync_status_enabled]
    end
  end
end
