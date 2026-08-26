# frozen_string_literal: true

module Dashboard::Widgets
  module ConfigData
    include ::Dashboard::Constants

    SCORECARD_ATTRIBUTES.each do |attribute|
      define_method("#{attribute}=") do |updated_value|
        merge_config_data(attribute => updated_value)
      end
    end

    CHART_ATTRIBUTES.each do |attribute|
      define_method("#{attribute}=") do |updated_value|
        merge_config_data(attribute => updated_value)
      end
    end

    AGENT_AVAILABILITY_ATTRIBUTES.each do |attribute|
      define_method("#{attribute}=") do |updated_value|
        merge_config_data(attribute => updated_value)
      end
    end

    def filter_id=(updated_value)
      default_filter_info, custom_filter_info = default_filter_id?(updated_value) ? [updated_value, nil] : [nil, updated_value]
      merge_config_data(filter_id: default_filter_info)
      updated_value = custom_filter_info
      super
    end

    def filter_id
      return config_data[:filter_id] if config_data[:filter_id]
      super
    end

    def config_data
      data = read_attribute(:config_data)
      if data
        data = JSON.parse(data) if data.is_a?(String)
        data.symbolize_keys
      end
    end

    def config_data=(value)
      write_attribute(:config_data, value.to_json) unless value.nil?
    end

    private

    def merge_config_data(updated_config)
      self.config_data = HashWithIndifferentAccess.new((config_data || {}).merge(updated_config))
      # need to revisit the below if subfilter will be added in ticket/pcr widgets
      self.config_data = config_data.delete_if { |key, _value| key.to_sym == :sub_filter_id } unless  module_type == MODULE_NAME_VS_TYPE[:task]
      filter_id # why are we returning only filter_id
    end

    # TODO: make this generic across modules
    def default_filter_id?(filter_id)
      return false if filter_id.nil?
      if !filter_id.is_a? Integer
        filter_id_in_sym = filter_id.to_sym
        case module_type
          when MODULE_NAME_VS_TYPE[:ticket]
            Helpdesk::Filters::CustomTicketFilter::DEFAULT_FILTERS.key?(filter_id) || filter_id_in_sym.eql?(:requested_by_me) || filter_id_in_sym.eql?(:on_hold)
          when MODULE_NAME_VS_TYPE[:change]
            Itil::Filters::CustomChangeFilter.default_field_filters.key?(filter_id_in_sym)
          when MODULE_NAME_VS_TYPE[:problem]
            Itil::Filters::CustomProblemFilter.default_field_filters.key?(filter_id_in_sym)
          when MODULE_NAME_VS_TYPE[:release]
            Itil::Filters::CustomReleaseFilter.default_field_filters.key?(filter_id_in_sym)
          when MODULE_NAME_VS_TYPE[:task]
            if Account.current.itsm_task_search?
              Itil::ItTask::TASK_FILTERS.include?(filter_id.to_sym) || Task::Filters::CustomTaskFilter.default_views.any? { |view| view[:id] == filter_id.to_s }
            else
              Itil::ItTask::TASK_FILTERS.include?(filter_id.to_sym)
            end
          when MODULE_NAME_VS_TYPE[:onboarding]
            Onboarding::Filters::CustomRequestFilter::DEFAULT_FILTERS.key?(filter_id_in_sym)
          when MODULE_NAME_VS_TYPE[:offboarding]
            Offboarding::Filters::CustomRequestFilter::DEFAULT_FILTERS.key?(filter_id_in_sym)
          when MODULE_NAME_VS_TYPE[:journey]
            Dashboard::Services::Journey
              .new(current_account: Account.current, current_user: User.current)
              .default_journey_filters
              .map { |filter| filter[:id] }.include?(filter_id_in_sym.to_s)
        end
      end

    end
  end
end
