
module HashUtil

	PUBLIC_KEY = OpenSSL::PKey::RSA.new(File.read('config/cert/public.pem'))
	PUBLIC_OLD_KEY = OpenSSL::PKey::RSA.new(File.read('config/cert/public_old.pem'))
	
	def digest_hash(message, secret = Helpdesk::SECRET_1)
		digest  = OpenSSL::Digest.new('SHA256')
		OpenSSL::HMAC.hexdigest(digest, secret, message)
	end

	def digest_sha512(message, secret=Helpdesk::SECRET_2)
		Digest::SHA512.hexdigest("#{secret}::#{message}")
	end

	def encrypt_password password
		Base64.encode64(PUBLIC_KEY.public_encrypt(password))
	end

	def jwt_encode(arg)
		JWT.encode(arg, Helpdesk::SECRET_2)
	end

	def jwt_decode(token)
		begin
			JWT.decode(token, Helpdesk::SECRET_2)[0].symbolize_keys!
		rescue JWT::VerificationError
			jwt_hash = JWT.decode(token, Helpdesk::OLD_SECRET_2)[0].symbolize_keys!
			Rails.logger.info("[OLD_SECRET_USED] Old Secret used for JWT decode in HashUtil")
			jwt_hash
		end
	end
	
  def deep_sort(obj)
    return obj unless obj.is_a?(Hash)
    obj.keys.sort.index_with do |key|
      deep_sort(obj[key])
    end
  end

  module_function :digest_sha512, :encrypt_password, :jwt_encode, :jwt_decode, :deep_sort
end
