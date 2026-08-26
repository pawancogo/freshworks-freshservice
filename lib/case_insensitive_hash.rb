class CaseInsensitiveHash < HashWithIndifferentAccess
  def [](key)
    super convert_key(key)
  end

  private

  def convert_key(key)
    key.respond_to?(:downcase) ? key.downcase : key
  end  
end