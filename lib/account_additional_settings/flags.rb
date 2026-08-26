module AccountAdditionalSettings::Flags
  FLAGS_YAML = YAML.load_file(Rails.root.join('config/temp_features.yml'))
  FLAGS = FLAGS_YAML["flags"]
  FLAG_DEPENDENCIES = FLAGS_YAML['required_flags']

  FLAGS.each do |flag|
    define_method :"#{flag}?" do
      !!(base_obj && base_obj.flags && base_obj.flags[flag])
    end

    define_method :"enable_#{flag}!" do
      return false unless flag_dependency_met?(flag)
      data = account_additional_settings.flags || {}
      data = data.is_a?(String) ? JSON.parse(data) : data
      if data[flag].blank?
        data[flag] = true
        save_flags data
        flag_callbacks(flag, :enable)
      end
      return true
    end

    define_method :"clear_#{flag}!" do
      data = account_additional_settings.flags || {}
      data = data.is_a?(String) ? JSON.parse(data) : data
      unless data.blank?
        if data.has_key?(flag)
          data.delete(flag)
          save_flags data
          flag_callbacks(flag, :clear)
          return true
        end
      end
    end

    define_method :"toggle_#{flag}!" do
      if public_send(:"#{flag}?")
        public_send(:"clear_#{flag}!")
      else
        public_send(:"enable_#{flag}!")
      end
    end
  end

  def append_flags(args)
    return if args.blank?

    (args - FLAGS).each  do |flag|
      NewRelic::Agent.notice_error(RuntimeError.new("Missing Flag - #{flag}"), {account_id: id})
      args.delete(flag)
    end
    data = account_additional_settings.flags || Hash.new
    args.each do |flag|
      data[flag] = true
    end
    account_additional_settings.flags = data.presence
  end

  def flag_dependency_met?(flag)
    required_flags = FLAG_DEPENDENCIES&.dig(flag.to_s, 'required_flags')
    return true if required_flags.blank?

    required_flags.all? { |required_flag| Account.current.safe_send("#{required_flag}?") }
  end
  private

  def save_flags flags
    account_additional_settings.flags = flags.presence
    account_additional_settings.save!
  end

  def base_obj
    account_additional_settings_from_cache
  end

  # can we used to add other callbacks
  def flag_callbacks(flag, flag_action)
    flags_callbacks_for_im_sandbox_accounts(flag, flag_action)
  end

  def im_reverse_sync(flag_action, flag_name, options = {})
    safe_send("#{flag_action}_#{flag_name}!")
  end

  def flags_callbacks_for_im_sandbox_accounts(flag, flag_action)
    return true if Rails.env.test? || !reverse_sync_for_im_sandbox_accounts?
    SidekiqWorker.enqueue(InstanceManagement::ReverseSyncWorker, {
      account_id: id,
      entity_api_name: flag,
      operation: flag_action
    })
  end
end
