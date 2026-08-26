module Asset::AliasNameHandler

	%w(prefix suffix).each do |position|
		define_method(position) do
			if self.software?
				send("software_#{position}")
			elsif cloud? && is_aws?
				send("aws_#{position}")
			else
				send("general_#{position}")
			end
		end
	end

	def installed_machine_display_id #method returns 0 => No Installed Machine, <Integer> => Installed Machine's DisplayID, nil => "Not a software or Not sure about fetching Installed Machine DisplayID from AliasName"
		if(self.software? && !self.alias_name.blank?)
			alias_name_array, account_id_str = self.alias_name.split("_"), self.account_id.to_s
			if alias_name_array.count > 1 && alias_name_array.last.to_i > 0 
				return 0 if alias_name_array.last.eql?(account_id_str) && alias_name_array[-2].to_i == 0 #No Installed Machine, if Last digit is equal to account id and Last but one digit is not an integer
				alias_name_array.last.to_i if (!alias_name_array.last.eql?(account_id_str) && alias_name_array[-2].eql?(account_id_str) && (alias_name_array.last.to_i > 0))
			end
		end
	end

	private

	def software_prefix
		return self.name unless self.alias_name
		split_software.first
	end

	def software_suffix
		machine_id = self.installed_machine_id
		machine_id.blank? ? account_id : "#{account_id}_#{account.config_items.find_by(id: machine_id).display_id}"
	end

	def split_software
		old_machine = self.cmdb_ci_level_0_field ? self.cmdb_ci_level_0_field.send(Cmdb::CiLevel_0Field.installed_machine_field) : nil 
		old_machine.nil? ? split_general : self.alias_name.split(/_(?=[^_]*_[^_]*$)/)
	end

	def split_general
		self.alias_name.split(/\_(?=[^_]*$)/)
	end

	def general_prefix
		self.alias_name ? split_general.first : self.name
	end

	def general_suffix
		account_id
	end

	def split_aws
		aws_id = self.cmdb_ci_level_1_field ? self.cmdb_ci_level_1_field.bigint_ci_01 : nil 
		aws_id.nil? ? split_general : self.alias_name.split(/_(?=[^_]*_[^_]*$)/)
	end

	def aws_prefix
		return self.name unless self.alias_name
		split_aws.first
	end

	def aws_suffix
		aws_id = aws_account_id
		aws_id.blank? ? account_id : "#{account_id}_#{aws_id}"
	end

end
