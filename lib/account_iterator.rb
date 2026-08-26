module AccountIterator

	def self.each(args = {}, &block)
		failed_accounts = []
		build_find_in_batches_options(args)
		Account.select(args[:select]).includes(args[:includes]).where(args[:conditions]).joins(args[:joins]).group(args[:group_by]).having(args[:having]).find_in_batches(
			**args[:find_in_batches]) do |accounts|
			accounts.each do |account|
				account.make_current
				if args[:exception] == false
					block.call(account)
				else
					begin
						block.call(account)
					rescue => e
						failed_accounts << "#{account.id} => #{e.message}"
					end
				end
			end
			Account.reset_current_account
		end
		puts failed_accounts.inspect unless failed_accounts.empty?
	end

	private

		def self.build_find_in_batches_options(args)
			args[:find_in_batches] ||= {}
			args[:find_in_batches][:batch_size] ||= args[:batch_size] || 300
		end
end