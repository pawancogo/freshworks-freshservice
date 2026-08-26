module Cache::Memcache::Itil::FormTemplate

  include MemcacheKeys

  def templates_count_from_cache mod
    MemcacheKeys.fetch(template_key(mod)) { Account.current.send("#{mod.to_s}_templates").count }
  end

  def clear_template_count_cache mod
    MemcacheKeys.delete_from_cache template_key(mod)
  end

  def template_key mod
    MemcacheKeys.key(:"#{mod}_templates_count", Account.current.id)
  end
end