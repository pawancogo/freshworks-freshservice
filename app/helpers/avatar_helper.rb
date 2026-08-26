module AvatarHelper
	def unique_code(username)
	    images = Dir.glob(Rails.root + "public/images/avatar/background/1x/*.*")
	    hash = 0
	    username.each_byte do |c|
	      hash = c + ((hash << 5) - hash);
	    end
	    unique_code = hash % (images.length)
	    unique_code
	  end

	def hash_code(str)
		hash = 0
		return hash if str.empty?

		str.each_char do |char|
		  character = char.ord
		  # Left Shift Operation
		  hash = ((hash << 5) - hash) + character
		  # Simulate JavaScript's 32-bit signed integer behavior
		  hash = (hash + 2**31) % 2**32 - 2**31
		end

		# Ensure non-negative hash (simulate JavaScript's behavior)
		hash = -hash if hash < 0
		hash
	end
end
