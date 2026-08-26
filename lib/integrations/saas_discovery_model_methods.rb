# frozen_string_literal: true
module Integrations::SaasDiscoveryModelMethods
  STATUS_CODE_TO_STR = {
    1 => 'success',
    2 => 'failure',
    3 => 'auth_failure',
    101 => 'unknown'
  }

  def self.included(base)
    base.xss_sanitize only: [:name], plain_sanitizer: [:name]

    base.before_create :set_service_type
    base.after_commit :enable_app, on: :create
    base.after_commit :share_app_context, on: [:create, :update, :destroy], unless: -> { from_orchestrator }
    base.after_commit :disable_app, on: :destroy

    attr_accessor :from_orchestrator
    base.serialize :options, Hash
  end

  def status=(stat)
    stat = stat.to_i
    self[:status_code] = STATUS_CODE_TO_STR.key?(stat) ? stat : STATUS_CODE_TO_STR.key('unknown')
  end

  def status
    # Status codes are grouped into either Green or Red status.
    # Based on the integration requirement and orchestrator service's capability, we can have several
    # status groups to expose to the users in the app.
    case status_code
    when 1
      'success'
    when 2, 3, 101
      'failed'
    end
  end

  # @overridden options reader since parent(cloud_service model) is reading a JSON string
  def options
    read_attribute(:options)
  end

  # @overridden options writer since parent(cloud_service model) is writing a JSON string
  def options=(value)
    write_attribute(:options, value)
  end

  private

  def share_app_context
    begin
      response = Integrations::SaasDiscoveryConnector.new.send_app_context(app_context)
      raise unless response[:status] == 200
    rescue
      unless app_action == 'app_deregister'
        update_columns({status_code: STATUS_CODE_TO_STR.key('unknown'), last_audit_time: Time.zone.now})
        reload
      end
    end
  end

  def app_action
    if transaction_include_any_action?([:create])
      'app_register'
    elsif destroyed?
      'app_deregister'
    else
      'app_update'
    end
  end
end
