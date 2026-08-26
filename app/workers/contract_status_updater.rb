class ContractStatusUpdater < BaseWorker

	sidekiq_options queue: :contract_status

	include Contract::ContractConstants

	def perform(args)
		account= Account.current
		activate_contracts(account)
		modify_contract_status(account)
		notify_renewing_or_expiring_contracts(account)
    return if !account.saas_management_enabled?
    Cmdb::ApplicationInsight.generate_usage_insights(account)
    Cmdb::ApplicationInsight.generate_spend_and_savings(account)
	end

	private
		def modify_contract_status(account)
			account.renewals.active.where("end_date < '#{Time.zone.now.to_fs(:db)}'").each do |r|
				begin
					r.status = STATUS_KEYS_BY_TOKEN[:expired]
					r.save!
          auto_renew(r) if r.auto_renew
				rescue => err
					NewRelic::Agent.notice_error(err)
				end
			end
		end

		def activate_contracts(account)
			account.renewals.where("(start_date <= '#{Time.zone.now.to_fs(:db)}' or start_date IS NULL) and history_type in (?) and (status in (?) or (status= ? and approver_id is NULL))",
				[HISTORY_KEYS_BY_TOKEN[:current], HISTORY_KEYS_BY_TOKEN[:future]],[STATUS_KEYS_BY_TOKEN[:approved],STATUS_KEYS_BY_TOKEN[:esigned]],STATUS_KEYS_BY_TOKEN[:draft]).each { |r|
				r.process_approval(STATUS_KEYS_BY_TOKEN[:active])
			}
		end

		def notify_renewing_or_expiring_contracts(account)
      contracts_to_notify = account.cmdb_contracts.joins('join cmdb_contract_renewals on cmdb_contracts.id = cmdb_contract_renewals.contract_id').
                      where(['cmdb_contract_renewals.status = ? and notify_expiry = ? and expiry_notified = ? and DATE_SUB(cmdb_contract_renewals.end_date, INTERVAL notify_before DAY) < ? and history_type = ?',
                      STATUS_KEYS_BY_TOKEN[:active], true, false, Time.zone.now.to_fs(:db), HISTORY_KEYS_BY_TOKEN[:current]]).includes(:current_data)
			return if contracts_to_notify.empty?
      contracts_to_notify.each do |contract|
        if contract.auto_renew
          email_notification = contract.workspace.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::CONTRACT_RENEWAL_NOTIFICATION)
          Itil::Notifier.send_with_sidekiq(:contract_renewal_notification, contract.current_data, email_notification)
        else
          email_notification = contract.workspace.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::CONTRACT_EXPIRY_NOTIFICATION)
          Itil::Notifier.send_with_sidekiq(:contract_expiry_notification, contract.current_data, email_notification)
        end
      end
			account.cmdb_contracts.where(id: contracts_to_notify.collect(&:id)).update_all(expiry_notified: true)
		end

    def auto_renew(current_renewal)
      contract = current_renewal.contract
      return if contract.renewal || current_renewal.start_date.nil?
      begin
        new_renewal = current_renewal.dup.tap do |r|
          r.history_type = HISTORY_KEYS_BY_TOKEN[:future]
          r.renewal_type = RENEWAL_TYPE_TOKEN_OPTIONS[:renewal]
          r.start_date = current_renewal.end_date + 1.day # auto renewal starts from the next day of base contract's end date
          r.end_date = r.start_date + (current_renewal.end_date - current_renewal.start_date)
          r.approval_processed_at = current_renewal.approval_processed_at
          r.status = STATUS_KEYS_BY_TOKEN[:approved]
          if contract.software_contract? && (line_items = current_renewal.renewal_items)
            r.renewal_items_attributes = build_renewal_items(line_items)
          end
        end
        new_renewal.renewal_schedule = true
        new_renewal.save!
      rescue => e
        Rails.logger.error "Error during Contract Auto Renewal #{current_renewal.inspect}\n#{e.message}"
      end
    end

    def build_renewal_items(line_items)
      line_items.each_with_object([]) { |item, object| object << item.attributes.except('id', 'renewal_id') if item.pricing_model != PRICING_MODEL_KEYS_BY_TOKEN[:one_time] }
    end
end
