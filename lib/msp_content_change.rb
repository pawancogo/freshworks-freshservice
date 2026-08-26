# frozen_string_literal: true

module MspContentChange
	
	def msp_enabled?
		defined?(@is_msp) ? @is_msp : @is_msp = Account.current.features_included?(:msp_plugin)
	end

	def msp_content(content)
    	msp_enabled? ? "#{content}_msp" : content
  end

end