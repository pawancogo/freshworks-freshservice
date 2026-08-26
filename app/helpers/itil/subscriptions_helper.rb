module Itil::SubscriptionsHelper

	include Subscription::Currencies::Constants
	include Itil::StateCodeHelper

 # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
	def get_diff_features(plan, sub = nil, trial_higher_plan = false )
		# current_account.reload
		sub ||= current_account.subscription
		current_plan_feature = SubscriptionPlan.get_plan_features(sub.plan_canon_name)

		if SubscriptionPlan::FR_PROJECT_PLANS.key?(sub.subscription_plan_id)
			case
			when current_account.features_included?(:project)
				current_plan_feature.push(:project)
			when current_account.features_included?(:fr_project)
				current_plan_feature.push(:fr_project)
			end
		end

		# Getting frozen array in some cases hence duping the array
		to_plan_features = SubscriptionPlan.get_plan_features(plan.canon_name)
		to_plan_feature = to_plan_features.deep_dup

    	if SubscriptionPlan::FR_PROJECT_PLANS.value?(plan.name)
      		current_account.add_new_gen_pm ? to_plan_feature.push(:fr_project) : to_plan_feature.push(:project)
    	end

		if(trial_higher_plan)
			diff_features = to_plan_feature - current_plan_feature
		else
			diff_features = (current_plan_feature) - to_plan_feature
		end

		if diff_features.include?(:itil_modules) # convert itil modules into unique names
			diff_features.delete(:itil_modules)
			diff_features.push(:problem_module, :change_module, :release_module)
		end
		diff_features = diff_features & ::Account::ItilAccount::DOWNGRADE_FEATURE_LIST
		handle_ola_sla_diff(diff_features)
    diff_features.delete(:secret_groups) unless current_account.secret_groups_enabled?
    if ([:secret_groups, :advanced_access_control, :agent_assignability] - diff_features).blank?
        diff_features.delete(:agent_assignability)
        diff_features.delete(:advanced_access_control)
        diff_features.delete(:secret_groups)
        diff_features.push(:access_controls_pro)
    end
		# add forest additional features
		if %w(Forest Enterprise).include?(sub.subscription_plan.display_name) && plan.name != 'Enterprise'
			diff_features.push(:custom_asset_pricing) if sub.forest?
			if !sub.trial? && (sub.agent_limit && sub.agent_limit >= Subscription::AGENT_LIMIT_FOR_DEDICATED_SUPPORT_AGENT)
				diff_features.push(:dedicated_customer_success_manager)
				diff_features.push(:uptime_guarantee) if sub.forest?
			end
		end

		diff_features.delete(:freshrelease) if diff_features.include?(:fr_project)
		diff_features = diff_features - [:custom_domain, :custom_ssl]

		addons_removed = get_addons_lost(plan, sub)
		diff_addons = addons_removed.select { |feat| to_plan_feature.exclude?(feat.to_sym) }

		return diff_features, diff_addons
	end
 # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

  def handle_ola_sla_diff(diff_features)
    if diff_features.include?(:customer_olas)
      diff_features.delete(:customer_slas)
    else
      diff_features.delete(:customer_olas)
    end
  end

	def get_rem_days_text(rem_days)
	    if rem_days < 0
	    	show_txt = t('expired')
	   	elsif rem_days < 1
			show_txt = "#{distance_of_time_in_words(@subscription.next_renewal_at, Time.now.to_s)} left"
		else
			show_txt = "#{pluralize(rem_days, 'day', 'days')} left"
		end
		return "<span class='big-text'>(#{show_txt})</span>".html_safe
	end

	def fetch_currencies
    	currencies = current_account.currency_name != "INR" ? BILLING_CURRENCIES - ["INR"] : BILLING_CURRENCIES
			currencies = currencies - %w[ZAR BRL] # Will be removed after testing these currencies in PROD sites.
    	options_for_select(currencies, :selected => current_account.currency_name)
    end

  def get_plan_key(plan)
    plan_name = plan.display_name.downcase
    if %w(forest enterprise).include?(plan_name)
      "#{plan_name}_details"
	else
		if %w(growth gardenfeb2018 garden).include?(plan_name)
			current_account.access_analytics? ? "#{plan_name}_reports_details_new" : "#{plan_name}_details_new"
		else
			current_account.access_analytics? ? "#{plan_name}_reports_details" : "#{plan_name}_details"
		end
    end
  end

  private

	def get_addons_lost(plan,subscription)
		current_addons = current_account.addons
		return [] unless current_addons
		applicable_addons = subscription.applicable_addons(current_addons,plan)

		current_addon_names = current_addons.map(&:name)
		applicable_addon_names = applicable_addons.map(&:name)
		(current_addon_names - applicable_addon_names).map { |elem| elem.parameterize('_').gsub(/_v2|_v3/, '') }
	end

end

