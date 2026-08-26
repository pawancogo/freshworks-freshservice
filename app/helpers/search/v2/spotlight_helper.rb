module Search::V2::SpotlightHelper
	CREATED_WITHIN_VALUES = [
	    [ :any_time,        :any_time],
	    [ :today,             :today ],
	    [ :yesterday,     :yesterday ],
	    [ :seven_days,         :week ],
	    [ :thirty_days,       :month ],
	    [ :two_months,   :two_months ], 
	    [ :six_months,   :six_months ],
	    [ :set_date,       :set_date ]
	  ]
	DUE_BY_TYPES = [
	    [ :all_due,               :overdue ],
	    [ :due_today,             :today ],
	    [ :due_tomo,              :tomorrow ]
  	  ]

  	 FR_DUE_BY_TYPES = [
	    [ :all_due,               :overdue ],
	    [ :fr_due_today,          :today ]
  	  ]

    def created_within_list
      CREATED_WITHIN_VALUES.map { |i| [i[1], I18n.t(i[0])] }
    end

    def due_by_list
      Hash[DUE_BY_TYPES.map { |i| [i[1], I18n.t(i[0])] }]
    end
    
    def fr_due_by_list
      Hash[FR_DUE_BY_TYPES.map { |i| [i[1], I18n.t(i[0])] }]
    end


    def get_field_label(c_hash)
        if c_hash[:f_type] == :default
          key_path = "filter_options.#{(msp_enabled? && c_hash[:name].eql?('department')) ? 'company' : c_hash[:label]}"
          CustomTranslate.by_strategy(key_path.downcase, default: c_hash[:label])
        else
          c_hash[:ff_name].eql?('category') ? t("filter_options.#{c_hash[:ff_name].downcase}") : CustomTranslate.label(c_hash[:name])
        end
    end
end