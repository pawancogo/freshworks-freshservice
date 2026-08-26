# frozen_string_literal: true
module TokenUtil
  def self.encrypt(token, algorithm, secret_key)
    validate_key_length(secret_key)

    cipher = build_cipher(:encrypt, algorithm, secret_key)
    iv = cipher.random_iv
    encrypted_token = cipher.update(token) + cipher.final
    {
      data: Base64.strict_encode64(encrypted_token),
      iv: Base64.strict_encode64(iv)
    }.to_json
  end

  def self.decrypt(encrypted_token_json, algorithm, secret_key)
    validate_key_length(secret_key)

    token_data = JSON.parse(encrypted_token_json, symbolize_names: true)
    encrypted_token = Base64.decode64(token_data[:data])
    iv = Base64.decode64(token_data[:iv])

    cipher = build_cipher(:decrypt, algorithm, secret_key)
    cipher.iv = iv
    cipher.update(encrypted_token) + cipher.final
  end

  private

  def self.build_cipher(mode, algorithm, secret_key)
    cipher = OpenSSL::Cipher.new(algorithm)
    cipher.send(mode)
    cipher.key = secret_key
    cipher
  end

  def self.validate_key_length(secret_key)
    return if [16, 24, 32].include?(secret_key.bytesize)
    raise 'Invalid key length'
  end
end
