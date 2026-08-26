class AuditLog::Transformers::Subscription < AuditLog::Transformers::Base

  def transform_description
    humanize_state_changes(@action,@entry[:content][:changes])
  end

  private

  def t(key, options)
    I18n.t("audit_log.subscription.description.#{key}", **options)
  end

  def humanize_state_changes(action, changes)
  	case action.to_sym
  	when :update
      changes.except!(:subscription_plan_id)
      currency_name_changes = changes.delete(:currency_name)
  		(changes || {}).map do |attribute, state_change|
        key = "#{attribute}_update".to_sym
        state_change[0] = "---".freeze if state_change[0].blank?
        state_change[1] = "---".freeze if state_change[1].blank?
        old_value, new_value = state_change[0], state_change[1]
        if attribute.to_sym == :amount
          old_currency, new_currency = currency_name_changes.present? ? currency_name_changes : [currency_name, currency_name]
          old_value = "#{old_value} #{old_currency}"
          new_value = "#{new_value} #{new_currency}"
        end
        t(key, {"old_#{attribute}": old_value,"new_#{attribute}": new_value})
  		end
  	end
  end

  def object_type(content)
    "plans&billing".freeze
  end

  def object_name(properties)
    I18n.t("audit_log.transformer.object_name.plan_details")
  end

  def currency_name
    @entry.dig(:content, :properties, :currency_name).to_s
  end

end